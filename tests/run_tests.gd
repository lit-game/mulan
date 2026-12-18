extends SceneTree
## Headless regression suite: `godot --headless --fixed-fps 60 --path . -s res://tests/run_tests.gd`

var _passed := 0
var _failed := 0
var _player: Player
var _monster: TrainingMonster
var _charge_log: Array = []


func _init() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
		push_error("FAIL: " + label)


func _run() -> void:
	_test_skills()
	await _test_gameplay()
	print("TESTS: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_skills() -> void:
	_check(Skills.charge_level(0.0) == 0, "charge starts at level 0")
	_check(Skills.charge_level(0.69) == 0, "charge below first threshold stays 0")
	_check(Skills.charge_level(0.70) == 1, "first threshold gives level 1")
	_check(Skills.charge_level(1.30) == 2, "second threshold gives level 2")
	_check(Skills.charge_level(1.95) == 3, "third threshold gives level 3")
	_check(Skills.charge_level(99.0) == 3, "charge caps at level 3")
	_check(is_equal_approx(Skills.charge_progress(1.95), 1.0), "full charge progress is 1")

	_check(Skills.effective_level(0, 1) == 1, "tackle floor raises level")
	_check(Skills.effective_level(3, 1) == 3, "tackle floor never lowers level")

	var overhead := Skills.get_def(Skills.ID_OVERHEAD)
	var charged := Skills.get_def(Skills.ID_CHARGED)
	var strong := Skills.get_def(Skills.ID_STRONG)
	var true_slash := Skills.get_def(Skills.ID_TRUE)
	var tackle := Skills.get_def(Skills.ID_TACKLE)
	var roll := Skills.get_def(Skills.ID_ROLL)

	_check(overhead.chain_to == Skills.ID_STRONG, "overhead chains into strong charge")
	_check(charged.chain_to == Skills.ID_STRONG, "charged slash chains into strong charge")
	_check(strong.chain_to == Skills.ID_TRUE, "strong charge chains into true charge")
	_check(not true_slash.can_chain(), "true charged slash ends the combo")
	_check(tackle.kind == Skills.Kind.TACKLE and roll.kind == Skills.Kind.ROLL, "special skill kinds")

	_check(charged.damage_at(0) < charged.damage_at(1), "charged slash scales with level")
	_check(charged.damage_at(3) < true_slash.damage_at(3), "true charge is the heaviest hit")
	_check(charged.damage_at(9) == charged.damage_at(3), "damage clamps above max level")

	for d in Skills.all_defs():
		_check(d.duration > 0.0, "%s has positive duration" % d.id)
		_check(d.windup <= d.duration, "%s windup fits inside duration" % d.id)
		_check(d.lunge_time <= d.duration, "%s lunge fits inside duration" % d.id)
		if d.can_chain():
			_check(d.chain_from >= d.windup and d.chain_from < d.duration, "%s chain window is valid" % d.id)
		if d.roll_from >= 0.0:
			_check(d.roll_from >= d.windup and d.roll_from < d.duration, "%s roll cancel is valid" % d.id)

	_check(overhead.pose(0.0) == &"overhead_windup", "windup pose naming")
	_check(overhead.pose(overhead.windup) == &"overhead_strike", "strike pose naming")
	_check(roll.pose(0.0) == &"roll", "roll keeps a single pose")
	_check(roll.invulnerable_at(0.0) == false, "roll start is vulnerable")
	_check(roll.invulnerable_at(0.2) == true, "roll mid is invulnerable")
	_check(roll.invulnerable_at(roll.iframe_end + 0.01) == false, "roll recovery is vulnerable")


func _test_gameplay() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	var main := scene.instantiate()
	root.add_child(main)
	await process_frame
	await physics_frame
	_player = main.get_node("Player") as Player
	_monster = main.get_node("TrainingMonster") as TrainingMonster
	_player.hitstop_enabled = false
	_player.charge_changed.connect(func(active: bool, level: int, _progress: float, title: String) -> void:
		_charge_log.append([active, level, title])
	)
	await physics_frame

	await _test_tap_overhead()
	await _test_full_charge()
	await _test_chain_combo()
	await _test_tackle_keeps_charge()
	await _test_roll_cancel_and_distance()
	await _test_monster_revive()

	main.queue_free()
	await process_frame


func _settle_at(z: float) -> void:
	_check(await _wait_state(Player.State.FREE, 300), "player returns to FREE before next test")
	_player.velocity = Vector3.ZERO
	_player.global_position = Vector3(0.0, 0.02, z)
	await physics_frame
	await physics_frame


func _wait_until(condition: Callable, max_frames := 300) -> bool:
	for i in max_frames:
		if condition.call():
			return true
		await physics_frame
	return false


func _wait_state(state: Player.State, max_frames := 300) -> bool:
	return await _wait_until(func() -> bool: return _player.get_state() == state, max_frames)


func _wait_health_at_most(target: int, max_frames := 300) -> bool:
	return await _wait_until(func() -> bool: return _monster.health <= target, max_frames)


func _charge_reached(level: int, log_start := 0) -> bool:
	for i in range(_charge_log.size() - 1, log_start - 1, -1):
		var entry: Array = _charge_log[i]
		if entry[0]:
			return entry[1] >= level
		return false
	return false


func _test_tap_overhead() -> void:
	await _settle_at(2.0)
	var before := _monster.health
	_player.press_attack()
	await physics_frame
	_player.release_attack()
	_check(await _wait_state(Player.State.ATTACK, 10), "tap starts an attack")
	_check(_player.active_skill().id == Skills.ID_OVERHEAD, "short press is Overhead Slash")
	_check(await _wait_health_at_most(before - 26), "Overhead Slash deals 26")
	_check(await _wait_state(Player.State.FREE), "Overhead Slash recovers to FREE")
	_check(_monster.health == before - 26, "no extra hits after Overhead Slash")


func _test_full_charge() -> void:
	await _settle_at(2.0)
	var before := _monster.health
	var log_start := _charge_log.size()
	_player.press_attack()
	_check(await _wait_until(func() -> bool: return _charge_reached(Skills.MAX_CHARGE_LEVEL), 240), "holding reaches level 3")
	var last: Array = _charge_log[_charge_log.size() - 1]
	_check(last[0] == true and last[2] == "Charged Slash", "charge signal reports Charged Slash")
	_player.release_attack()
	_check(await _wait_health_at_most(before - 102), "level 3 Charged Slash deals 102")
	_check(await _wait_state(Player.State.FREE), "Charged Slash recovers to FREE")
	_check(_charge_log[_charge_log.size() - 1][0] == false, "charge signal clears after release")
	_check(_charge_log.size() > log_start, "charge signal was emitted")


func _test_chain_combo() -> void:
	await _settle_at(2.0)
	var before := _monster.health
	_player.press_attack()
	await physics_frame
	_player.release_attack()
	_check(await _wait_health_at_most(before - 26), "combo starts with Overhead Slash")

	_player.press_attack()
	await physics_frame
	_player.release_attack()
	_check(await _wait_health_at_most(before - 26 - 72), "buffered tap chains into uncharged Strong Charge")
	_player.press_attack()
	await physics_frame
	_player.release_attack()
	_check(await _wait_health_at_most(before - 26 - 72 - 115), "second buffered tap chains into uncharged True Charge")
	_check(await _wait_state(Player.State.FREE), "combo ends in FREE")
	_check(_monster.health == before - 26 - 72 - 115, "combo damage totals exactly")


func _test_tackle_keeps_charge() -> void:
	await _settle_at(2.0)
	var before := _monster.health
	var log_start := _charge_log.size()
	_player.press_attack()
	_check(await _wait_until(func() -> bool: return _charge_reached(1), 180), "charge reaches level 1")
	_player.press_dodge()
	_check(await _wait_until(func() -> bool:
		var skill := _player.active_skill()
		return skill != null and skill.id == Skills.ID_TACKLE, 20), "dodge while charging starts Tackle")
	_check(await _wait_health_at_most(before - 18), "Tackle deals 18")
	_check(await _wait_state(Player.State.CHARGING, 120), "Tackle resumes charging while attack is held")
	_check(await _wait_until(func() -> bool: return _charge_reached(2, log_start), 20), "Tackle boosts the held charge to level 2")
	_player.release_attack()
	_check(await _wait_health_at_most(before - 18 - 74), "boosted release deals level 2 Charged Slash (74)")
	_check(await _wait_state(Player.State.FREE), "boosted slash recovers to FREE")
	_check(_monster.health == before - 92, "Tackle combo deals exactly 92")


func _test_roll_cancel_and_distance() -> void:
	await _settle_at(2.0)
	var before := _monster.health
	_player.press_attack()
	_check(await _wait_until(func() -> bool: return _charge_reached(1), 180), "charge reaches level 1 before roll cancel")
	_player.release_attack()
	_check(await _wait_health_at_most(before - 56), "level 1 Charged Slash deals 56")
	_check(await _wait_state(Player.State.ATTACK, 10), "still recovering after charged hit")
	_player.press_dodge()
	_check(await _wait_state(Player.State.ROLL, 90), "buffered dodge cancels recovery into Roll")
	_check(await _wait_until(func() -> bool: return _player.is_invulnerable(), 60), "Roll has invulnerable frames")
	_check(await _wait_state(Player.State.FREE, 90), "Roll recovers to FREE")
	_check(not _player.is_invulnerable(), "invulnerability ends after Roll")
	_check(_monster.health == before - 56, "roll cancel adds no damage")

	_player.global_position = Vector3(0.0, 0.02, 12.0)
	_player.velocity = Vector3.ZERO
	await physics_frame
	var start := _player.global_position
	_check(not _player.is_invulnerable(), "FREE is not invulnerable")
	_player.press_dodge()
	_check(await _wait_state(Player.State.ROLL, 10), "dodge from FREE starts Roll")
	_check(await _wait_state(Player.State.FREE, 120), "free Roll recovers to FREE")
	var travelled := Vector2(_player.global_position.x - start.x, _player.global_position.z - start.z).length()
	_check(absf(travelled - 3.3) < 0.25, "Roll travels its designed 3.3m (got %.2f)" % travelled)


func _test_monster_revive() -> void:
	await _settle_at(12.0)
	_monster.take_damage(_monster.health, Vector3(0.0, 1.1, 0.0), 3)
	_check(not _monster.is_alive() and _monster.health == 0, "monster enters defeated state at zero health")
	_check(await _wait_until(func() -> bool: return _monster.is_alive(), 180), "monster revives after delay")
	_check(_monster.health == _monster.max_health, "revived monster has full health")

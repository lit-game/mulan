extends SceneTree
## Headless regression suite: `godot --headless --fixed-fps 60 --path . -s res://tests/run_tests.gd`

var _passed := 0
var _failed := 0
var _player: Player
var _monster: TrainingMonster
var _hud: Hud
var _charge_log: Array = []
var _dodge_denied := 0
var _perfect_dodge_count := 0
var _hit_by_attack_count := 0


func _init() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
		push_error("FAIL: " + label)


func _run() -> void:
	_test_input_map()
	_test_skills()
	await _test_gameplay()
	print("TESTS: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _action_has_key(action: StringName, key: int, left := false) -> bool:
	for e in InputMap.action_get_events(action):
		if e is InputEventKey and e.physical_keycode == key:
			if not left or e.location == 1:
				return true
	return false


func _action_has_mouse(action: StringName, button: int) -> bool:
	for e in InputMap.action_get_events(action):
		if e is InputEventMouseButton and e.button_index == button:
			return true
	return false


func _test_input_map() -> void:
	_check(_action_has_key(&"jump", KEY_SPACE), "Space is bound to jump")
	_check(not _action_has_key(&"dodge", KEY_SPACE), "Space is no longer bound to dodge")
	_check(_action_has_key(&"dodge", KEY_CTRL, true), "LCTRL is bound to dodge")
	_check(_action_has_mouse(&"dodge", MOUSE_BUTTON_RIGHT), "RMB is bound to dodge")
	_check(_action_has_key(&"crouch", KEY_SHIFT, true), "LSHIFT is bound to crouch")


func _on_dodge_denied() -> void:
	_dodge_denied += 1


func _on_perfect_dodge() -> void:
	_perfect_dodge_count += 1


func _on_hit_by_attack() -> void:
	_hit_by_attack_count += 1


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
	_check(roll.invulnerable_at(0.0) == true, "roll is invulnerable from its first frame")
	_check(roll.invulnerable_at(0.2) == true, "roll mid is invulnerable")
	_check(roll.invulnerable_at(roll.duration) == true, "roll is invulnerable through its full duration")
	_check(roll.invulnerable_at(roll.iframe_end + 0.01) == false, "roll is vulnerable again after it ends")
	_check(roll.stamina_cost > 0.0, "roll has a fixed stamina cost")

	_check(roll.duration <= 0.50, "Roll recovery is shortened")
	_check(roll.duration <= roll.lunge_time + 0.0001, "Roll has no dead tail after its lunge")
	_check(roll.iframe_end <= roll.duration + 0.0001, "Roll i-frames end with the Roll")
	_check(overhead.duration <= 0.46, "Overhead Slash recovery is shortened")
	_check(charged.duration <= 0.60, "Charged Slash recovery is shortened")
	_check(strong.duration <= 0.68, "Strong Charge recovery is shortened")
	_check(true_slash.duration <= 0.80, "True Charge recovery is shortened")
	_check(tackle.duration <= 0.32, "Tackle recovery is shortened")
	for attack in [overhead, charged, strong, true_slash]:
		_check(attack.roll_from - attack.windup <= 0.16, "%s can dodge-cancel shortly after the hit" % attack.id)
	for chaining in [overhead, charged, strong]:
		_check(chaining.chain_from - chaining.windup <= 0.14, "%s can chain shortly after the hit" % chaining.id)


func _test_gameplay() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	var main := scene.instantiate()
	root.add_child(main)
	await process_frame
	await physics_frame
	_player = main.get_node("Player") as Player
	_monster = main.get_node("TrainingMonster") as TrainingMonster
	_hud = main.get_node("Hud/Root") as Hud
	_player.hitstop_enabled = false
	_monster.attacks_enabled = false
	_player.charge_changed.connect(func(active: bool, level: int, _progress: float, title: String) -> void:
		_charge_log.append([active, level, title])
	)
	_player.dodge_denied.connect(_on_dodge_denied)
	_player.perfect_dodge.connect(_on_perfect_dodge)
	_player.hit_by_attack.connect(_on_hit_by_attack)
	await physics_frame

	await _test_tap_overhead()
	await _test_full_charge()
	await _test_chain_combo()
	await _test_tackle_keeps_charge()
	await _test_dodge_stamina_and_direction()
	await _test_roll_cancel_and_distance()
	await _test_double_jump()
	await _test_crouch_toggle()
	await _test_perfect_dodge()
	await _test_monster_revive()

	main.queue_free()
	await process_frame


func _settle_at(z: float) -> void:
	_check(await _wait_state(Player.State.FREE, 300), "player returns to FREE before next test")
	_player.velocity = Vector3.ZERO
	_player.global_position = Vector3(0.0, 0.02, z)
	_player.set_facing(Vector3.FORWARD)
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
	_check(await _wait_state(Player.State.FREE, 20), "Overhead Slash recovers to FREE quickly")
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
	_check(await _wait_state(Player.State.FREE, 26), "Charged Slash recovers to FREE quickly")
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
	_check(await _wait_state(Player.State.FREE, 30), "combo ends in FREE quickly")
	_check(_monster.health == before - 26 - 72 - 115, "combo damage totals exactly")


func _test_tackle_keeps_charge() -> void:
	await _settle_at(2.0)
	var before := _monster.health
	var log_start := _charge_log.size()
	_player.press_attack()
	_check(await _wait_until(func() -> bool: return _charge_reached(1), 180), "charge reaches level 1")
	_player.press_jump()
	_check(await _wait_until(func() -> bool:
		var skill := _player.active_skill()
		return skill != null and skill.id == Skills.ID_TACKLE, 20), "jump while charging starts Tackle")
	_check(await _wait_health_at_most(before - 18), "Tackle deals 18")
	_check(await _wait_state(Player.State.CHARGING, 18), "Tackle resumes charging quickly while attack is held")
	_check(await _wait_until(func() -> bool: return _charge_reached(2, log_start), 20), "Tackle boosts the held charge to level 2")
	_player.release_attack()
	_check(await _wait_health_at_most(before - 18 - 74), "boosted release deals level 2 Charged Slash (74)")
	_check(await _wait_state(Player.State.FREE, 26), "boosted slash recovers to FREE quickly")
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
	_check(await _wait_state(Player.State.ROLL, 20), "buffered dodge cancels recovery into Roll quickly")
	_check(_player.is_invulnerable(), "Roll is invulnerable from its first frame")
	for i in 20:
		await physics_frame
	_check(_player.get_state() == Player.State.ROLL and _player.is_invulnerable(), "Roll stays invulnerable mid-roll")
	_check(await _wait_state(Player.State.FREE, 90), "Roll recovers to FREE")
	_check(not _player.is_invulnerable(), "invulnerability ends when Roll ends")
	_check(_monster.health == before - 56, "roll cancel adds no damage")

	_player.global_position = Vector3(0.0, 0.02, 12.0)
	_player.velocity = Vector3.ZERO
	await physics_frame
	var start := _player.global_position
	_check(not _player.is_invulnerable(), "FREE is not invulnerable")
	_player.press_dodge()
	_check(await _wait_state(Player.State.ROLL, 10), "dodge from FREE starts Roll")
	_check(await _wait_state(Player.State.FREE, 36), "free Roll recovers to FREE without a tail")
	var travelled := Vector2(_player.global_position.x - start.x, _player.global_position.z - start.z).length()
	_check(absf(travelled - 3.3) < 0.25, "Roll travels its designed 3.3m (got %.2f)" % travelled)


func _test_dodge_stamina_and_direction() -> void:
	await _settle_at(12.0)
	var roll_cost := Skills.get_def(Skills.ID_ROLL).stamina_cost
	_check(is_equal_approx(_player.get_stamina(), Skills.MAX_STAMINA), "stamina is full before the first dodge")

	var facing_before := _player.get_facing()
	var start := _player.global_position
	_player.press_dodge()
	_check(await _wait_state(Player.State.ROLL, 10), "dodge from FREE starts Roll")
	_check(_player.is_invulnerable(), "dodge is invulnerable from its first frame")
	_check(is_equal_approx(_player.get_stamina(), Skills.MAX_STAMINA - roll_cost), "dodge spends the fixed stamina cost")
	_check(await _wait_state(Player.State.FREE, 120), "first dodge recovers to FREE")
	var moved := _player.global_position - start
	moved.y = 0.0
	_check(moved.length() > 0.5 and moved.normalized().dot(-facing_before) > 0.99, "dodge defaults to backward")
	_check(absf(moved.length() - 3.3) < 0.25, "backward dodge travels its designed 3.3m (got %.2f)" % moved.length())

	# Rapid consecutive dodges never reach the regen delay, so they drain the bar.
	for i in 3:
		_check(await _wait_state(Player.State.FREE, 120), "player is FREE before chained dodge")
		_player.press_dodge()
		_check(await _wait_state(Player.State.ROLL, 10), "chained dodge starts Roll")
		_check(await _wait_state(Player.State.FREE, 120), "chained dodge recovers to FREE")
	_check(_player.get_stamina() <= 0.01, "four dodges consume the full stamina bar")

	_dodge_denied = 0
	var pos_before_denied := _player.global_position
	_player.press_dodge()
	_check(_player.get_state() == Player.State.FREE, "dodge without stamina does not start Roll")
	_check(_dodge_denied == 1, "dodge_denied fires when stamina is insufficient")
	_check(_player.get_stamina() <= 0.01, "denied dodge spends no stamina")
	_check(_player.global_position.distance_to(pos_before_denied) < 0.001, "denied dodge does not move the player")

	_check(await _wait_until(func() -> bool: return _player.get_stamina() > 2.0, 120), "stamina regenerates after the delay")
	_check(await _wait_until(func() -> bool: return _player.get_stamina() >= Skills.MAX_STAMINA - 0.01, 360), "stamina regenerates back to full")

	Input.action_press(&"move_right")
	_check(await _wait_until(func() -> bool: return Vector2(_player.velocity.x, _player.velocity.z).length() > Player.MOVE_SPEED * 0.9, 60), "player reaches run speed while moving")
	var move_dir := _player.get_facing()
	var start_moving := _player.global_position
	var stamina_before := _player.get_stamina()
	_player.press_dodge()
	Input.action_release(&"move_right")
	_check(await _wait_state(Player.State.ROLL, 10), "dodge while moving starts Roll")
	_check(absf((stamina_before - _player.get_stamina()) - roll_cost) < 0.01, "moving dodge spends the same fixed cost")
	_check(await _wait_state(Player.State.FREE, 120), "moving dodge recovers to FREE")
	var moved_moving := _player.global_position - start_moving
	moved_moving.y = 0.0
	_check(moved_moving.length() > 0.5 and moved_moving.normalized().dot(move_dir) > 0.99, "dodge while moving follows the movement direction")

	_player.press_attack()
	_check(await _wait_until(func() -> bool: return _player.get_state() == Player.State.CHARGING, 10), "attack starts a charge before dodge")
	stamina_before = _player.get_stamina()
	_player.press_dodge()
	_check(await _wait_state(Player.State.ROLL, 10), "dodge during charge starts Roll")
	var skill := _player.active_skill()
	_check(skill != null and skill.id == Skills.ID_ROLL, "dodge during charge uses Roll, not Tackle")
	_check(absf((stamina_before - _player.get_stamina()) - roll_cost) < 0.01, "charge dodge spends the fixed dodge cost")
	_player.release_attack()
	_check(await _wait_state(Player.State.FREE, 120), "charge dodge recovers to FREE")


func _test_double_jump() -> void:
	await _settle_at(12.0)
	var ground_y := _player.global_position.y
	_player.press_jump()
	await physics_frame
	_check(_player.velocity.y > 0.0, "jump gives upward velocity")
	_check(_player.global_position.y > ground_y, "jump leaves the ground")
	for i in 8:
		await physics_frame
	_check(not _player.is_on_floor(), "player is airborne before the second jump")
	var vy_before := _player.velocity.y
	_player.press_jump()
	_check(_player.velocity.y > vy_before, "second jump adds upward velocity")
	var vy_after_second := _player.velocity.y
	_player.press_jump()
	_check(is_equal_approx(_player.velocity.y, vy_after_second), "third jump is ignored (max two jumps)")
	_check(await _wait_until(func() -> bool: return _player.is_on_floor(), 240), "player lands after the double jump")
	_player.press_jump()
	await physics_frame
	_check(_player.velocity.y > 0.0, "jump count resets after landing")
	_check(await _wait_until(func() -> bool: return _player.is_on_floor(), 240), "player lands again")


func _test_crouch_toggle() -> void:
	await _settle_at(12.0)
	_check(not _player.is_crouched(), "player starts standing")
	_player.toggle_crouch()
	_check(_player.is_crouched(), "crouch toggles on")
	await physics_frame
	var shape := (_player.get_node("CollisionShape3D") as CollisionShape3D).shape as CapsuleShape3D
	_check(is_equal_approx(shape.height, Player.CROUCH_HEIGHT), "crouch lowers the collision capsule")

	Input.action_press(&"move_right")
	for i in 30:
		await physics_frame
	var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	_check(speed > 0.5 and speed <= Player.MOVE_SPEED * Player.CROUCH_SPEED_SCALE + 0.05, "crouch move speed is reduced (got %.2f)" % speed)
	Input.action_release(&"move_right")
	for i in 20:
		await physics_frame

	_player.toggle_crouch()
	_check(not _player.is_crouched(), "crouch toggles off")
	await physics_frame
	_check(is_equal_approx(shape.height, Player.STAND_HEIGHT), "standing restores the collision capsule")

	_player.toggle_crouch()
	_player.press_attack()
	_check(await _wait_until(func() -> bool: return _player.get_state() == Player.State.CHARGING, 10), "attack starts charging from crouch")
	_check(not _player.is_crouched(), "starting an attack cancels crouch")
	_player.release_attack()
	_check(await _wait_state(Player.State.FREE, 180), "attack from crouch recovers to FREE")


func _test_perfect_dodge() -> void:
	await _settle_at(2.6)
	_perfect_dodge_count = 0
	_hit_by_attack_count = 0
	var dodges_before := _player.perfect_dodges
	var hits_before := _player.hits_taken

	# I-frames active when the burst lands negate the hit: Perfect Dodge.
	var center := _player.global_position
	center.y = 0.0
	_check(_monster.start_attack_at(center), "monster can start a telegraphed attack")
	_check(_monster.is_attacking(), "monster reports an active attack")
	for i in 48:
		await physics_frame
	_player.press_dodge()
	_check(await _wait_until(func() -> bool: return _perfect_dodge_count == 1, 60), "rolling through the enemy hit triggers Perfect Dodge")
	_check(_player.get_state() == Player.State.ROLL and _player.is_invulnerable(), "Perfect Dodge resolves during Roll i-frames")
	_check(_player.perfect_dodges == dodges_before + 1, "player tracks Perfect Dodge count")
	_check(_hit_by_attack_count == 0, "Perfect Dodge negates the hit")
	_check(_hud.get_callout() == "PERFECT DODGE", "HUD labels the successful dodge PERFECT DODGE")
	_check(await _wait_state(Player.State.FREE, 120), "Roll finishes after Perfect Dodge")
	_check(await _wait_until(func() -> bool: return not _monster.is_attacking(), 120), "monster recovers after the dodged attack")

	# Rolling too early carries the player out of the zone: neither hit nor Perfect Dodge.
	await _settle_at(2.6)
	var early_start := _player.global_position
	center = early_start
	center.y = 0.0
	_monster.start_attack_at(center)
	_player.press_dodge()
	_check(await _wait_state(Player.State.FREE, 120), "early Roll recovers before the burst")
	_check(await _wait_until(func() -> bool: return not _monster.is_attacking(), 120), "monster recovers after the early dodge")
	_check(_player.global_position.distance_to(early_start) > 3.0, "early Roll carries the player out of the burst zone")
	_check(_perfect_dodge_count == 1 and _hit_by_attack_count == 0, "escaping the zone is neither Perfect Dodge nor a hit")

	# Failing to dodge the burst hits and knocks the player back.
	await _settle_at(2.6)
	var hit_start := _player.global_position
	center = hit_start
	center.y = 0.0
	_monster.start_attack_at(center)
	_check(await _wait_until(func() -> bool: return _hit_by_attack_count == 1, 90), "taking the burst without i-frames triggers a hit")
	_check(_perfect_dodge_count == 1, "a hit is not a Perfect Dodge")
	_check(_player.hits_taken == hits_before + 1, "player tracks hits taken")
	_check(_hud.get_callout() == "HIT", "HUD reports a failed dodge as HIT")
	_check(await _wait_until(func() -> bool: return _player.global_position.distance_to(hit_start) > 0.3, 30), "hit knocks the player away")
	_check(await _wait_until(func() -> bool: return not _monster.is_attacking(), 120), "monster recovers after the hit")

	# A burst outside the player's position resolves untouched.
	await _settle_at(12.0)
	var pos_before := _player.global_position
	_monster.start_attack_at(Vector3(0.0, 0.0, 20.0))
	_check(await _wait_until(func() -> bool: return not _monster.is_attacking(), 180), "out-of-range attack finishes")
	_check(_perfect_dodge_count == 1 and _hit_by_attack_count == 1, "attacks outside the zone neither hit nor grant Perfect Dodge")
	_check(_player.global_position.distance_to(pos_before) < 0.2, "out-of-range attack leaves the player untouched")

	# Enabling attacks resumes the automatic telegraphed cycle when in range.
	await _settle_at(2.6)
	_monster.attacks_enabled = true
	_check(await _wait_until(func() -> bool: return _monster.is_attacking(), 170), "monster automatically attacks when enabled and the player is in range")
	_monster.attacks_enabled = false


func _test_monster_revive() -> void:
	await _settle_at(12.0)
	_monster.take_damage(_monster.health, Vector3(0.0, 1.1, 0.0), 3)
	_check(not _monster.is_alive() and _monster.health == 0, "monster enters defeated state at zero health")
	_check(await _wait_until(func() -> bool: return _monster.is_alive(), 180), "monster revives after delay")
	_check(_monster.health == _monster.max_health, "revived monster has full health")

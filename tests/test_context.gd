extends RefCounted
## Shared runtime state and helpers for the split headless test suites.

var _tree: SceneTree
var _player: Player
var _monster: TrainingMonster
var _hud: Hud
var _charge_log: Array = []
var _dodge_denied := 0
var _perfect_dodge_count := 0
var _hit_by_attack_count := 0
var _deflected_count := 0
var _countered_count := 0
var _passed := 0
var _failed := 0


func _init(tree: SceneTree) -> void:
	_tree = tree


func _setup_main_scene() -> Node:
	var scene: PackedScene = load("res://scenes/main.tscn")
	var main := scene.instantiate()
	_tree.root.add_child(main)
	await _tree.process_frame
	await _tree.physics_frame
	_player = main.get_node("Player") as Player
	_monster = main.get_node("TrainingMonster") as TrainingMonster
	_hud = main.get_node("Hud/Root") as Hud
	_player.hitstop_enabled = false
	_monster.attacks_enabled = false
	_disable_crit()
	_player.attack_deflected.connect(_on_attack_deflected)
	_player.attack_countered.connect(_on_attack_countered)
	return main


func _connect_legacy_signals() -> void:
	_player.charge_changed.connect(_on_charge_changed)
	_player.dodge_denied.connect(_on_dodge_denied)
	_player.perfect_dodge.connect(_on_perfect_dodge)
	_player.hit_by_attack.connect(_on_hit_by_attack)


func _on_charge_changed(active: bool, level: int, _progress: float, title: String) -> void:
	_charge_log.append([active, level, title])

func _check(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
		push_error("FAIL: " + label)

func _on_dodge_denied() -> void:
	_dodge_denied += 1

func _on_perfect_dodge() -> void:
	_perfect_dodge_count += 1

func _on_hit_by_attack() -> void:
	_hit_by_attack_count += 1

func _on_attack_deflected() -> void:
	_deflected_count += 1

func _on_attack_countered() -> void:
	_countered_count += 1

func _mulan() -> MulanHero:
	return _player.get_hero() as MulanHero

func _disable_crit() -> void:
	var mulan := _mulan()
	if mulan != null:
		mulan.crit_rate = 0.0
		mulan.crit_effect = 1.0

func _enable_crit(rate := 1.0, effect := 1.5) -> void:
	var mulan := _mulan()
	if mulan != null:
		mulan.crit_rate = clampf(rate, 0.0, 1.0)
		mulan.crit_effect = maxf(effect, 1.0)

func _fresh_monster(min_health := 360) -> void:
	_monster.auto_respawn = true
	_disable_crit()
	_mulan().will_buff_enabled = false
	_mulan().profile_style_a = PauseMenu.ProfileStyleA.ARMY
	_mulan().profile_style_b = PauseMenu.ProfileStyleB.FOCUS
	_mulan()._attack_stacks = 0
	_mulan()._attack_stack_left = 0.0
	if _monster.is_alive() and _monster.health >= min_health:
		return
	if _monster.is_alive():
		_monster.take_damage(_monster.health, Vector3(0.0, 1.1, 0.0), 3)
	_check(await _wait_until(func() -> bool: return _monster.is_alive(), 220), "monster revives for the next Mulan test")
	_check(_monster.health == _monster.max_health, "revived monster is at full health")

func _wait_move(id: StringName, max_frames := 120) -> bool:
	return await _wait_until(func() -> bool:
		var move := _player.active_skill()
		return move != null and move.get(&"id") == id, max_frames)

func _slot_state(snapshot: Dictionary, key: String) -> String:
	var slots: Variant = snapshot.get("slots", [])
	if slots is Array:
		for slot_variant in slots:
			if slot_variant is Dictionary:
				var slot: Dictionary = slot_variant
				if String(slot.get("key", "")) == key:
					return String(slot.get("state", ""))
	return ""

func _settle_at(z: float) -> void:
	_check(await _wait_state(Player.State.FREE, 300), "player returns to FREE before next test")
	_player.velocity = Vector3.ZERO
	_player.global_position = Vector3(0.0, 0.02, z)
	_player.set_facing(Vector3.FORWARD)
	await _tree.physics_frame
	await _tree.physics_frame

func _wait_until(condition: Callable, max_frames := 300) -> bool:
	for i in max_frames:
		if condition.call():
			return true
		await _tree.physics_frame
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

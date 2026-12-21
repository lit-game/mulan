class_name SwordsmanHero
extends Hero
## The original ink great-sword moveset, kept intact as a switchable hero.

var _attack: Skills.Def
var _attack_time := 0.0
var _attack_level := 0
var _attack_hit_done := false

var _charge_skill: StringName = &""
var _charge_time := 0.0
var _charge_floor := 0
var _charge_from_free := false
var _charge_pending_release := false

var _attack_held := false
var _buffered_chain := false


func hero_id() -> StringName:
	return &"swordsman"

func draw_resource_hud(_hud: Control, _width: float, _height: float) -> bool:
	return false


func display_name() -> String:
	return "INK SWORDSMAN"


func accent_color() -> Color:
	return Color(0.78, 0.14, 0.10)


func create_rig() -> Node3D:
	return StickmanRig.new()


func t_closeup_pose() -> StringName:
	return &"charged_windup"


func on_equip(rig: Node3D) -> void:
	_rig = rig
	_reset_combat()
	if _rig != null:
		_rig.set_pose(&"idle")


func on_unequip() -> void:
	_reset_combat()
	_rig = null


func on_attack_pressed() -> void:
	_attack_held = true
	match player.get_state():
		Player.State.FREE:
			_begin_charge(Skills.ID_CHARGED, true)
		Player.State.ATTACK:
			if _attack != null and _attack.can_chain() and _attack_time >= _attack.windup:
				_buffered_chain = true


func on_attack_released() -> void:
	_attack_held = false
	if player.get_state() == Player.State.CHARGING and not _charge_pending_release:
		_release_charge()


func on_jump_pressed() -> bool:
	if player.get_state() == Player.State.CHARGING:
		_start_tackle()
		return true
	return false


func on_roll_buffered() -> void:
	_buffered_chain = false


func on_roll_started() -> void:
	_attack = null
	_attack_time = 0.0
	_attack_hit_done = false
	_buffered_chain = false
	_clear_charge()
	player.push_charge_feedback(false, 0, 0.0, "")


func on_player_died() -> void:
	_reset_combat()
	player.push_charge_feedback(false, 0, 0.0, "")


func can_start_buffered_roll() -> bool:
	match player.get_state():
		Player.State.FREE, Player.State.CHARGING:
			return true
		Player.State.ATTACK:
			return _attack != null and _attack.can_roll_from(_attack_time)
	return false


func can_buffer_roll() -> bool:
	match player.get_state():
		Player.State.FREE, Player.State.CHARGING:
			return true
		Player.State.ATTACK:
			return _attack != null and _attack.roll_from >= 0.0
	return false


func active_move() -> Object:
	return _attack


func tick(delta: float) -> void:
	match player.get_state():
		Player.State.CHARGING:
			_tick_charging(delta)
		Player.State.ATTACK:
			_tick_attack(delta)


func update_rig() -> void:
	if _rig == null:
		return
	match player.get_state():
		Player.State.DEAD:
			_rig.set_charge(-1, 0.0)
			_rig.set_roll_angle(0.0)
			_rig.set_pose(&"crouch_idle")
		Player.State.FREE:
			_rig.set_charge(-1, 0.0)
			_rig.set_roll_angle(0.0)
			if not player.is_on_floor():
				_rig.set_pose(&"jump_rise" if player.velocity.y > 0.0 else &"jump_fall")
				return
			var moving := Vector2(player.velocity.x, player.velocity.z).length() > Player.RUN_ANIM_THRESHOLD
			if player.is_crouched():
				_rig.set_pose(&"crouch_run" if moving else &"crouch_idle")
			else:
				_rig.set_pose(&"run" if moving else &"idle")
		Player.State.CHARGING:
			_rig.set_roll_angle(0.0)
			_rig.set_charge(_effective_level(), Skills.charge_progress(_charge_time))
			_rig.set_pose(Skills.get_def(_charge_skill).pose(0.0))
		Player.State.ATTACK:
			_rig.set_charge(-1, 0.0)
			_rig.set_roll_angle(0.0)
			if _attack != null:
				_rig.set_pose(_attack.pose(_attack_time))
		Player.State.ROLL:
			var roll := Skills.get_def(Skills.ID_ROLL)
			_rig.set_charge(-1, 0.0)
			_rig.set_pose(roll.pose(0.0))
			var u := clampf(player.get_state_time() / roll.lunge_time, 0.0, 1.0)
			_rig.set_roll_angle(-TAU * smoothstep(0.0, 1.0, u))


func hints() -> Array:
	var dodge_cost := int(Skills.get_def(Skills.ID_ROLL).stamina_cost)
	return [
		"WASD move  |  Mouse orbit  |  Wheel zoom  |  Esc free cursor",
		"LMB: tap Overhead  |  hold Charged  |  recovery: Strong -> True",
		"Space: Jump (double)  |  charging: Tackle  |  LSHIFT: Crouch",
		"LCTRL / RMB: Dodge (%d)  |  1 Mulan  2 Swordsman" % dodge_cost,
	]


func _tick_charging(delta: float) -> void:
	if _charge_pending_release:
		_release_charge()
		return
	_charge_time += delta
	_emit_charge(true, _effective_level(), Skills.charge_progress(_charge_time), Skills.get_def(_charge_skill).display_name)


func _tick_attack(delta: float) -> void:
	_attack_time += delta
	var def := _attack
	if not _attack_hit_done and _attack_time >= def.windup:
		_perform_hit(def)
	if _buffered_chain and def.can_chain() and _attack_time >= def.chain_from:
		_begin_charge(def.chain_to, false)
		return
	if _attack_time >= def.duration:
		_finish_attack()
		return
	player.set_horizontal_velocity(player.lunge_velocity(def.lunge_distance, def.lunge_time, _attack_time, player.get_facing()))


func _begin_charge(skill_id: StringName, from_free: bool, elapsed := 0.0, floor_level := 0) -> void:
	player.set_crouched(false)
	player.set_state(Player.State.CHARGING)
	_attack = null
	_attack_time = 0.0
	_attack_hit_done = false
	_charge_skill = skill_id
	_charge_time = elapsed
	_charge_floor = floor_level
	_charge_from_free = from_free
	_charge_pending_release = not _attack_held
	_buffered_chain = false


func _release_charge() -> void:
	var skill_id := _charge_skill
	var level := _effective_level()
	var is_tap := _charge_from_free and _charge_time < Skills.TAP_TIME
	_emit_charge(false, 0, 0.0, "")
	_clear_charge()
	player.aim_from_input()
	_start_attack(Skills.ID_OVERHEAD if is_tap else skill_id, 0 if is_tap else level)


func _start_attack(skill_id: StringName, level: int) -> void:
	player.set_crouched(false)
	_attack = Skills.get_def(skill_id)
	_attack_time = 0.0
	_attack_level = level
	_attack_hit_done = false
	_buffered_chain = false
	player.set_state(Player.State.ATTACK)


func _start_tackle() -> void:
	var current := _effective_level()
	_charge_floor = clampi(current + 1, 0, Skills.MAX_CHARGE_LEVEL)
	_charge_from_free = false
	_emit_charge(false, 0, 0.0, "")
	player.aim_from_input()
	_start_attack(Skills.ID_TACKLE, 0)


func _finish_attack() -> void:
	if _attack.id == Skills.ID_TACKLE and _charge_skill != &"":
		_attack = null
		_attack_time = 0.0
		_attack_hit_done = false
		player.set_state(Player.State.CHARGING)
		_charge_pending_release = not _attack_held
		return
	_reset_to_free()


func _reset_to_free() -> void:
	player.set_state(Player.State.FREE)
	_attack = null
	_attack_time = 0.0
	_attack_hit_done = false
	_buffered_chain = false
	_emit_charge(false, 0, 0.0, "")
	_clear_charge()


func _reset_combat() -> void:
	finish_t_release()
	_attack = null
	_attack_time = 0.0
	_attack_level = 0
	_attack_hit_done = false
	_attack_held = false
	_buffered_chain = false
	_clear_charge()


func _clear_charge() -> void:
	_charge_skill = &""
	_charge_time = 0.0
	_charge_floor = 0
	_charge_from_free = false
	_charge_pending_release = false


func _effective_level() -> int:
	return Skills.effective_level(Skills.charge_level(_charge_time), _charge_floor)


func _emit_charge(active: bool, level: int, progress: float, title: String) -> void:
	player.push_charge_feedback(active, level, progress, title)


func _perform_hit(def: Skills.Def) -> void:
	_attack_hit_done = true
	var level := _attack_level if def.kind == Skills.Kind.ATTACK else 0
	var color := Skills.level_color(level)

	if def.kind == Skills.Kind.ATTACK:
		CombatFx.slash_arc(player.get_parent(), player.global_position, player.get_facing(), def.hit_range * 0.86, def.hit_arc, color, level)

	var landed := false
	for target in player.collect_hits(def.hit_range, def.hit_arc):
		var hit_pos: Vector3 = target.global_position + Vector3(0.0, 1.1, 0.0)
		target.take_damage(def.damage_at(level), hit_pos, level)
		CombatFx.hit_ring(player.get_parent(), hit_pos, color, level)
		landed = true

	if landed:
		player.hit_feedback(def.shake * (1.0 + 0.15 * level), def.hit_stop + 0.015 * level)

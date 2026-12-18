class_name Player
extends CharacterBody3D
## Great sword controller.
##
## Reads input, runs the charge / release / chain / tackle / roll state machine
## and asks [Skills] for every move's numbers. Movement is camera-relative and
## the character always faces its travel direction.

signal charge_changed(active: bool, level: int, progress: float, title: String)
signal stamina_changed(current: float, maximum: float)
signal dodge_denied
signal perfect_dodge
signal hit_by_attack

enum State { FREE, CHARGING, ATTACK, ROLL }

const MOVE_SPEED := 5.2
const CROUCH_SPEED_SCALE := 0.45
const TURN_SPEED := 12.0
const CHARGE_TURN_SPEED := 4.5
const ACCELERATION := 38.0
const GRAVITY := 24.0
const JUMP_SPEED := 10.2
const AIR_JUMP_SPEED := 8.1
const MAX_JUMPS := 2
const CROUCH_HEIGHT := 1.2
const STAND_HEIGHT := 1.8
const RUN_ANIM_THRESHOLD := 0.6
const ENEMY_KNOCKBACK := 8.0

@export var start_facing := Vector3(0.0, 0.0, -1.0)
@export var hitstop_enabled := true

@onready var _rig: StickmanRig = get_node_or_null(^"Rig") as StickmanRig
@onready var _collision: CollisionShape3D = get_node_or_null(^"CollisionShape3D") as CollisionShape3D

var stamina := Skills.MAX_STAMINA
var perfect_dodges := 0
var hits_taken := 0

var _state := State.FREE
var _facing := Vector3.FORWARD
var _capsule: CapsuleShape3D
var _stamina_regen_left := 0.0
var _jumps_used := 0
var _crouched := false

# Active swing or roll (null while free or charging).
var _attack: Skills.Def
var _attack_time := 0.0
var _attack_level := 0
var _attack_hit_done := false
var _roll_dir := Vector3.FORWARD

# Held-charge context. Survives a tackle so the charge resumes afterwards.
var _charge_skill: StringName = &""
var _charge_time := 0.0
var _charge_floor := 0
var _charge_from_free := false
var _charge_pending_release := false

var _attack_held := false
var _buffered_chain := false
var _buffered_roll := false
var _charge_feedback_active := false
var _hitstop_token := 0


func _ready() -> void:
	add_to_group(&"player")
	_facing = start_facing.normalized()
	_align_rotation()
	if _collision != null and _collision.shape is CapsuleShape3D:
		_capsule = (_collision.shape as CapsuleShape3D).duplicate() as CapsuleShape3D
		_collision.shape = _capsule
	if _rig != null:
		_rig.set_pose(&"idle")


func _exit_tree() -> void:
	_hitstop_token += 1
	Engine.time_scale = 1.0


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"attack"):
		press_attack()
	elif event.is_action_released(&"attack"):
		release_attack()
	elif event.is_action_pressed(&"dodge"):
		press_dodge()
	elif event.is_action_pressed(&"jump"):
		press_jump()
	elif event.is_action_pressed(&"crouch"):
		toggle_crouch()


# --- Public input API (also driven directly by tests) ----------------------

func press_attack() -> void:
	_attack_held = true
	match _state:
		State.FREE:
			_begin_charge(Skills.ID_CHARGED, true)
		State.ATTACK:
			if _attack.can_chain() and _attack_time >= _attack.windup:
				_buffered_chain = true
				_buffered_roll = false


func release_attack() -> void:
	_attack_held = false
	if _state == State.CHARGING and not _charge_pending_release:
		_release_charge()


func press_dodge() -> void:
	match _state:
		State.FREE:
			_try_start_roll(_roll_direction())
		State.CHARGING:
			_try_start_roll(_roll_direction())
		State.ATTACK:
			if _attack.roll_from >= 0.0:
				if _has_stamina_for_dodge():
					_buffered_roll = true
					_buffered_chain = false
				else:
					dodge_denied.emit()


## Space jumps in FREE and becomes Tackle while charging.
func press_jump() -> void:
	match _state:
		State.FREE:
			_try_jump()
		State.CHARGING:
			_start_tackle()


func toggle_crouch() -> void:
	if _state == State.FREE:
		_set_crouched(not _crouched)


func get_state() -> State:
	return _state


func is_crouched() -> bool:
	return _crouched


func get_stamina() -> float:
	return stamina


func get_facing() -> Vector3:
	return _facing


func set_facing(direction: Vector3) -> void:
	direction.y = 0.0
	if direction.length_squared() > 0.0001:
		_facing = direction.normalized()
		_align_rotation()


## Active swing or roll definition; null while free or charging.
func active_skill() -> Skills.Def:
	return _attack if _state == State.ATTACK or _state == State.ROLL else null


func is_invulnerable() -> bool:
	return _state == State.ROLL and _attack != null and _attack.invulnerable_at(_attack_time)


## Resolve an enemy hit that reaches the player. I-frames during a Roll negate
## the hit and count it as a Perfect Dodge; otherwise the player is knocked back.
func resolve_enemy_attack(attack_center: Vector3) -> bool:
	if is_invulnerable():
		perfect_dodges += 1
		perfect_dodge.emit()
		CombatFx.perfect_dodge(get_parent(), global_position)
		if is_inside_tree():
			var dodge_camera := get_viewport().get_camera_3d()
			if dodge_camera != null and dodge_camera.has_method(&"add_shake"):
				dodge_camera.add_shake(0.10)
		return true

	hits_taken += 1
	var away := global_position - attack_center
	away.y = 0.0
	if away.length_squared() < 0.0001:
		away = -_facing
	away = away.normalized()
	velocity.x = away.x * ENEMY_KNOCKBACK
	velocity.z = away.z * ENEMY_KNOCKBACK
	hit_by_attack.emit()
	if is_inside_tree():
		var hit_camera := get_viewport().get_camera_3d()
		if hit_camera != null and hit_camera.has_method(&"add_shake"):
			hit_camera.add_shake(0.35)
	return false


# --- Frame simulation -------------------------------------------------------

func _physics_process(delta: float) -> void:
	match _state:
		State.FREE:
			_tick_free(delta)
		State.CHARGING:
			_tick_charging(delta)
		State.ATTACK:
			_tick_attack(delta)
		State.ROLL:
			_tick_roll(delta)

	_apply_gravity(delta)
	_tick_stamina(delta)
	_align_rotation()
	move_and_slide()
	_update_rig()


func _tick_free(delta: float) -> void:
	var dir := _move_input()
	if dir != Vector3.ZERO:
		_turn_toward(dir, TURN_SPEED * delta)
	var speed := MOVE_SPEED * (CROUCH_SPEED_SCALE if _crouched else 1.0)
	_accelerate(dir * speed, delta)


func _tick_charging(delta: float) -> void:
	if _charge_pending_release:
		_release_charge()
		return
	_charge_time += delta
	var dir := _move_input()
	if dir != Vector3.ZERO:
		_turn_toward(dir, CHARGE_TURN_SPEED * delta)
	_accelerate(dir * MOVE_SPEED * Skills.CHARGE_MOVE_SCALE, delta)
	_emit_charge(true, _effective_level(), Skills.charge_progress(_charge_time), Skills.get_def(_charge_skill).display_name)


func _tick_attack(delta: float) -> void:
	_attack_time += delta
	var def := _attack
	if not _attack_hit_done and _attack_time >= def.windup:
		_perform_hit(def)
	if _buffered_chain and def.can_chain() and _attack_time >= def.chain_from:
		_begin_charge(def.chain_to, false)
		return
	if _buffered_roll and def.can_roll_from(_attack_time):
		_buffered_roll = false
		if _try_start_roll(_roll_direction()):
			return
	if _attack_time >= def.duration:
		_finish_attack()
		return
	_set_horizontal(_lunge_velocity(def, _attack_time, _facing))


func _tick_roll(delta: float) -> void:
	_attack_time += delta
	if _attack_time >= _attack.duration:
		_reset_to_free()
		return
	_set_horizontal(_lunge_velocity(_attack, _attack_time, _roll_dir))


func _apply_gravity(delta: float) -> void:
	if is_on_floor() and velocity.y <= 0.0:
		velocity.y = 0.0
		_jumps_used = 0
	else:
		velocity.y -= GRAVITY * delta


func _tick_stamina(delta: float) -> void:
	if _stamina_regen_left > 0.0:
		_stamina_regen_left = maxf(0.0, _stamina_regen_left - delta)
		return
	if stamina < Skills.MAX_STAMINA:
		stamina = minf(Skills.MAX_STAMINA, stamina + Skills.STAMINA_REGEN_RATE * delta)
		stamina_changed.emit(stamina, Skills.MAX_STAMINA)


# --- State transitions ------------------------------------------------------

func _begin_charge(skill_id: StringName, from_free: bool, elapsed := 0.0, floor_level := 0) -> void:
	_set_crouched(false)
	_state = State.CHARGING
	_attack = null
	_attack_time = 0.0
	_attack_hit_done = false
	_charge_skill = skill_id
	_charge_time = elapsed
	_charge_floor = floor_level
	_charge_from_free = from_free
	_charge_pending_release = not _attack_held
	_buffered_chain = false
	_buffered_roll = false


func _release_charge() -> void:
	var skill_id := _charge_skill
	var level := _effective_level()
	var is_tap := _charge_from_free and _charge_time < Skills.TAP_TIME
	_emit_charge(false, 0, 0.0, "")
	_clear_charge()
	_aim_from_input()
	_start_attack(Skills.ID_OVERHEAD if is_tap else skill_id, 0 if is_tap else level)


func _start_attack(skill_id: StringName, level: int) -> void:
	_set_crouched(false)
	_attack = Skills.get_def(skill_id)
	_attack_time = 0.0
	_attack_level = level
	_attack_hit_done = false
	_buffered_chain = false
	_buffered_roll = false
	_state = State.ATTACK


func _start_tackle() -> void:
	var current := _effective_level()
	_charge_floor = clampi(current + 1, 0, Skills.MAX_CHARGE_LEVEL)
	_charge_from_free = false
	_emit_charge(false, 0, 0.0, "")
	_aim_from_input()
	_start_attack(Skills.ID_TACKLE, 0)


func _start_roll(direction: Vector3) -> void:
	_set_crouched(false)
	_emit_charge(false, 0, 0.0, "")
	_clear_charge()
	_roll_dir = direction.normalized()
	_facing = _roll_dir
	_attack = Skills.get_def(Skills.ID_ROLL)
	_attack_time = 0.0
	_attack_level = 0
	_attack_hit_done = true
	_buffered_chain = false
	_buffered_roll = false
	_state = State.ROLL


func _finish_attack() -> void:
	if _attack.id == Skills.ID_TACKLE and _charge_skill != &"":
		_attack = null
		_attack_time = 0.0
		_attack_hit_done = false
		_state = State.CHARGING
		_charge_pending_release = not _attack_held
		return
	_reset_to_free()


func _reset_to_free() -> void:
	_state = State.FREE
	_attack = null
	_attack_time = 0.0
	_attack_hit_done = false
	_buffered_chain = false
	_buffered_roll = false
	_emit_charge(false, 0, 0.0, "")
	_clear_charge()


func _clear_charge() -> void:
	_charge_skill = &""
	_charge_time = 0.0
	_charge_floor = 0
	_charge_from_free = false
	_charge_pending_release = false


func _effective_level() -> int:
	return Skills.effective_level(Skills.charge_level(_charge_time), _charge_floor)


func _try_jump() -> void:
	if is_on_floor():
		_set_crouched(false)
		_jumps_used = 1
		velocity.y = JUMP_SPEED
	elif _jumps_used < MAX_JUMPS:
		_jumps_used = MAX_JUMPS
		velocity.y = AIR_JUMP_SPEED


func _has_stamina_for_dodge() -> bool:
	return stamina + 0.0001 >= Skills.get_def(Skills.ID_ROLL).stamina_cost


func _try_start_roll(direction: Vector3) -> bool:
	var cost := Skills.get_def(Skills.ID_ROLL).stamina_cost
	if stamina + 0.0001 < cost:
		dodge_denied.emit()
		return false
	stamina = maxf(0.0, stamina - cost)
	_stamina_regen_left = Skills.STAMINA_REGEN_DELAY
	stamina_changed.emit(stamina, Skills.MAX_STAMINA)
	_start_roll(direction)
	return true


func _set_crouched(value: bool) -> void:
	if _crouched == value:
		return
	_crouched = value
	if _capsule != null and _collision != null:
		_capsule.height = CROUCH_HEIGHT if value else STAND_HEIGHT
		_collision.position.y = _capsule.height * 0.5


# --- Movement helpers -------------------------------------------------------

func _move_input() -> Vector3:
	var input := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	if input.length_squared() < 0.0001:
		return Vector3.ZERO
	var forward := Vector3(0.0, 0.0, -1.0)
	var right := Vector3(1.0, 0.0, 0.0)
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		forward = -camera.global_basis.z
		forward.y = 0.0
		forward = forward.normalized()
		right = camera.global_basis.x
		right.y = 0.0
		right = right.normalized()
	return (right * input.x - forward * input.y).normalized()


func _aim_from_input() -> void:
	var dir := _move_input()
	if dir != Vector3.ZERO:
		_facing = dir


func _roll_direction() -> Vector3:
	var dir := _move_input()
	return dir if dir != Vector3.ZERO else -_facing


func _turn_toward(dir: Vector3, max_step: float) -> void:
	var angle := _facing.signed_angle_to(dir, Vector3.UP)
	_facing = _facing.rotated(Vector3.UP, clampf(angle, -max_step, max_step)).normalized()


func _align_rotation() -> void:
	rotation.y = atan2(-_facing.x, -_facing.z)


func _accelerate(target: Vector3, delta: float) -> void:
	velocity.x = move_toward(velocity.x, target.x, ACCELERATION * delta)
	velocity.z = move_toward(velocity.z, target.z, ACCELERATION * delta)


func _set_horizontal(horizontal: Vector3) -> void:
	velocity.x = horizontal.x
	velocity.z = horizontal.z


## Velocity that integrates an ease-out lunge of def.lunge_distance over
## def.lunge_time, so the total travelled distance matches the skill data.
func _lunge_velocity(def: Skills.Def, t: float, dir: Vector3) -> Vector3:
	if def.lunge_time <= 0.0 or t >= def.lunge_time:
		return Vector3.ZERO
	var remaining := 1.0 - t / def.lunge_time
	return dir * (def.lunge_distance * 2.0 * remaining / def.lunge_time)


# --- Hit resolution and feedback -------------------------------------------

func _perform_hit(def: Skills.Def) -> void:
	_attack_hit_done = true
	var level := _attack_level if def.kind == Skills.Kind.ATTACK else 0
	var color := Skills.level_color(level)

	if def.kind == Skills.Kind.ATTACK:
		CombatFx.slash_arc(get_parent(), global_position, _facing, def.hit_range * 0.86, def.hit_arc, color, level)

	var landed := false
	for target in _find_hits(def):
		var hit_pos: Vector3 = target.global_position + Vector3(0.0, 1.1, 0.0)
		target.take_damage(def.damage_at(level), hit_pos, level)
		CombatFx.hit_ring(get_parent(), hit_pos, color, level)
		landed = true

	if landed:
		_on_hit_feedback(def, level)


func _find_hits(def: Skills.Def) -> Array:
	var hits: Array = []
	for target in get_tree().get_nodes_in_group(&"damageable"):
		if not target is Node3D or not target.has_method(&"take_damage"):
			continue
		var to: Vector3 = target.global_position - global_position
		to.y = 0.0
		var dist := to.length()
		var radius := 0.0
		var prop: Variant = target.get(&"hit_radius")
		if prop != null:
			radius = float(prop)
		if dist - radius > def.hit_range:
			continue
		if dist > radius + 0.05 and rad_to_deg(_facing.angle_to(to / dist)) > def.hit_arc * 0.5:
			continue
		hits.append(target)
	return hits


func _on_hit_feedback(def: Skills.Def, level: int) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera != null and camera.has_method(&"add_shake"):
		camera.add_shake(def.shake * (1.0 + 0.15 * level))
	if hitstop_enabled and def.hit_stop > 0.0:
		_hit_stop(def.hit_stop + 0.015 * level)


func _hit_stop(duration: float) -> void:
	_hitstop_token += 1
	var token := _hitstop_token
	Engine.time_scale = 0.08
	await get_tree().create_timer(duration, true, false, true).timeout
	if token == _hitstop_token:
		Engine.time_scale = 1.0


# --- Presentation -----------------------------------------------------------

func _emit_charge(active: bool, level: int, progress: float, title: String) -> void:
	if not active and not _charge_feedback_active:
		return
	_charge_feedback_active = active
	charge_changed.emit(active, level, progress, title)


func _update_rig() -> void:
	if _rig == null:
		return
	match _state:
		State.FREE:
			_rig.set_charge(-1, 0.0)
			_rig.set_roll_angle(0.0)
			if not is_on_floor():
				_rig.set_pose(&"jump_rise" if velocity.y > 0.0 else &"jump_fall")
				return
			var moving := Vector2(velocity.x, velocity.z).length() > RUN_ANIM_THRESHOLD
			if _crouched:
				_rig.set_pose(&"crouch_run" if moving else &"crouch_idle")
			else:
				_rig.set_pose(&"run" if moving else &"idle")
		State.CHARGING:
			_rig.set_roll_angle(0.0)
			_rig.set_charge(_effective_level(), Skills.charge_progress(_charge_time))
			_rig.set_pose(Skills.get_def(_charge_skill).pose(0.0))
		State.ATTACK:
			_rig.set_charge(-1, 0.0)
			_rig.set_roll_angle(0.0)
			_rig.set_pose(_attack.pose(_attack_time))
		State.ROLL:
			_rig.set_charge(-1, 0.0)
			_rig.set_pose(_attack.pose(0.0))
			var u := clampf(_attack_time / _attack.lunge_time, 0.0, 1.0)
			_rig.set_roll_angle(-TAU * smoothstep(0.0, 1.0, u))

@tool
class_name Player
extends CharacterBody3D
## Playable host controller: movement, jumping, crouching, stamina, generic
## buffered dodge roll and hero switching. Character combat lives in Hero kits.

signal charge_changed(active: bool, level: int, progress: float, title: String)
signal stamina_changed(current: float, maximum: float)
signal dodge_denied
signal perfect_dodge
signal hit_by_attack
signal attack_deflected
signal attack_countered
signal hero_changed(id: StringName)
signal health_changed(current: int, maximum: int)
signal player_died
signal player_reborn

enum State { FREE, CHARGING, ATTACK, ROLL, DEAD }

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
const KNOCKBACK_TIME := 0.18
const MAX_HEALTH := 100
const ENEMY_HIT_DAMAGE := 25
const DEFAULT_HERO_ROSTER_PATH := "res://resources/heroes/hero_roster.tres"

@export var hero_roster: HeroRoster
@export var start_facing := Vector3(0.0, 0.0, -1.0)
@export var hitstop_enabled := true
@export var fall_death_y := -12.0
@export var respawn_position := Vector3(0.0, 0.0, 2.6)

@onready var _rig_host: Node3D = get_node_or_null(^"Rig") as Node3D
@onready var _collision: CollisionShape3D = get_node_or_null(^"CollisionShape3D") as CollisionShape3D

var stamina := Skills.MAX_STAMINA
var health := MAX_HEALTH
var undead := false
var perfect_dodges := 0
var hits_taken := 0

var _hero: Hero
var _heroes: Dictionary = {}
var _rig: Node3D
var _state := State.FREE
var _state_time := 0.0
var _facing := Vector3.FORWARD
var _capsule: CapsuleShape3D
var _stamina_regen_left := 0.0
var _jumps_used := 0
var _crouched := false

var _roll: Skills.Def
var _roll_time := 0.0
var _roll_dir := Vector3.FORWARD
var _buffered_roll := false
var _charge_feedback_active := false
var _t_closeup_left := 0.0
var _t_closeup_duration := 0.0
var _hitstop_token := 0
var _fall_death := false


func _ready() -> void:
	add_to_group(&"player")
	_facing = start_facing.normalized()
	_align_rotation()
	if _collision != null and _collision.shape is CapsuleShape3D:
		_capsule = (_collision.shape as CapsuleShape3D).duplicate() as CapsuleShape3D
		_collision.shape = _capsule
	if _rig_host == null:
		_rig_host = Node3D.new()
		_rig_host.name = "Rig"
		add_child(_rig_host)
	for child in _rig_host.get_children():
		_rig_host.remove_child(child)
		child.queue_free()
	_hero = _ensure_hero(_default_hero_id())
	_mount_rig()


func _exit_tree() -> void:
	_hitstop_token += 1
	Engine.time_scale = 1.0
	if _hero != null:
		_hero.on_unequip()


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
	elif event.is_action_pressed(&"skill_q"):
		press_slot(Hero.Slot.Q)
	elif event.is_action_released(&"skill_q"):
		release_slot(Hero.Slot.Q)
	elif event.is_action_pressed(&"skill_e"):
		press_slot(Hero.Slot.E)
	elif event.is_action_released(&"skill_e"):
		release_slot(Hero.Slot.E)
	elif event.is_action_pressed(&"skill_r"):
		press_slot(Hero.Slot.R)
	elif event.is_action_released(&"skill_r"):
		release_slot(Hero.Slot.R)
	elif event.is_action_pressed(&"skill_t"):
		press_slot(Hero.Slot.T)
	elif event.is_action_released(&"skill_t"):
		release_slot(Hero.Slot.T)
	elif event.is_action_pressed(&"hero_1"):
		switch_to_index(0)
	elif event.is_action_pressed(&"hero_2"):
		switch_to_index(1)


# --- Hero roster ------------------------------------------------------------

func _ensure_hero(id: StringName) -> Hero:
	if not _heroes.has(id):
		var definition := _hero_definition(id)
		if definition != null and definition.kit_script != null:
			_heroes[id] = definition.kit_script.new() as Hero
		else:
			_heroes[id] = HeroRegistry.create(id)
	var hero := _heroes[id] as Hero
	if hero != null:
		hero.definition = _hero_definition(id)
		hero.player = self
	return hero


func _mount_rig() -> void:
	if _rig_host != null:
		for child in _rig_host.get_children():
			_rig_host.remove_child(child)
			child.queue_free()
	_rig = null
	if _hero == null:
		return
	_rig = _hero.create_rig()
	if _rig != null and _rig_host != null:
		_rig.name = "HeroRig"
		_rig_host.add_child(_rig)
	_hero.on_equip(_rig)
	_hero.update_rig()


## Switches to a registered hero, cancelling transient actions but preserving
## each hero's resources and cooldowns.
func switch_hero(id: StringName) -> bool:
	if not _hero_ids().has(id):
		return false
	if _hero != null and _hero.hero_id() == id:
		return false
	if _hero != null:
		_hero.on_unequip()
	_cancel_combat_state()
	_hero = _ensure_hero(id)
	_mount_rig()
	hero_changed.emit(id)
	return true


func switch_to_index(index: int) -> bool:
	var ids := _hero_ids()
	if index < 0 or index >= ids.size():
		return false
	return switch_hero(ids[index])


func get_hero_roster() -> HeroRoster:
	if hero_roster != null:
		return hero_roster
	return load(DEFAULT_HERO_ROSTER_PATH) as HeroRoster


func get_hero_definition(id: StringName) -> HeroDef:
	return _hero_definition(id)


func _default_hero_id() -> StringName:
	var roster := get_hero_roster()
	if roster != null and roster.default_id != &"":
		return roster.default_id
	return HeroRegistry.default_id()


func _hero_definition(id: StringName) -> HeroDef:
	var roster := get_hero_roster()
	if roster != null:
		for hero in roster.heroes:
			if hero.id == id:
				return hero
	return HeroRegistry.definition(id)


func _hero_ids() -> Array[StringName]:
	var result: Array[StringName] = []
	var roster := get_hero_roster()
	if roster != null:
		for hero in roster.heroes:
			result.append(hero.id)
	if result.is_empty():
		return HeroRegistry.ids()
	return result


func get_hero() -> Hero:
	return _hero


func get_hero_id() -> StringName:
	return _hero.hero_id() if _hero != null else &""


func get_hero_snapshot() -> Dictionary:
	if _hero == null:
		return {}
	return _hero.snapshot()


func _cancel_combat_state() -> void:
	stop_t_closeup()
	_hitstop_token += 1
	Engine.time_scale = 1.0
	_roll = null
	_roll_time = 0.0
	_buffered_roll = false
	_emit_charge(false, 0, 0.0, "")
	_set_state(State.FREE)


# --- Public input API (also driven directly by tests) ----------------------

func press_attack() -> void:
	if _state == State.DEAD or _t_closeup_left > 0.0:
		return
	if _hero != null:
		_hero.on_attack_pressed()


func release_attack() -> void:
	if _state == State.DEAD:
		return
	if _hero != null:
		_hero.on_attack_released()


func press_slot(slot: int) -> void:
	if _state == State.DEAD or _t_closeup_left > 0.0:
		return
	if _hero != null:
		_hero.on_slot_pressed(slot)


func release_slot(slot: int) -> void:
	if _state == State.DEAD:
		return
	if _hero != null:
		_hero.on_slot_released(slot)


func start_t_closeup(duration: float = Hero.T_CLOSEUP_TIME) -> void:
	if _state == State.DEAD or duration <= 0.0:
		return
	_t_closeup_duration = duration
	_t_closeup_left = duration
	if is_inside_tree():
		var camera := get_viewport().get_camera_3d()
		if camera != null and camera.has_method(&"play_closeup"):
			camera.play_closeup(duration)


func stop_t_closeup() -> void:
	_t_closeup_left = 0.0
	if is_inside_tree():
		var camera := get_viewport().get_camera_3d()
		if camera != null and camera.has_method(&"stop_closeup"):
			camera.stop_closeup()


func is_t_closeup_active() -> bool:
	return _t_closeup_left > 0.0


func press_dodge() -> void:
	if _state == State.DEAD or _t_closeup_left > 0.0:
		return
	match _state:
		State.FREE, State.CHARGING:
			_try_start_roll(_roll_direction())
		State.ATTACK:
			if _hero == null or not _hero.can_buffer_roll():
				return
			if _has_stamina_for_dodge():
				_buffered_roll = true
				_hero.on_roll_buffered()
			else:
				dodge_denied.emit()


## Space jumps in FREE. Heroes may consume the press (e.g. Tackle).
func press_jump() -> void:
	if _state == State.DEAD or _t_closeup_left > 0.0:
		return
	if _hero != null and _hero.on_jump_pressed():
		return
	if _state == State.FREE:
		_try_jump()


func toggle_crouch() -> void:
	if _state == State.DEAD or _t_closeup_left > 0.0:
		return
	if _state == State.FREE:
		set_crouched(not _crouched)


# --- Hero-facing host API ---------------------------------------------------

func set_state(state: State) -> void:
	_set_state(state)


func _set_state(state: State) -> void:
	var previous := _state
	if previous == state:
		return
	_state = state
	_state_time = 0.0
	if state != State.ATTACK and not (previous == State.ATTACK and state == State.FREE):
		_buffered_roll = false
	if state != State.ROLL:
		_roll = null
		_roll_time = 0.0


func get_state() -> State:
	return _state


func get_state_time() -> float:
	return _state_time


func is_crouched() -> bool:
	return _crouched


func set_crouched(value: bool) -> void:
	if _crouched == value:
		return
	_crouched = value
	if _capsule != null and _collision != null:
		_capsule.height = CROUCH_HEIGHT if value else STAND_HEIGHT
		_collision.position.y = _capsule.height * 0.5


func get_stamina() -> float:
	return stamina


func is_dead() -> bool:
	return _state == State.DEAD


func reborn() -> void:
	if _state != State.DEAD:
		return
	if _fall_death:
		global_position = respawn_position
	_fall_death = false
	velocity = Vector3.ZERO
	health = MAX_HEALTH
	health_changed.emit(health, MAX_HEALTH)
	velocity = Vector3.ZERO
	_jumps_used = 0
	set_crouched(false)
	if _rig != null:
		_rig.rotation_degrees = Vector3.ZERO
		_rig.position = Vector3.ZERO
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_set_state(State.FREE)
	player_reborn.emit()


func get_facing() -> Vector3:
	return _facing


func set_facing(direction: Vector3) -> void:
	direction.y = 0.0
	if direction.length_squared() > 0.0001:
		_facing = direction.normalized()
		_align_rotation()


## Active roll while rolling, otherwise the hero's active move object.
func active_skill() -> Object:
	if _state == State.ROLL:
		return _roll
	if _hero != null:
		return _hero.active_move()
	return null


func is_invulnerable() -> bool:
	if _t_closeup_left > 0.0:
		return true
	if _state == State.ROLL and _roll != null:
		return _roll.invulnerable_at(_roll_time)
	if _hero != null and _state == State.ATTACK:
		return _hero.is_action_invulnerable()
	return false


func move_input() -> Vector3:
	return _move_input()


func aim_from_input() -> void:
	_aim_from_input()


func turn_toward(direction: Vector3, max_step: float) -> void:
	_turn_toward(direction, max_step)


func accelerate_horizontal(target: Vector3, delta: float) -> void:
	_accelerate(target, delta)


func set_horizontal_velocity(horizontal: Vector3) -> void:
	_set_horizontal(horizontal)


func lunge_velocity(distance: float, time: float, t: float, direction: Vector3) -> Vector3:
	if time <= 0.0 or t >= time:
		return Vector3.ZERO
	var remaining := 1.0 - t / time
	return direction * (distance * 2.0 * remaining / time)


func collect_hits(hit_range: float, hit_arc: float) -> Array:
	var hits: Array = []
	for target in get_tree().get_nodes_in_group(&"damageable"):
		if not target is Node3D or not target.has_method(&"take_damage"):
			continue
		if target.has_method(&"is_alive") and not target.is_alive():
			continue
		var to: Vector3 = target.global_position - global_position
		to.y = 0.0
		var dist := to.length()
		var radius := 0.0
		var prop: Variant = target.get(&"hit_radius")
		if prop != null:
			radius = float(prop)
		if dist - radius > hit_range:
			continue
		if dist > radius + 0.05 and rad_to_deg(_facing.angle_to(to / dist)) > hit_arc * 0.5:
			continue
		hits.append(target)
	return hits


func hit_feedback(shake: float, hit_stop: float) -> void:
	if shake > 0.0:
		var camera := get_viewport().get_camera_3d()
		if camera != null and camera.has_method(&"add_shake"):
			camera.add_shake(shake)
	if hitstop_enabled and hit_stop > 0.0:
		_hit_stop(hit_stop)


func push_charge_feedback(active: bool, level: int, progress: float, title: String) -> void:
	_emit_charge(active, level, progress, title)


## Resolve an enemy hit. Roll i-frames are a Perfect Dodge; hero defense
## windows Deflect or Counter the hit; otherwise the player is knocked back
## unless the active hero has super armor.
func resolve_enemy_attack(attack_center: Vector3) -> bool:
	if _state == State.DEAD or _t_closeup_left > 0.0:
		return true
	if _state == State.ROLL and _roll != null and _roll.invulnerable_at(_roll_time):
		perfect_dodges += 1
		perfect_dodge.emit()
		if _hero != null:
			_hero.on_perfect_dodge(attack_center)
		CombatFx.perfect_dodge(get_parent(), global_position)
		_shake_camera(0.10)
		return true

	if _hero != null and _hero.is_action_invulnerable():
		match _hero.defense_against(attack_center):
			Hero.Defense.DEFLECT:
				attack_deflected.emit()
				_hero.on_deflect(attack_center)
				CombatFx.perfect_dodge(get_parent(), global_position)
				_shake_camera(0.10)
				return true
			Hero.Defense.COUNTER:
				attack_countered.emit()
				_hero.on_counter(attack_center)
				CombatFx.hit_ring(get_parent(), global_position + Vector3(0.0, 1.1, 0.0), Color(0.94, 0.72, 0.20), 2)
				_shake_camera(0.12)
				return true
			Hero.Defense.PERFECT_DODGE:
				perfect_dodges += 1
				perfect_dodge.emit()
				_hero.on_perfect_dodge(attack_center)
				return true
		return true

	hits_taken += 1
	if _hero != null:
		_hero.on_hit_by_enemy(attack_center)
	if not undead:
		var reduction := _hero.get_damage_reduction() if _hero != null else 0.0
		var damage := int(roundi(ENEMY_HIT_DAMAGE * (1.0 - clampf(reduction, 0.0, 1.0))))
		health = maxi(0, health - damage)
		health_changed.emit(health, MAX_HEALTH)
	if _hero == null or not _hero.has_super_armor():
		var away := global_position - attack_center
		away.y = 0.0
		if away.length_squared() < 0.0001:
			away = -_facing
		away = away.normalized()
		velocity.x = away.x * ENEMY_KNOCKBACK
		velocity.z = away.z * ENEMY_KNOCKBACK
	hit_by_attack.emit()
	_shake_camera(0.35)
	if health == 0:
		_fall_death = false
		_enter_dead_state()
	return false


func apply_knockback(direction: Vector3, distance: float) -> void:
	if _state == State.DEAD or distance <= 0.0:
		return
	if _hero != null and _hero.has_super_armor():
		return
	direction.y = 0.0
	if direction.length_squared() < 0.0001:
		return
	var away := direction.normalized()
	var speed := distance / KNOCKBACK_TIME
	velocity.x = away.x * speed
	velocity.z = away.z * speed


func _enter_dead_state() -> void:
	stop_t_closeup()
	_hitstop_token += 1
	Engine.time_scale = 1.0
	if _hero != null:
		_hero.on_player_died()
	_roll = null
	_roll_time = 0.0
	_buffered_roll = false
	_emit_charge(false, 0, 0.0, "")
	_set_horizontal(Vector3.ZERO)
	set_crouched(false)
	_set_state(State.DEAD)
	if _rig != null:
		_rig.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		_rig.position = Vector3(0.0, 0.18, 0.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player_died.emit()


func _shake_camera(amount: float) -> void:
	if not is_inside_tree():
		return
	var camera := get_viewport().get_camera_3d()
	if camera != null and camera.has_method(&"add_shake"):
		camera.add_shake(amount)


# --- Frame simulation -------------------------------------------------------

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_state_time += delta
	if _t_closeup_left > 0.0:
		_t_closeup_left = maxf(0.0, _t_closeup_left - delta)
	match _state:
		State.FREE:
			_tick_free(delta)
		State.CHARGING:
			_tick_charging(delta)
		State.ATTACK:
			pass
		State.ROLL:
			_tick_roll(delta)
		State.DEAD:
			_set_horizontal(Vector3.ZERO)

	if _state != State.DEAD and _hero != null:
		_hero.tick(delta)
		_hero.tick_t_release()

	if _buffered_roll and _hero != null and _hero.can_start_buffered_roll():
		_buffered_roll = false
		_try_start_roll(_roll_direction())

	_apply_gravity(delta)
	_tick_stamina(delta)
	_align_rotation()
	move_and_slide()
	_check_fall_death()
	if _hero != null:
		_hero.update_rig()
	if _t_closeup_left > 0.0 and _hero != null and _rig != null:
		if _rig.has_method(&"set_charge"):
			var progress := 1.0 - clampf(_t_closeup_left / maxf(_t_closeup_duration, 0.001), 0.0, 1.0)
			_rig.set_charge(2, progress)
		if _rig.has_method(&"set_pose"):
			_rig.set_pose(_hero.t_closeup_pose())


func _tick_free(_delta: float) -> void:
	if _t_closeup_left > 0.0 or (_hero != null and _hero.is_rooted()):
		_accelerate(Vector3.ZERO, _delta)
		return
	var dir := _move_input()
	if dir != Vector3.ZERO:
		_turn_toward(dir, TURN_SPEED * _delta)
	var speed := MOVE_SPEED * (CROUCH_SPEED_SCALE if _crouched else 1.0)
	_accelerate(dir * speed, _delta)


func _tick_charging(delta: float) -> void:
	var dir := _move_input()
	if dir != Vector3.ZERO:
		_turn_toward(dir, CHARGE_TURN_SPEED * delta)
	_accelerate(dir * MOVE_SPEED * Skills.CHARGE_MOVE_SCALE, delta)


func _tick_roll(delta: float) -> void:
	_roll_time += delta
	if _roll == null or _roll_time >= _roll.duration:
		if _hero != null:
			_hero.on_roll_finished()
		_set_state(State.FREE)
		return
	_set_horizontal(_lunge_velocity_raw(_roll.lunge_distance, _roll.lunge_time, _roll_time, _roll_dir))


func _apply_gravity(delta: float) -> void:
	if _state == State.ROLL or (_hero != null and _hero.ignores_gravity()):
		return
	if is_on_floor() and velocity.y <= 0.0:
		velocity.y = 0.0
		_jumps_used = 0
	else:
		velocity.y -= GRAVITY * delta


func _check_fall_death() -> void:
	if _state == State.DEAD or global_position.y >= fall_death_y:
		return
	_fall_death = true
	velocity = Vector3.ZERO
	health = 0
	health_changed.emit(health, MAX_HEALTH)
	_enter_dead_state()


func _tick_stamina(delta: float) -> void:
	if _stamina_regen_left > 0.0:
		_stamina_regen_left = maxf(0.0, _stamina_regen_left - delta)
		return
	if stamina < Skills.MAX_STAMINA:
		stamina = minf(Skills.MAX_STAMINA, stamina + Skills.STAMINA_REGEN_RATE * delta)
		stamina_changed.emit(stamina, Skills.MAX_STAMINA)


func _try_jump() -> void:
	if is_on_floor():
		set_crouched(false)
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


func _start_roll(direction: Vector3) -> void:
	stop_t_closeup()
	set_crouched(false)
	_emit_charge(false, 0, 0.0, "")
	_buffered_roll = false
	_roll_dir = direction.normalized()
	_facing = _roll_dir
	_roll = Skills.get_def(Skills.ID_ROLL)
	_roll_time = 0.0
	_set_state(State.ROLL)
	if _hero != null:
		_hero.on_roll_started()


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


## Velocity integrating an ease-out lunge of [param distance] over [param time].
func _lunge_velocity_raw(distance: float, time: float, t: float, dir: Vector3) -> Vector3:
	if time <= 0.0 or t >= time:
		return Vector3.ZERO
	var remaining := 1.0 - t / time
	return dir * (distance * 2.0 * remaining / time)


# --- Presentation -----------------------------------------------------------

func _emit_charge(active: bool, level: int, progress: float, title: String) -> void:
	if not active and not _charge_feedback_active:
		return
	_charge_feedback_active = active
	charge_changed.emit(active, level, progress, title)


func _hit_stop(duration: float) -> void:
	_hitstop_token += 1
	var token := _hitstop_token
	Engine.time_scale = 0.08
	await get_tree().create_timer(duration, true, false, true).timeout
	if token == _hitstop_token:
		Engine.time_scale = 1.0

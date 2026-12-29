@tool
class_name RoamingMonster
extends TrainingMonster
## Moving physical monster. It closes on the player and alternates two
## telegraphed attacks: a crouching lunge swipe and an upright seal slam.

enum RoamAttack { LUNGE, SLAM }

const ROAM_SPEED := 2.35
const ROAM_TURN_SPEED := 12.0
const ROAM_PREFERRED_RANGE := 1.35
const LUNGE_RANGE := 2.8
const LUNGE_DASH := 2.1
const LUNGE_HIT_RANGE := 1.55
const SLAM_RADIUS := 2.35
const ROAMING_DEFINITION_PATH := "res://resources/monsters/roaming_monster.tres"

var _roam_attack := RoamAttack.LUNGE
var _roam_next := RoamAttack.LUNGE
var _roam_windup := 0.55
var _roam_attack_time := 0.3
var _roam_recover_time := 0.45
var _roam_duration := 1.0
var _roam_elapsed := 0.0


func _ready() -> void:
	if definition == null:
		definition = load(ROAMING_DEFINITION_PATH) as RoamingMonsterDef
	super._ready()
	if Engine.is_editor_hint():
		attacks_enabled = false
	_attack_clock = _def().attack_first_delay / attack_frequency


func _physics_process(delta: float) -> void:
	if not attacks_enabled or not _alive:
		return
	var target := _find_target()
	if target == null:
		_cancel_attack()
		return
	var to_target := target.global_position - global_position
	to_target.y = 0.0
	var dist := to_target.length()
	var dir := to_target / dist if dist > 0.001 else Vector3.FORWARD
	if _attack_phase != AttackPhase.RECOVER:
		_face_direction(dir, delta)
	match _attack_phase:
		AttackPhase.IDLE:
			_attack_clock -= delta
			var preferred_range := _roam_def().roam_preferred_range
			if dist > preferred_range:
				global_position += dir * minf(_roam_def().roam_speed * delta, dist - preferred_range)
			elif dist < 0.9:
				global_position -= dir * minf(_roam_def().roam_speed * 0.6 * delta, 0.9 - dist)
			if _attack_clock <= 0.0 and dist <= _roam_def().lunge_range + 0.5:
				_begin_roam_attack(dir, dist)
		AttackPhase.TELEGRAPH:
			_attack_clock -= delta
			if _roam_attack == RoamAttack.LUNGE and dist > 1.0:
				global_position += dir * minf(_roam_def().roam_speed * 0.35 * delta, dist - 1.0)
			if _attack_clock <= 0.0:
				_execute_roam_attack(target, dir, dist)
		AttackPhase.RECOVER:
			_attack_clock -= delta
			if _attack_clock <= 0.0:
				_attack_phase = AttackPhase.IDLE
				_attack_clock = _def().attack_cooldown / attack_frequency


func apply_knockback(direction: Vector3, distance: float) -> void:
	if not _alive or distance <= 0.0:
		return
	direction.y = 0.0
	if direction.length_squared() < 0.0001:
		return
	global_position += direction.normalized() * distance
	_cancel_attack()


func _process(delta: float) -> void:
	if not _alive:
		super._process(delta)
		return
	if not attacks_enabled:
		return
	super._process(delta)
	if _attack_phase != AttackPhase.IDLE:
		_roam_elapsed += delta
	_apply_roam_anticipation()


func _roam_def() -> RoamingMonsterDef:
	if definition is RoamingMonsterDef:
		return definition as RoamingMonsterDef
	return load(ROAMING_DEFINITION_PATH) as RoamingMonsterDef


func _face_direction(dir: Vector3, delta: float) -> void:
	var target_yaw := atan2(dir.x, dir.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(_roam_def().roam_turn_speed * delta, 0.0, 1.0))


func _begin_roam_attack(_dir: Vector3, dist: float) -> void:
	_roam_attack = _roam_next
	_roam_next = RoamAttack.SLAM if _roam_next == RoamAttack.LUNGE else RoamAttack.LUNGE
	_roam_windup = _roam_def().lunge_windup if _roam_attack == RoamAttack.LUNGE else _roam_def().slam_windup
	_roam_attack_time = _roam_def().lunge_attack_time if _roam_attack == RoamAttack.LUNGE else _roam_def().slam_attack_time
	_roam_recover_time = _roam_def().lunge_recover if _roam_attack == RoamAttack.LUNGE else _roam_def().slam_recover
	_roam_duration = _roam_windup + _roam_attack_time + _roam_recover_time
	_roam_elapsed = 0.0
	_attack_clock = _roam_windup
	_attack_phase = AttackPhase.TELEGRAPH
	if _roam_attack == RoamAttack.SLAM:
		_marker.visible = true
		_marker.global_position = global_position
	elif _marker != null:
		_marker.visible = false


func _execute_roam_attack(target: Player, dir: Vector3, dist: float) -> void:
	_marker.visible = false
	if _roam_attack == RoamAttack.LUNGE:
		var dash := minf(_roam_def().lunge_dash, maxf(0.0, dist - 0.75))
		global_position += dir * dash
		CombatFx.slash_arc(get_parent(), global_position, dir, 1.65, 120.0, _def().seal_color, 1)
		if dist - dash <= _roam_def().lunge_hit_range:
			target.resolve_enemy_attack(global_position)
		_attack_phase = AttackPhase.RECOVER
		_attack_clock = _roam_recover_time
	else:
		CombatFx.enemy_burst(get_parent(), global_position, _roam_def().slam_radius, _def().seal_color)
		if _flat_distance(target.global_position, global_position) <= _roam_def().slam_radius:
			target.resolve_enemy_attack(global_position)
		_attack_phase = AttackPhase.RECOVER
		_attack_clock = _roam_recover_time


func _apply_roam_anticipation() -> void:
	if _visual == null or _anim_driven:
		return
	if _attack_phase == AttackPhase.IDLE:
		_visual.rotation_degrees = Vector3.ZERO
		_visual.scale = Vector3.ONE
		return
	var anim: StringName = _roam_def().lunge_anim if _roam_attack == RoamAttack.LUNGE else _roam_def().slam_anim
	var attack_anim: StringName = _roam_def().attack_anim
	var charge_anim: StringName = _roam_def().charge_anim
	var attack_time := _roam_elapsed - _roam_windup
	var pose: Dictionary
	if _roam_elapsed < _roam_windup:
		pose = _sample_motion(charge_anim, _roam_elapsed / _roam_windup)
	elif attack_time < _roam_attack_time:
		pose = _sample_motion(attack_anim, attack_time / _roam_attack_time)
	else:
		pose = _sample_motion(anim, (attack_time - _roam_attack_time) / _roam_recover_time)
	var visual_rot: Vector3 = pose.get(&"visual", Vector3.ZERO)
	_visual.rotation_degrees = visual_rot
	var scale_factor := 1.0 + 0.06 * clampf(_roam_elapsed / _roam_windup, 0.0, 1.0)
	_visual.scale = Vector3(scale_factor, 1.0 / scale_factor, scale_factor)
	if _marker != null and _marker.visible:
		_marker.global_position = global_position


func _cancel_attack() -> void:
	_attack_phase = AttackPhase.IDLE
	_roam_elapsed = 0.0
	_attack_clock = _def().attack_cooldown / attack_frequency
	_attack_glow = 0.0
	if _marker != null:
		_marker.visible = false
	if _visual != null:
		_visual.rotation_degrees = Vector3.ZERO

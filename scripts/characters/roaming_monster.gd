class_name RoamingMonster
extends TrainingMonster
## Moving physical monster. It closes on the player and alternates two
## telegraphed attacks: a crouching lunge swipe and an upright seal slam.

enum RoamAttack { LUNGE, SLAM }

const ROAM_SPEED := 2.35
const ROAM_TURN_SPEED := 12.0
const ROAM_PREFERRED_RANGE := 1.35
const LUNGE_WINDUP := 0.55
const SLAM_WINDUP := 0.95
const LUNGE_RECOVER := 0.45
const SLAM_RECOVER := 0.70
const LUNGE_RANGE := 2.8
const LUNGE_DASH := 2.1
const LUNGE_HIT_RANGE := 1.55
const SLAM_RADIUS := 2.35

var _roam_attack := RoamAttack.LUNGE
var _roam_next := RoamAttack.LUNGE
var _roam_windup := LUNGE_WINDUP


func display_name() -> String:
	return "INK STALKER"


func _ready() -> void:
	super._ready()
	_attack_clock = ATTACK_FIRST_DELAY / attack_frequency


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
			if dist > ROAM_PREFERRED_RANGE:
				global_position += dir * minf(ROAM_SPEED * delta, dist - ROAM_PREFERRED_RANGE)
			elif dist < 0.9:
				global_position -= dir * minf(ROAM_SPEED * 0.6 * delta, 0.9 - dist)
			if _attack_clock <= 0.0 and dist <= LUNGE_RANGE + 0.5:
				_begin_roam_attack(dir, dist)
		AttackPhase.TELEGRAPH:
			_attack_clock -= delta
			if _roam_attack == RoamAttack.LUNGE and dist > 1.0:
				global_position += dir * minf(ROAM_SPEED * 0.35 * delta, dist - 1.0)
			if _attack_clock <= 0.0:
				_execute_roam_attack(target, dir, dist)
		AttackPhase.RECOVER:
			_attack_clock -= delta
			if _attack_clock <= 0.0:
				_attack_phase = AttackPhase.IDLE
				_attack_clock = ATTACK_COOLDOWN / attack_frequency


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
	_apply_roam_anticipation()


func _face_direction(dir: Vector3, delta: float) -> void:
	var target_yaw := atan2(dir.x, dir.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(ROAM_TURN_SPEED * delta, 0.0, 1.0))


func _begin_roam_attack(_dir: Vector3, dist: float) -> void:
	_roam_attack = _roam_next
	_roam_next = RoamAttack.SLAM if _roam_next == RoamAttack.LUNGE else RoamAttack.LUNGE
	_roam_windup = LUNGE_WINDUP if _roam_attack == RoamAttack.LUNGE else SLAM_WINDUP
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
		var dash := minf(LUNGE_DASH, maxf(0.0, dist - 0.75))
		global_position += dir * dash
		CombatFx.slash_arc(get_parent(), global_position, dir, 1.65, 120.0, SEAL_COLOR, 1)
		if dist - dash <= LUNGE_HIT_RANGE:
			target.resolve_enemy_attack(global_position)
		_attack_phase = AttackPhase.RECOVER
		_attack_clock = LUNGE_RECOVER
	else:
		CombatFx.enemy_burst(get_parent(), global_position, SLAM_RADIUS, SEAL_COLOR)
		if _flat_distance(target.global_position, global_position) <= SLAM_RADIUS:
			target.resolve_enemy_attack(global_position)
		_attack_phase = AttackPhase.RECOVER
		_attack_clock = SLAM_RECOVER


func _apply_roam_anticipation() -> void:
	if _visual == null:
		return
	if _attack_phase != AttackPhase.TELEGRAPH:
		_visual.rotation_degrees = Vector3.ZERO
		return
	var progress := 1.0 - clampf(_attack_clock / _roam_windup, 0.0, 1.0)
	if _roam_attack == RoamAttack.LUNGE:
		_visual.rotation_degrees = Vector3(18.0 * progress, 0.0, 0.0)
		_visual.scale *= Vector3(1.0 + 0.10 * progress, 1.0 - 0.18 * progress, 1.0 + 0.10 * progress)
	else:
		_visual.rotation_degrees = Vector3(-10.0 * progress, 360.0 * progress, 0.0)
		_visual.scale *= Vector3(1.0 - 0.06 * progress, 1.0 + 0.14 * progress, 1.0 - 0.06 * progress)
	if _marker != null and _marker.visible:
		_marker.global_position = global_position


func _cancel_attack() -> void:
	_attack_phase = AttackPhase.IDLE
	_attack_clock = ATTACK_COOLDOWN / attack_frequency
	_attack_glow = 0.0
	if _marker != null:
		_marker.visible = false
	if _visual != null:
		_visual.rotation_degrees = Vector3.ZERO
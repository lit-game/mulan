@tool
class_name MulanRig
extends StickmanRig
## Procedural Hua Mulan rig.
##
## Reuses the stick-figure joint/blending machinery from StickmanRig but builds
## dual light blades plus a side-dragged great sword. Form visibility and pose
## names are driven by MulanHero.

const GOLD := Color(0.86, 0.62, 0.18)
const ARMOR_GOLD := Color(0.74, 0.52, 0.16)
const PETAL := Color(0.80, 0.16, 0.12)

## Heavy great-sword grip offset from the right hand, in right-elbow local space
## (x = hand-right, y = up, z = hand-back); the sword follows the hand on every motion.
const HEAVY_GRIP_OFFSET := Vector3(0.28, -0.16, 0.03)
## Cancels the hilt mesh's offset inside the 90-degree-rotated sword model so
## the visible hilt sits exactly on the hand joint.
const HEAVY_HILT_ANCHOR := Vector3(0.0, -0.06, 0.0)
const HEAVY_IK_REACH_EPS := 0.01
## Reusable leap-slash motion: overhead raise -> forward smash -> one-knee kneel ->
## rise -> sword sweeps back. The forward dash, if any, is driven by the action's lunge.
const MOTION_LEAP_SLASH := &"leap_slash"
const MOTION_LIGHT_SLASH := &"light_slash"
const MOTION_HEAVY_SLASH := &"heavy_slash"
## Clip progress where the slam lands; motion time is remapped around the action's hit time.
const MOTION_IMPACT_U := 0.43
## Heavy carrying pose: chest right-yaw and head counter-yaw.
const HEAVY_IDLE_CHEST_YAW := -46.0
const HEAVY_IDLE_HEAD_YAW := 20.0
const HEAVY_RUN_CHEST_YAW := -42.0
const HEAVY_RUN_HEAD_YAW := 18.0
## Heavy carrying pose: right arm tuck and elbow bend.
const HEAVY_ARM_R := Vector3(-32.0, 0.0, -18.0)
const HEAVY_ELBOW_R := Vector3(90.0, 0.0, 0.0)
## Left-hand hilt IK: stop slightly short of a fully straight arm.

const RIG_JOINTS: Array[StringName] = [
	&"hips", &"chest", &"head",
	&"arm_l", &"elbow_l", &"arm_r", &"elbow_r",
	&"leg_l", &"knee_l", &"leg_r", &"knee_r",
	&"weapon", &"weapon_l", &"heavy_weapon",
]

static var MULAN_POSES: Dictionary = _build_mulan_poses()

## Each motion lists [normalized_progress, pose_name] keys; set_motion() blends them.
const MOTION_DIR := "res://resources/motions/mulan"
static var MOTION_CLIPS: Dictionary = _load_motion_clips()


static func _load_motion_clips() -> Dictionary:
	var clips: Dictionary = {}
	var dir := DirAccess.open(MOTION_DIR)
	if dir == null:
		return clips
	dir.list_dir_begin()
	var file := dir.get_next()
	while file != "":
		if file.get_extension() == "tres":
			var path := "%s/%s" % [MOTION_DIR, file]
			var asset = load(path)
			if asset is MotionDef:
				clips[asset.id] = asset
		file = dir.get_next()
	dir.list_dir_end()
	return clips

var _form: StringName = &"light"
var _blade_l_mat: StandardMaterial3D
var _blade_r_mat: StandardMaterial3D
var _heavy_mat: StandardMaterial3D
var _heavy_model: Node3D
var _heavy_slash_spin := false
var _heavy_desired_basis := Basis.IDENTITY
var _windmill_active := false
var _windmill_angle := 0.0


func _ready() -> void:
	if _built:
		return
	_built = true
	_build_mulan()
	set_form(&"light")
	set_pose(&"idle_light")
	_current = _target.duplicate(true)
	_current_pos = _target_pos
	_apply()


func _process(delta: float) -> void:
	if _anim_driven:
		return
	_time += delta
	if _active_pose == &"run_light" or _active_pose == &"run_heavy":
		_run_phase += delta * 13.0
	elif _active_pose == &"crouch_run":
		_run_phase += delta * 9.0
	var blend := 40.0 if MOTION_CLIPS.has(_active_pose) else 16.0
	var k := 1.0 - exp(-blend * delta)
	for joint in RIG_JOINTS:
		if _current.has(joint) and _target.has(joint):
			_current[joint] = (_current[joint] as Vector3).lerp(_target[joint], k)
	_current_pos = _current_pos.lerp(_target_pos, k)
	_apply()
	_update_feedback()


func set_pose(pose_name: StringName) -> void:
	assert(MULAN_POSES.has(pose_name), "Unknown Mulan rig pose: %s" % pose_name)
	if pose_name == _active_pose:
		return
	_active_pose = pose_name
	var pose: Dictionary = MULAN_POSES[pose_name]
	for joint in RIG_JOINTS:
		_target[joint] = _deg_vec(pose.get(joint, Vector3.ZERO))
	_target_pos = pose[&"hips_pos"] as Vector3
	if pose_name == &"run_light" or pose_name == &"run_heavy" or pose_name == &"crouch_run":
		_run_phase = 0.0
	_update_weapon_visibility()


## Plays a reusable multi-phase motion over [elapsed, duration]; when impact_time
## is non-negative, the slam lands exactly at that time and recovery fills the rest.
func set_motion(motion: StringName, elapsed: float, duration: float, impact_time: float = -1.0) -> void:
	var motion_def := _motion_def(motion)
	if motion_def == null:
		return
	var keys: Array[MotionKey] = motion_def.keys
	if keys.is_empty():
		return
	var p := 0.0
	if impact_time >= 0.0 and impact_time < duration:
		if elapsed <= impact_time:
			p = motion_def.impact_u * elapsed / maxf(impact_time, 0.001)
		else:
			var span := maxf(duration - impact_time, 0.001)
			p = motion_def.impact_u + (1.0 - motion_def.impact_u) * (elapsed - impact_time) / span
	else:
		p = elapsed / maxf(duration, 0.001)
	p = clampf(p, 0.0, 1.0)
	var from_key: MotionKey = keys[0]
	var to_key: MotionKey = keys[keys.size() - 1]
	for i in keys.size() - 1:
		if p >= float(keys[i].time) and p <= float(keys[i + 1].time):
			from_key = keys[i]
			to_key = keys[i + 1]
			break
	var span := maxf(float(to_key.time) - float(from_key.time), 0.0001)
	var w := smoothstep(0.0, 1.0, (p - float(from_key.time)) / span)
	var from_pose: Dictionary = MULAN_POSES[from_key.pose]
	var to_pose: Dictionary = MULAN_POSES[to_key.pose]
	_active_pose = motion
	for joint in RIG_JOINTS:
		var a := _deg_vec(from_pose.get(joint, Vector3.ZERO))
		var b := _deg_vec(to_pose.get(joint, Vector3.ZERO))
		_target[joint] = a.lerp(b, w)
	_target_pos = (from_pose[&"hips_pos"] as Vector3).lerp(to_pose[&"hips_pos"] as Vector3, w)
	_update_weapon_visibility()


static func _motion_def(motion: StringName) -> MotionDef:
	var entry: Variant = MOTION_CLIPS.get(motion)
	return entry as MotionDef


## &"light" shows the dual blades, &"heavy" the side-dragged great sword.
func set_form(form_name: StringName) -> void:
	_form = &"heavy" if form_name == &"heavy" else &"light"
	if _joints.has(&"weapon"):
		_update_weapon_visibility()


func _build_mulan() -> void:
	var ink := _material(INK)
	var red := _material(RED)
	var dark := _material(DARK)
	var gold := _material(ARMOR_GOLD)
	_blade_l_mat = _material(STEEL)
	_blade_r_mat = _material(STEEL)
	_heavy_mat = _material(STEEL)

	_spin = _node(self, &"Spin", Vector3(0.0, HIP_HEIGHT, 0.0))
	_joints[&"hips"] = _node(_spin, &"hips", Vector3.ZERO)

	# Legs.
	for side in [&"l", &"r"]:
		var sx := -1.0 if side == &"l" else 1.0
		var leg := _joint(&"leg_" + side, Vector3(0.13 * sx, -0.03, 0.0))
		_limb(leg, 0.055, THIGH_LEN, ink)
		var knee := _joint(&"knee_" + side, Vector3(0.0, -THIGH_LEN, 0.0), leg)
		_limb(knee, 0.048, SHIN_LEN, ink)
		_mesh(knee, _box_mesh(Vector3(0.13, 0.07, 0.27)), ink, Vector3(0.0, -SHIN_LEN, -0.06))
		_mesh(knee, _box_mesh(Vector3(0.11, 0.09, 0.12)), gold, Vector3(0.0, -SHIN_LEN + 0.16, -0.02))

	# Torso, armor plates and red waist sash.
	var chest := _joint(&"chest", Vector3(0.0, 0.02, 0.0))
	_mesh(chest, _capsule_mesh(0.085, 0.62), ink, Vector3(0.0, 0.30, 0.0))
	# _mesh(chest, _box_mesh(Vector3(0.24, 0.22, 0.05)), gold, Vector3(0.0, 0.36, -0.085))
	_mesh(chest, _box_mesh(Vector3(0.16, 0.08, 0.06)), red, Vector3(0.0, 0.20, -0.088))
	_mesh(chest, _box_mesh(Vector3(0.28, 0.055, 0.21)), red, Vector3(0.0, 0.02, 0.0))

	# Head, long red ribbons.
	var head := _joint(&"head", Vector3(0.0, 0.68, 0.0), chest)
	_mesh(head, _sphere_mesh(0.15), ink, Vector3(0.0, 0.12, 0.0))
	# _mesh(head, _box_mesh(Vector3(0.24, 0.045, 0.20)), gold, Vector3(0.0, 0.215, 0.0))
	var ribbon_a := _mesh(head, _box_mesh(Vector3(0.042, 0.48, 0.02)), red, Vector3(8.0, 8.0, 17.0))
	ribbon_a.name = "RibbonA"
	ribbon_a.rotation_degrees = Vector3(24.0, 0.0, -15.0)
	var ribbon_b := _mesh(head, _box_mesh(Vector3(0.036, 0.38, 0.02)), red, Vector3(-4.0, 3.0, 20.0))
	ribbon_b.name = "RibbonB"
	ribbon_b.rotation_degrees = Vector3(34.0, 0.0, 20.0)

	# Arms with gold shoulder guards.
	for side in [&"l", &"r"]:
		var sx := -1.0 if side == &"l" else 1.0
		var arm := _joint(&"arm_" + side, Vector3(0.22 * sx, 0.53, 0.0), chest)
		_limb(arm, 0.052, UPPER_ARM, ink)
		# _mesh(arm, _sphere_mesh(0.085), gold, Vector3(0.0, 0.02, 0.0))
		var elbow := _joint(&"elbow_" + side, Vector3(0.0, -UPPER_ARM, 0.0), arm)
		_limb(elbow, 0.046, FOREARM, ink)
		_mesh(elbow, _sphere_mesh(0.062), ink, Vector3(0.0, -FOREARM, 0.0))
		_mesh(elbow, _box_mesh(Vector3(0.10, 0.12, 0.10)), red, Vector3(0.0, -FOREARM + 0.11, 0.0))

	# Dual light blades.
	var weapon_r := _joint(&"weapon", Vector3(0.0, -FOREARM, 0.0), _joints[&"elbow_r"])
	_build_light_blade(weapon_r, _blade_r_mat, red, dark)
	var weapon_l := _joint(&"weapon_l", Vector3(0.0, -FOREARM, 0.0), _joints[&"elbow_l"])
	_build_light_blade(weapon_l, _blade_l_mat, red, dark)

	# Heavy great sword held in the right hand, with spin-space orientation
	# preserved by _apply() so poses stay readable as trailing/windup angles.
	var heavy := _node(_joints[&"elbow_r"], &"heavy_weapon", Vector3(0.0, -FOREARM, 0.0))
	_joints[&"heavy_weapon"] = heavy
	_build_heavy_blade(heavy, red, dark, gold)

	_build_charge_ring()


func _build_light_blade(weapon: Node3D, blade_mat: StandardMaterial3D, red: Material, dark: Material) -> void:
	var model := _sword_model(weapon)
	_mesh(model, _capsule_mesh(0.030, 0.28, 6), dark, Vector3(0.0, 0.0, 0.0))
	_mesh(model, _sphere_mesh(0.048), red, Vector3(0.0, 0.16, 0.0))
	_mesh(model, _box_mesh(Vector3(0.19, 0.042, 0.06)), _material(GOLD), Vector3(0.0, -0.14, 0.0))
	_mesh(model, _box_mesh(Vector3(0.095, 0.62, 0.035)), blade_mat, Vector3(0.0, -0.46, 0.0))
	_mesh(model, _box_mesh(Vector3(0.025, 0.58, 0.041)), dark, Vector3(0.0, -0.47, 0.0))
	var tip_mesh := CylinderMesh.new()
	tip_mesh.top_radius = 0.0
	tip_mesh.bottom_radius = 0.085
	tip_mesh.height = 0.16
	tip_mesh.radial_segments = 4
	tip_mesh.rings = 1
	var tip := _mesh(model, tip_mesh, blade_mat, Vector3(0.0, -0.85, 0.0))
	tip.rotation_degrees = Vector3(180.0, 0.0, 0.0)
	tip.scale = Vector3(0.95, 1.0, 0.36)


func _build_heavy_blade(heavy: Node3D, red: Material, dark: Material, gold: Material) -> void:
	var model := _sword_model(heavy)
	_heavy_model = model
	_mesh(model, _capsule_mesh(0.046, 0.40, 6), dark, Vector3(0.0, 0.06, 0.0))
	_mesh(model, _sphere_mesh(0.070), red, Vector3(0.0, 0.26, 0.0))
	_mesh(model, _box_mesh(Vector3(0.15, 0.34, 0.045)), red, Vector3(0.0, 0.42, 0.09))
	_mesh(model, _box_mesh(Vector3(0.52, 0.095, 0.17)), gold, Vector3(0.0, -0.14, 0.0))
	_mesh(model, _box_mesh(Vector3(0.36, 1.04, 0.09)), _heavy_mat, Vector3(0.0, -0.70, 0.0))
	_mesh(model, _box_mesh(Vector3(0.075, 0.94, 0.10)), dark, Vector3(0.0, -0.71, 0.0))
	_mesh(model, _box_mesh(Vector3(0.45, 0.06, 0.11)), gold, Vector3(0.0, -0.24, 0.0))
	var tip_mesh := CylinderMesh.new()
	tip_mesh.top_radius = 0.0
	tip_mesh.bottom_radius = 0.25
	tip_mesh.height = 0.30
	tip_mesh.radial_segments = 4
	tip_mesh.rings = 1
	var tip := _mesh(model, tip_mesh, _heavy_mat, Vector3(0.0, -1.37, 0.0))
	tip.rotation_degrees = Vector3(180.0, 0.0, 0.0)
	tip.scale = Vector3(0.34 / 0.25, 1.0, 0.085 / 0.25)


func _apply() -> void:
	if _windmill_active:
		_spin.basis = Basis(Vector3(0.0, 0.0, 1.0), -PI * 0.5) * Basis(Vector3.UP, _windmill_angle)
	else:
		_spin.rotation = Vector3(_roll_angle, 0.0, 0.0)
	_update_weapon_visibility()
	var extra := _procedural_offsets()
	for joint in RIG_JOINTS:
		if not _joints.has(joint) or joint == &"heavy_weapon":
			continue
		var rot: Vector3 = _current.get(joint, Vector3.ZERO) + extra.get(joint, Vector3.ZERO)
		_joints[joint].rotation = rot
	_joints[&"hips"].position = _current_pos + extra.get(&"hips_pos", Vector3.ZERO)
	_apply_heavy_grip(extra)
	_apply_left_hilt_ik()


func _apply_left_hilt_ik() -> void:
	if _form != &"heavy":
		return
	if not _joints.has_all([&"chest", &"arm_l", &"elbow_l", &"arm_r", &"elbow_r", &"heavy_weapon"]):
		return
	var heavy: Node3D = _joints[&"heavy_weapon"]
	if not heavy.visible:
		return
	var arm: Node3D = _joints[&"arm_l"]
	var elbow: Node3D = _joints[&"elbow_l"]
	var arm_r: Node3D = _joints[&"arm_r"]
	var elbow_r: Node3D = _joints[&"elbow_r"]
	var chest: Node3D = _joints[&"chest"]
	var reach: float = UPPER_ARM + FOREARM - HEAVY_IK_REACH_EPS
	var left_shoulder: Vector3 = arm.position
	var left_shoulder_global: Vector3 = chest.global_transform * left_shoulder
	var hand_local: Vector3 = Vector3(0.0, -FOREARM, 0.0)
	var hand_global: Vector3 = elbow_r.global_transform * hand_local
	var hilt_global: Vector3 = hand_global + chest.global_transform.basis * HEAVY_GRIP_OFFSET
	var to_hilt: Vector3 = hilt_global - left_shoulder_global
	if to_hilt.length() > reach:
		hilt_global = left_shoulder_global + to_hilt.normalized() * reach
	var right_target: Vector3 = chest.global_transform.basis.inverse() * (hilt_global - chest.global_position)
	var right := _solve_two_bone(arm_r.position, right_target, -1.0)
	arm_r.rotation = right[0]
	elbow_r.rotation = right[1]
	var actual_parent := Basis.from_euler(_joints[&"hips"].rotation)
	actual_parent *= Basis.from_euler(chest.rotation)
	actual_parent *= Basis.from_euler(arm_r.rotation)
	actual_parent *= Basis.from_euler(elbow_r.rotation)
	heavy.basis = actual_parent.inverse() * _heavy_desired_basis
	var target: Vector3 = chest.global_transform.basis.inverse() * (hilt_global - chest.global_position)
	var left := _solve_two_bone(left_shoulder, target)
	arm.rotation = left[0]
	elbow.rotation = left[1]


func _solve_two_bone(shoulder: Vector3, target: Vector3, bend_sign: float = 1.0) -> Array:
	var to_target: Vector3 = target - shoulder
	var reach: float = UPPER_ARM + FOREARM - HEAVY_IK_REACH_EPS
	var dist: float = clampf(to_target.length(), 0.05, reach)
	var dir: Vector3 = to_target.normalized()
	var cos_shoulder: float = clampf(
		(UPPER_ARM * UPPER_ARM + dist * dist - FOREARM * FOREARM) / (2.0 * UPPER_ARM * dist),
		-1.0, 1.0
	)
	var shoulder_angle: float = acos(cos_shoulder)
	var pole: Vector3 = dir.cross(Vector3(0.0, 1.0, 0.0))
	if pole.length_squared() < 0.001:
		pole = Vector3(1.0, 0.0, 0.0)
	pole = pole.normalized()
	var upper_dir: Vector3 = dir.rotated(pole, shoulder_angle * bend_sign).normalized()
	var elbow_pos: Vector3 = shoulder + upper_dir * UPPER_ARM
	var fore_dir: Vector3 = (target - elbow_pos).normalized()
	var arm_basis := _bone_basis(upper_dir)
	var fore_basis := _bone_basis(fore_dir)
	return [arm_basis.get_euler(), (arm_basis.inverse() * fore_basis).get_euler()]


func _bone_basis(direction: Vector3) -> Basis:
	var y_axis: Vector3 = -direction
	var side: Vector3 = y_axis.cross(Vector3(0.0, 0.0, 1.0))
	if side.length_squared() < 0.001:
		side = y_axis.cross(Vector3(1.0, 0.0, 0.0))
	side = side.normalized()
	var z_axis: Vector3 = side.cross(y_axis).normalized()
	return Basis(side, y_axis, z_axis)


func set_heavy_slash_spin(on: bool) -> void:
	_heavy_slash_spin = on


func set_windmill_spin(active: bool, angle: float = 0.0) -> void:
	_windmill_active = active
	_windmill_angle = angle


func _apply_heavy_grip(extra: Dictionary) -> void:
	if not _joints.has(&"heavy_weapon"):
		return
	if _heavy_model != null and is_instance_valid(_heavy_model):
		_heavy_model.rotation_degrees = Vector3(0.0, 90.0 if not _heavy_slash_spin else 0.0, 0.0)
	var desired: Vector3 = _current.get(&"heavy_weapon", Vector3.ZERO) + extra.get(&"heavy_weapon", Vector3.ZERO)
	var parent_basis := Basis.from_euler(_current.get(&"hips", Vector3.ZERO))
	parent_basis *= Basis.from_euler(_current.get(&"chest", Vector3.ZERO) + extra.get(&"chest", Vector3.ZERO))
	parent_basis *= Basis.from_euler(_current.get(&"arm_r", Vector3.ZERO) + extra.get(&"arm_r", Vector3.ZERO))
	parent_basis *= Basis.from_euler(_current.get(&"elbow_r", Vector3.ZERO) + extra.get(&"elbow_r", Vector3.ZERO))
	var heavy: Node3D = _joints[&"heavy_weapon"]
	_heavy_desired_basis = Basis.from_euler(desired)
	heavy.basis = parent_basis.inverse() * _heavy_desired_basis
	if _form == &"heavy" and heavy.visible and _heavy_model != null and is_instance_valid(_heavy_model):
		_heavy_model.position = HEAVY_HILT_ANCHOR


func _update_weapon_visibility() -> void:
	if not _joints.has(&"weapon"):
		return
	var is_heavy := _form == &"heavy"
	var hide_right := _active_pose == &"light_throw"
	_joints[&"weapon"].visible = not is_heavy and not hide_right
	if _joints.has(&"weapon_l"):
		_joints[&"weapon_l"].visible = not is_heavy
	if _joints.has(&"heavy_weapon"):
		_joints[&"heavy_weapon"].visible = is_heavy


func _procedural_offsets() -> Dictionary:
	match _active_pose:
		&"idle_light", &"idle_heavy":
			var breath := sin(_time * 1.9)
			return {
				&"chest": Vector3(breath * 0.022, 0.0, 0.0),
				&"hips_pos": Vector3(0.0, breath * 0.012, 0.0),
				&"weapon": Vector3(breath * 0.03, 0.0, 0.0),
				&"weapon_l": Vector3(breath * 0.03, 0.0, 0.0),
				&"heavy_weapon": Vector3(breath * 0.02, 0.0, 0.0),
			}
		&"run_light", &"run_heavy":
			var s := sin(_run_phase)
			var c := cos(_run_phase)
			return {
				&"leg_l": Vector3(s * 0.80, 0.0, 0.0),
				&"leg_r": Vector3(-s * 0.80, 0.0, 0.0),
				&"knee_l": Vector3(-0.20 - 0.90 * maxf(0.0, -s), 0.0, 0.0),
				&"knee_r": Vector3(-0.20 - 0.90 * maxf(0.0, s), 0.0, 0.0),
				&"hips_pos": Vector3(0.0, 0.045 * absf(c), 0.0),
				&"chest": Vector3(0.0, c * 0.06, 0.0),
				&"weapon": Vector3(0.0, 0.0, c * 0.14),
				&"weapon_l": Vector3(0.0, 0.0, -c * 0.14),
				&"heavy_weapon": Vector3(-0.04 * c, 0.0, c * 0.06),
			}
		&"crouch_idle":
			var breath := sin(_time * 2.1)
			return {
				&"chest": Vector3(breath * 0.02, 0.0, 0.0),
				&"hips_pos": Vector3(0.0, breath * 0.008, 0.0),
			}
		&"crouch_run":
			var s := sin(_run_phase)
			var c := cos(_run_phase)
			return {
				&"leg_l": Vector3(s * 0.42, 0.0, 0.0),
				&"leg_r": Vector3(-s * 0.42, 0.0, 0.0),
				&"knee_l": Vector3(-0.12 - 0.36 * maxf(0.0, -s), 0.0, 0.0),
				&"knee_r": Vector3(-0.12 - 0.36 * maxf(0.0, s), 0.0, 0.0),
				&"hips_pos": Vector3(0.0, 0.02 * absf(c), 0.0),
				&"chest": Vector3(0.0, c * 0.045, 0.0),
			}
	if _charge_level >= 0:
		var amp := 0.004 + 0.005 * float(_charge_level)
		var tremble := sin(_time * 52.0)
		return {
			&"weapon": Vector3(tremble * amp, 0.0, tremble * amp * 0.6),
			&"weapon_l": Vector3(tremble * amp, 0.0, -tremble * amp * 0.6),
			&"heavy_weapon": Vector3(tremble * amp, 0.0, tremble * amp * 0.6),
			&"chest": Vector3(sin(_time * 47.0) * amp * 0.6, 0.0, 0.0),
		}
	return {}


func _update_feedback() -> void:
	_ring.visible = _charge_level >= 0
	if _ring.visible:
		var pulse := 0.5 + 0.5 * sin(_time * (8.0 + 4.0 * _charge_level))
		var boil := pulse * 0.10 if _charge_level >= 2 else 0.0
		var s := 0.74 + 0.32 * _charge_progress + boil
		_ring.scale = Vector3(s, 1.0, s)
		_ring_mat.albedo_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.55 + 0.10 * _charge_level + 0.15 * pulse)

	var blade_color := STEEL
	if _charge_level >= 0:
		var pulse_boost := 0.12 * sin(_time * 14.0)
		var glow := clampf(0.30 + 0.18 * _charge_level + pulse_boost, 0.0, 1.0)
		blade_color = STEEL.lerp(GOLD, glow)
	if _blade_l_mat != null:
		_blade_l_mat.albedo_color = blade_color
	if _blade_r_mat != null:
		_blade_r_mat.albedo_color = blade_color
	if _heavy_mat != null:
		_heavy_mat.albedo_color = blade_color


# --- Pose library -----------------------------------------------------------

static func _mp(key: StringName, overrides: Dictionary) -> Array:
	var pose := {
		&"hips_pos": Vector3.ZERO,
		&"hips": Vector3.ZERO,
		&"chest": Vector3.ZERO,
		&"head": Vector3.ZERO,
		&"arm_l": Vector3.ZERO,
		&"elbow_l": Vector3.ZERO,
		&"arm_r": Vector3.ZERO,
		&"elbow_r": Vector3.ZERO,
		&"leg_l": Vector3.ZERO,
		&"knee_l": Vector3.ZERO,
		&"leg_r": Vector3.ZERO,
		&"knee_r": Vector3.ZERO,
		&"weapon": Vector3.ZERO,
		&"weapon_l": Vector3.ZERO,
		&"heavy_weapon": Vector3.ZERO,
	}
	for key_name in overrides:
		pose[key_name] = overrides[key_name]
	return [key, pose]


static func _build_mulan_poses() -> Dictionary:
	var entries: Array = [
		_mp(&"idle_light", {
			&"hips_pos": Vector3(0.0, -0.04, 0.0),
			&"chest": Vector3(-3.0, 0.0, 0.0), &"head": Vector3(2.0, 0.0, 0.0),
			&"arm_r": Vector3(8.0, 0.0, 16.0), &"elbow_r": Vector3(24.0, 0.0, 0.0), &"weapon": Vector3(-106.0, 0.0, 0.0),
			&"arm_l": Vector3(8.0, 0.0, -16.0), &"elbow_l": Vector3(24.0, 0.0, 0.0), &"weapon_l": Vector3(-76.0, 0.0, 0.0),
			&"leg_l": Vector3(10.0, 0.0, -5.0), &"knee_l": Vector3(-14.0, 0.0, 0.0),
			&"leg_r": Vector3(-8.0, 0.0, 5.0), &"knee_r": Vector3(-10.0, 0.0, 0.0),
		}),
		_mp(&"run_light", {
			&"hips_pos": Vector3(0.0, -0.05, 0.0),
			&"chest": Vector3(-16.0, 0.0, 0.0), &"head": Vector3(10.0, 0.0, 0.0),
			&"arm_r": Vector3(-30.0, 0.0, 26.0), &"elbow_r": Vector3(40.0, 0.0, 0.0), &"weapon": Vector3(-70.0, 0.0, 0.0),
			&"arm_l": Vector3(38.0, 0.0, -26.0), &"elbow_l": Vector3(55.0, 0.0, 0.0), &"weapon_l": Vector3(-135.0, 0.0, 0.0),
			&"leg_l": Vector3(8.0, 0.0, -4.0), &"leg_r": Vector3(-8.0, 0.0, 4.0),
		}),
		_mp(&"idle_heavy", {
			&"hips_pos": Vector3(0.0, -0.07, 0.0),
			&"chest": Vector3(-8.0, HEAVY_IDLE_CHEST_YAW, 0.0), &"head": Vector3(5.0, HEAVY_IDLE_HEAD_YAW, 0.0),
			&"arm_r": HEAVY_ARM_R, &"elbow_r": HEAVY_ELBOW_R,
			&"arm_l": Vector3(18.0, 0.0, 30.0), &"elbow_l": Vector3(44.0, 0.0, 8.0),
			&"heavy_weapon": Vector3(-70.0, 0.0, 6.0),
			&"leg_l": Vector3(12.0, 0.0, -6.0), &"knee_l": Vector3(-16.0, 0.0, 0.0),
			&"leg_r": Vector3(-10.0, 0.0, 6.0), &"knee_r": Vector3(-12.0, 0.0, 0.0),
		}),
		_mp(&"run_heavy", {
			&"hips_pos": Vector3(0.0, -0.08, 0.0),
			&"chest": Vector3(-16.0, HEAVY_RUN_CHEST_YAW, 0.0), &"head": Vector3(10.0, HEAVY_RUN_HEAD_YAW, 0.0),
			&"arm_r": HEAVY_ARM_R, &"elbow_r": HEAVY_ELBOW_R,
			&"arm_l": Vector3(42.0, 0.0, -6.0), &"elbow_l": Vector3(55.0, 0.0, 0.0),
			&"heavy_weapon": Vector3(-76.0, 0.0, 8.0),
			&"leg_l": Vector3(8.0, 0.0, -4.0), &"leg_r": Vector3(-8.0, 0.0, 4.0),
		}),
		_mp(&"crouch_idle", {
			&"hips_pos": Vector3(0.0, -0.36, 0.0),
			&"chest": Vector3(-24.0, 0.0, 0.0), &"head": Vector3(14.0, 0.0, 0.0),
			&"arm_r": Vector3(32.0, 0.0, 20.0), &"elbow_r": Vector3(105.0, 0.0, 0.0), &"weapon": Vector3(50.0, 0.0, 0.0),
			&"arm_l": Vector3(32.0, 0.0, -20.0), &"elbow_l": Vector3(105.0, 0.0, 0.0), &"weapon_l": Vector3(50.0, 0.0, 0.0),
			&"heavy_weapon": Vector3(18.0, 0.0, 20.0),
			&"leg_l": Vector3(62.0, 0.0, -8.0), &"knee_l": Vector3(-108.0, 0.0, 0.0),
			&"leg_r": Vector3(50.0, 0.0, 8.0), &"knee_r": Vector3(-98.0, 0.0, 0.0),
		}),
		_mp(&"crouch_run", {
			&"hips_pos": Vector3(0.0, -0.34, 0.0),
			&"chest": Vector3(-30.0, 0.0, 0.0), &"head": Vector3(18.0, 0.0, 0.0),
			&"arm_r": Vector3(5.0, 0.0, 26.0), &"elbow_r": Vector3(70.0, 0.0, 0.0), &"weapon": Vector3(25.0, 0.0, 0.0),
			&"arm_l": Vector3(35.0, 0.0, -20.0), &"elbow_l": Vector3(70.0, 0.0, 0.0), &"weapon_l": Vector3(25.0, 0.0, 0.0),
			&"heavy_weapon": Vector3(16.0, 0.0, 22.0),
			&"leg_l": Vector3(58.0, 0.0, -7.0), &"knee_l": Vector3(-104.0, 0.0, 0.0),
			&"leg_r": Vector3(48.0, 0.0, 7.0), &"knee_r": Vector3(-96.0, 0.0, 0.0),
		}),
		_mp(&"jump_rise", {
			&"hips_pos": Vector3(0.0, -0.02, 0.0),
			&"chest": Vector3(-10.0, 0.0, 0.0), &"head": Vector3(6.0, 0.0, 0.0),
			&"arm_r": Vector3(-25.0, 0.0, 30.0), &"elbow_r": Vector3(65.0, 0.0, 0.0), &"weapon": Vector3(-15.0, 0.0, 0.0),
			&"arm_l": Vector3(-45.0, 0.0, -25.0), &"elbow_l": Vector3(45.0, 0.0, 0.0), &"weapon_l": Vector3(-15.0, 0.0, 0.0),
			&"heavy_weapon": Vector3(12.0, 0.0, 16.0),
			&"leg_l": Vector3(55.0, 0.0, -8.0), &"knee_l": Vector3(-105.0, 0.0, 0.0),
			&"leg_r": Vector3(30.0, 0.0, 8.0), &"knee_r": Vector3(-75.0, 0.0, 0.0),
		}),
		_mp(&"jump_fall", {
			&"chest": Vector3(-4.0, 0.0, 0.0), &"head": Vector3(4.0, 0.0, 0.0),
			&"arm_r": Vector3(55.0, 0.0, 25.0), &"elbow_r": Vector3(20.0, 0.0, 0.0), &"weapon": Vector3(35.0, 0.0, 0.0),
			&"arm_l": Vector3(40.0, 0.0, -28.0), &"elbow_l": Vector3(20.0, 0.0, 0.0), &"weapon_l": Vector3(35.0, 0.0, 0.0),
			&"heavy_weapon": Vector3(20.0, 0.0, 14.0),
			&"leg_l": Vector3(16.0, 0.0, -5.0), &"knee_l": Vector3(-28.0, 0.0, 0.0),
			&"leg_r": Vector3(-10.0, 0.0, 5.0), &"knee_r": Vector3(-18.0, 0.0, 0.0),
		}),
		_mp(&"roll", {
			&"hips_pos": Vector3(0.0, -0.18, 0.0),
			&"chest": Vector3(-54.0, 0.0, 0.0), &"head": Vector3(-32.0, 0.0, 0.0),
			&"arm_r": Vector3(48.0, 0.0, 24.0), &"elbow_r": Vector3(112.0, 0.0, 0.0), &"weapon": Vector3(72.0, 0.0, 0.0),
			&"arm_l": Vector3(48.0, 0.0, -24.0), &"elbow_l": Vector3(112.0, 0.0, 0.0), &"weapon_l": Vector3(72.0, 0.0, 0.0),
			&"heavy_weapon": Vector3(-30.0, 0.0, 30.0),
			&"leg_l": Vector3(98.0, 0.0, -6.0), &"knee_l": Vector3(-118.0, 0.0, 0.0),
			&"leg_r": Vector3(88.0, 0.0, 6.0), &"knee_r": Vector3(-118.0, 0.0, 0.0),
		}),
		_mp(&"light_slash_a", {
			&"hips_pos": Vector3(0.0, -0.11, -0.04),
			&"chest": Vector3(-10.0, 28.0, 0.0), &"head": Vector3(4.0, -12.0, 0.0),
			&"arm_r": Vector3(82.0, 0.0, 4.0), &"elbow_r": Vector3(10.0, 0.0, 0.0), &"weapon": Vector3(-30.0, 0.0, 0.0),
			&"arm_l": Vector3(-30.0, 0.0, -36.0), &"elbow_l": Vector3(65.0, 0.0, 0.0), &"weapon_l": Vector3(-55.0, 0.0, 0.0),
			&"leg_l": Vector3(28.0, 0.0, -6.0), &"knee_l": Vector3(-28.0, 0.0, 0.0),
			&"leg_r": Vector3(-22.0, 0.0, 6.0), &"knee_r": Vector3(-14.0, 0.0, 0.0),
		}),
		_mp(&"light_slash_b", {
			&"hips_pos": Vector3(0.0, -0.11, -0.04),
			&"chest": Vector3(-10.0, -28.0, 0.0), &"head": Vector3(4.0, 12.0, 0.0),
			&"arm_l": Vector3(82.0, 0.0, -4.0), &"elbow_l": Vector3(10.0, 0.0, 0.0), &"weapon_l": Vector3(-30.0, 0.0, 0.0),
			&"arm_r": Vector3(-30.0, 0.0, 36.0), &"elbow_r": Vector3(65.0, 0.0, 0.0), &"weapon": Vector3(-55.0, 0.0, 0.0),
			&"leg_l": Vector3(24.0, 0.0, -6.0), &"knee_l": Vector3(-24.0, 0.0, 0.0),
			&"leg_r": Vector3(-20.0, 0.0, 6.0), &"knee_r": Vector3(-14.0, 0.0, 0.0),
		}),
		_mp(&"light_slash_c", {
			&"hips_pos": Vector3(0.0, -0.14, -0.05),
			&"chest": Vector3(-15.0, 0.0, 0.0), &"head": Vector3(8.0, 0.0, 0.0),
			&"arm_r": Vector3(78.0, 0.0, 20.0), &"elbow_r": Vector3(14.0, 0.0, 0.0), &"weapon": Vector3(-18.0, 0.0, 0.0),
			&"arm_l": Vector3(78.0, 0.0, -20.0), &"elbow_l": Vector3(14.0, 0.0, 0.0), &"weapon_l": Vector3(-18.0, 0.0, 0.0),
			&"leg_l": Vector3(32.0, 0.0, -6.0), &"knee_l": Vector3(-30.0, 0.0, 0.0),
			&"leg_r": Vector3(-24.0, 0.0, 6.0), &"knee_r": Vector3(-16.0, 0.0, 0.0),
		}),
		_mp(&"light_spin", {
			&"hips_pos": Vector3(0.0, -0.13, -0.04),
			&"chest": Vector3(-8.0, 22.0, 0.0), &"head": Vector3(4.0, -10.0, 0.0),
			&"arm_r": Vector3(86.0, 0.0, 46.0), &"elbow_r": Vector3(8.0, 0.0, 0.0), &"weapon": Vector3(-28.0, 0.0, 0.0),
			&"arm_l": Vector3(86.0, 0.0, -46.0), &"elbow_l": Vector3(8.0, 0.0, 0.0), &"weapon_l": Vector3(-28.0, 0.0, 0.0),
			&"leg_l": Vector3(30.0, 0.0, -8.0), &"knee_l": Vector3(-26.0, 0.0, 0.0),
			&"leg_r": Vector3(-26.0, 0.0, 8.0), &"knee_r": Vector3(-16.0, 0.0, 0.0),
		}),
		_mp(&"light_counter", {
			&"hips_pos": Vector3(0.0, -0.12, -0.05),
			&"chest": Vector3(-12.0, 12.0, 0.0), &"head": Vector3(6.0, -6.0, 0.0),
			&"arm_r": Vector3(90.0, 0.0, 28.0), &"elbow_r": Vector3(8.0, 0.0, 0.0), &"weapon": Vector3(-22.0, 0.0, 0.0),
			&"arm_l": Vector3(90.0, 0.0, -28.0), &"elbow_l": Vector3(8.0, 0.0, 0.0), &"weapon_l": Vector3(-22.0, 0.0, 0.0),
			&"leg_l": Vector3(34.0, 0.0, -6.0), &"knee_l": Vector3(-32.0, 0.0, 0.0),
			&"leg_r": Vector3(-26.0, 0.0, 6.0), &"knee_r": Vector3(-16.0, 0.0, 0.0),
		}),
		_mp(&"light_q_dash", {
			&"hips_pos": Vector3(0.0, -0.16, -0.06),
			&"chest": Vector3(-26.0, 24.0, 0.0), &"head": Vector3(12.0, -12.0, 0.0),
			&"arm_r": Vector3(58.0, 0.0, 62.0), &"elbow_r": Vector3(18.0, 0.0, 0.0), &"weapon": Vector3(-45.0, 0.0, 0.0),
			&"arm_l": Vector3(70.0, 0.0, -52.0), &"elbow_l": Vector3(14.0, 0.0, 0.0), &"weapon_l": Vector3(-45.0, 0.0, 0.0),
			&"leg_l": Vector3(42.0, 0.0, -7.0), &"knee_l": Vector3(-40.0, 0.0, 0.0),
			&"leg_r": Vector3(-34.0, 0.0, 7.0), &"knee_r": Vector3(-16.0, 0.0, 0.0),
		}),
		_mp(&"light_q_windmill", {
			&"hips_pos": Vector3.ZERO,
			&"arm_r": Vector3(0.0, 0.0, 90.0), &"elbow_r": Vector3.ZERO,
			&"arm_l": Vector3(0.0, 0.0, -90.0), &"elbow_l": Vector3.ZERO,
		}),
		_mp(&"light_throw", {
			&"hips_pos": Vector3(0.0, -0.08, -0.03),
			&"chest": Vector3(-12.0, 20.0, 0.0), &"head": Vector3(6.0, -10.0, 0.0),
			&"arm_r": Vector3(88.0, 0.0, 10.0), &"elbow_r": Vector3(6.0, 0.0, 0.0), &"weapon": Vector3(30.0, 0.0, 0.0),
			&"arm_l": Vector3(28.0, 0.0, -38.0), &"elbow_l": Vector3(50.0, 0.0, 0.0), &"weapon_l": Vector3(-30.0, 0.0, 0.0),
			&"leg_l": Vector3(28.0, 0.0, -6.0), &"knee_l": Vector3(-26.0, 0.0, 0.0),
			&"leg_r": Vector3(-22.0, 0.0, 6.0), &"knee_r": Vector3(-14.0, 0.0, 0.0),
		}),
		_mp(&"light_recast", {
			&"hips_pos": Vector3(0.0, -0.14, -0.05),
			&"chest": Vector3(-18.0, 0.0, 0.0), &"head": Vector3(8.0, 0.0, 0.0),
			&"arm_r": Vector3(86.0, 0.0, 24.0), &"elbow_r": Vector3(8.0, 0.0, 0.0), &"weapon": Vector3(-26.0, 0.0, 0.0),
			&"arm_l": Vector3(78.0, 0.0, -34.0), &"elbow_l": Vector3(10.0, 0.0, 0.0), &"weapon_l": Vector3(-40.0, 0.0, 0.0),
			&"leg_l": Vector3(36.0, 0.0, -7.0), &"knee_l": Vector3(-34.0, 0.0, 0.0),
			&"leg_r": Vector3(-26.0, 0.0, 7.0), &"knee_r": Vector3(-16.0, 0.0, 0.0),
		}),
		_mp(&"light_switch", {
			&"hips_pos": Vector3(0.0, -0.14, -0.05),
			&"chest": Vector3(-20.0, 24.0, 0.0), &"head": Vector3(10.0, -10.0, 0.0),
			&"arm_r": Vector3(74.0, 0.0, 18.0), &"elbow_r": Vector3(14.0, 0.0, 0.0),
			&"arm_l": Vector3(58.0, 0.0, -18.0), &"elbow_l": Vector3(26.0, 0.0, 0.0),
			&"heavy_weapon": Vector3(92.0, 22.0, 0.0),
			&"leg_l": Vector3(36.0, 0.0, -7.0), &"knee_l": Vector3(-34.0, 0.0, 0.0),
			&"leg_r": Vector3(-26.0, 0.0, 7.0), &"knee_r": Vector3(-16.0, 0.0, 0.0),
		}),
		_mp(&"heavy_slash_a", {
			&"hips_pos": Vector3(0.0, -0.15, -0.05),
			&"chest": Vector3(-18.0, 20.0, 0.0), &"head": Vector3(8.0, -8.0, 0.0),
			&"arm_r": Vector3(72.0, 0.0, 18.0), &"elbow_r": Vector3(14.0, 0.0, 0.0),
			&"arm_l": Vector3(60.0, 0.0, -18.0), &"elbow_l": Vector3(24.0, 0.0, 0.0),
			&"heavy_weapon": Vector3(84.0, 18.0, 0.0),
			&"leg_l": Vector3(34.0, 0.0, -7.0), &"knee_l": Vector3(-32.0, 0.0, 0.0),
			&"leg_r": Vector3(-26.0, 0.0, 7.0), &"knee_r": Vector3(-16.0, 0.0, 0.0),
		}),
		_mp(&"heavy_slash_b", {
			&"hips_pos": Vector3(0.0, -0.16, -0.05),
			&"chest": Vector3(-22.0, -22.0, 0.0), &"head": Vector3(10.0, 10.0, 0.0),
			&"arm_r": Vector3(78.0, 0.0, 14.0), &"elbow_r": Vector3(12.0, 0.0, 0.0),
			&"arm_l": Vector3(64.0, 0.0, -18.0), &"elbow_l": Vector3(22.0, 0.0, 0.0),
			&"heavy_weapon": Vector3(98.0, -24.0, 0.0),
			&"leg_l": Vector3(36.0, 0.0, -7.0), &"knee_l": Vector3(-34.0, 0.0, 0.0),
			&"leg_r": Vector3(-28.0, 0.0, 7.0), &"knee_r": Vector3(-16.0, 0.0, 0.0),
		}),
		_mp(&"heavy_spin", {
			&"hips_pos": Vector3(0.0, -0.13, -0.04),
			&"chest": Vector3(-10.0, 35.0, 0.0), &"head": Vector3(5.0, -16.0, 0.0),
			&"arm_r": Vector3(82.0, 0.0, 32.0), &"elbow_r": Vector3(12.0, 0.0, 0.0),
			&"arm_l": Vector3(80.0, 0.0, -32.0), &"elbow_l": Vector3(14.0, 0.0, 0.0),
			&"heavy_weapon": Vector3(82.0, 84.0, 0.0),
			&"leg_l": Vector3(30.0, 0.0, -8.0), &"knee_l": Vector3(-26.0, 0.0, 0.0),
			&"leg_r": Vector3(-26.0, 0.0, 8.0), &"knee_r": Vector3(-16.0, 0.0, 0.0),
		}),
		_mp(&"heavy_charge", {
			&"hips_pos": Vector3(0.0, -0.20, -0.07),
			&"chest": Vector3(-32.0, 10.0, 0.0), &"head": Vector3(16.0, -5.0, 0.0),
			&"arm_r": Vector3(48.0, 0.0, 22.0), &"elbow_r": Vector3(60.0, 0.0, 0.0),
			&"arm_l": Vector3(48.0, 0.0, -22.0), &"elbow_l": Vector3(60.0, 0.0, 0.0),
			&"heavy_weapon": Vector3(-38.0, 0.0, 18.0),
			&"leg_l": Vector3(44.0, 0.0, -7.0), &"knee_l": Vector3(-40.0, 0.0, 0.0),
			&"leg_r": Vector3(-36.0, 0.0, 7.0), &"knee_r": Vector3(-16.0, 0.0, 0.0),
		}),
		_mp(&"heavy_leap", {
			&"hips_pos": Vector3(0.0, 0.06, 0.0),
			&"chest": Vector3(-14.0, 0.0, 0.0), &"head": Vector3(6.0, 0.0, 0.0),
			&"arm_r": Vector3(150.0, 0.0, 22.0), &"elbow_r": Vector3(30.0, 0.0, 0.0),
			&"arm_l": Vector3(150.0, 0.0, -22.0), &"elbow_l": Vector3(30.0, 0.0, 0.0),
			&"heavy_weapon": Vector3(152.0, 0.0, 0.0),
			&"leg_l": Vector3(60.0, 0.0, -9.0), &"knee_l": Vector3(-98.0, 0.0, 0.0),
			&"leg_r": Vector3(46.0, 0.0, 9.0), &"knee_r": Vector3(-88.0, 0.0, 0.0),
		}),
		_mp(&"heavy_q_rush", {
			&"hips_pos": Vector3(0.0, -0.17, -0.06),
			&"chest": Vector3(-28.0, 0.0, 0.0), &"head": Vector3(14.0, 0.0, 0.0),
			&"arm_r": Vector3(-26.0, 0.0, 26.0), &"elbow_r": Vector3(52.0, 0.0, 0.0),
			&"arm_l": Vector3(46.0, 0.0, -14.0), &"elbow_l": Vector3(58.0, 0.0, 0.0),
			&"heavy_weapon": Vector3(-46.0, 0.0, 24.0),
			&"leg_l": Vector3(46.0, 0.0, -7.0), &"knee_l": Vector3(-42.0, 0.0, 0.0),
			&"leg_r": Vector3(-40.0, 0.0, 7.0), &"knee_r": Vector3(-14.0, 0.0, 0.0),
		}),
		_mp(&"heavy_q_slash", {
			&"hips_pos": Vector3(0.0, -0.20, -0.07),
			&"chest": Vector3(-25.0, 25.0, 0.0), &"head": Vector3(12.0, -10.0, 0.0),
			&"arm_r": Vector3(74.0, 0.0, 20.0), &"elbow_r": Vector3(12.0, 0.0, 0.0),
			&"arm_l": Vector3(62.0, 0.0, -20.0), &"elbow_l": Vector3(22.0, 0.0, 0.0),
			&"heavy_weapon": Vector3(108.0, 20.0, 0.0),
			&"leg_l": Vector3(40.0, 0.0, -8.0), &"knee_l": Vector3(-38.0, 0.0, 0.0),
			&"leg_r": Vector3(-32.0, 0.0, 8.0), &"knee_r": Vector3(-16.0, 0.0, 0.0),
		}),
		_mp(&"heavy_pursuit", {
			&"hips_pos": Vector3(0.0, -0.12, 0.0),
			&"chest": Vector3(-10.0, -8.0, 0.0), &"head": Vector3(4.0, 4.0, 0.0),
			&"arm_r": Vector3(52.0, 0.0, 30.0), &"elbow_r": Vector3(12.0, 0.0, 0.0),
			&"arm_l": Vector3(44.0, 0.0, -30.0), &"elbow_l": Vector3(16.0, 0.0, 0.0),
			&"heavy_weapon": Vector3(64.0, 0.0, 0.0),
			&"leg_l": Vector3(24.0, 0.0, -6.0), &"knee_l": Vector3(-22.0, 0.0, 0.0),
			&"leg_r": Vector3(-20.0, 0.0, 6.0), &"knee_r": Vector3(-14.0, 0.0, 0.0),
		}),
		_mp(&"heavy_rapid", {
			&"hips_pos": Vector3(0.0, -0.16, -0.05),
			&"chest": Vector3(-8.0, -32.0, 0.0), &"head": Vector3(4.0, 14.0, 0.0),
			&"arm_r": Vector3(80.0, 0.0, 34.0), &"elbow_r": Vector3(12.0, 0.0, 0.0),
			&"arm_l": Vector3(82.0, 0.0, -34.0), &"elbow_l": Vector3(12.0, 0.0, 0.0),
			&"heavy_weapon": Vector3(88.0, 42.0, 0.0),
			&"leg_l": Vector3(34.0, 0.0, -8.0), &"knee_l": Vector3(-30.0, 0.0, 0.0),
			&"leg_r": Vector3(-28.0, 0.0, 8.0), &"knee_r": Vector3(-16.0, 0.0, 0.0),
		}),
		_mp(&"heavy_rapid_b", {
			&"hips_pos": Vector3(0.0, -0.16, -0.05),
			&"chest": Vector3(-8.0, 32.0, 0.0), &"head": Vector3(4.0, -14.0, 0.0),
			&"arm_r": Vector3(82.0, 0.0, 34.0), &"elbow_r": Vector3(12.0, 0.0, 0.0),
			&"arm_l": Vector3(80.0, 0.0, -34.0), &"elbow_l": Vector3(12.0, 0.0, 0.0),
			&"heavy_weapon": Vector3(88.0, -42.0, 0.0),
			&"leg_l": Vector3(34.0, 0.0, -8.0), &"knee_l": Vector3(-30.0, 0.0, 0.0),
			&"leg_r": Vector3(-28.0, 0.0, 8.0), &"knee_r": Vector3(-16.0, 0.0, 0.0),
		}),
		_mp(&"heavy_switch", {
			&"hips_pos": Vector3(0.0, -0.12, -0.04),
			&"chest": Vector3(-8.0, -40.0, 0.0), &"head": Vector3(4.0, 18.0, 0.0),
			&"arm_r": Vector3(86.0, 0.0, 42.0), &"elbow_r": Vector3(10.0, 0.0, 0.0), &"weapon": Vector3(-30.0, 0.0, 0.0),
			&"arm_l": Vector3(86.0, 0.0, -42.0), &"elbow_l": Vector3(10.0, 0.0, 0.0), &"weapon_l": Vector3(-30.0, 0.0, 0.0),
			&"leg_l": Vector3(30.0, 0.0, -8.0), &"knee_l": Vector3(-26.0, 0.0, 0.0),
			&"leg_r": Vector3(-26.0, 0.0, 6.0), &"knee_r": Vector3(-16.0, 0.0, 0.0),
		}),
		_mp(&"airborne_r", {
			&"hips_pos": Vector3(0.0, 0.04, 0.0),
			&"chest": Vector3(-10.0, 20.0, 8.0), &"head": Vector3(6.0, -10.0, -4.0),
			&"arm_r": Vector3(62.0, 0.0, 34.0), &"elbow_r": Vector3(22.0, 0.0, 0.0), &"weapon": Vector3(-34.0, 0.0, 0.0),
			&"arm_l": Vector3(62.0, 0.0, -34.0), &"elbow_l": Vector3(22.0, 0.0, 0.0), &"weapon_l": Vector3(-34.0, 0.0, 0.0),
			&"heavy_weapon": Vector3(82.0, 28.0, 0.0),
			&"leg_l": Vector3(52.0, 0.0, -8.0), &"knee_l": Vector3(-98.0, 0.0, 0.0),
			&"leg_r": Vector3(28.0, 0.0, 8.0), &"knee_r": Vector3(-76.0, 0.0, 0.0),
		}),
		_mp(&"leap_slash_raise", {
			&"hips_pos": Vector3(0.0, -0.08, 0.02),
			&"chest": Vector3(-6.0, 18.0, 0.0), &"head": Vector3(2.0, -8.0, 0.0),
			&"arm_r": Vector3(150.0, 0.0, 20.0), &"elbow_r": Vector3(24.0, 0.0, 0.0),
			&"arm_l": Vector3(140.0, 0.0, -20.0), &"elbow_l": Vector3(30.0, 0.0, 0.0),
			&"heavy_weapon": Vector3(-145.0, 0.0, 0.0),
			&"leg_l": Vector3(18.0, 0.0, -5.0), &"knee_l": Vector3(-24.0, 0.0, 0.0),
			&"leg_r": Vector3(-12.0, 0.0, 5.0), &"knee_r": Vector3(-18.0, 0.0, 0.0),
		}),
		_mp(&"leap_slash_smash", {
			&"hips_pos": Vector3(0.0, -0.34, -0.10),
			&"chest": Vector3(-32.0, 10.0, 0.0), &"head": Vector3(12.0, -4.0, 0.0),
			&"arm_r": Vector3(64.0, 0.0, 18.0), &"elbow_r": Vector3(10.0, 0.0, 0.0),
			&"arm_l": Vector3(58.0, 0.0, -18.0), &"elbow_l": Vector3(18.0, 0.0, 0.0),
			&"heavy_weapon": Vector3(30.0, 8.0, 0.0),
			&"leg_l": Vector3(-28.0, 0.0, -6.0), &"knee_l": Vector3(-68.0, 0.0, 0.0),
			&"leg_r": Vector3(80.0, 0.0, 6.0), &"knee_r": Vector3(-100.0, 0.0, 0.0),
		}),
		_mp(&"leap_slash_kneel", {
			&"hips_pos": Vector3(0.0, -0.48, -0.12),
			&"chest": Vector3(-38.0, 8.0, 0.0), &"head": Vector3(16.0, -4.0, 0.0),
			&"arm_r": Vector3(56.0, 0.0, 16.0), &"elbow_r": Vector3(8.0, 0.0, 0.0),
			&"arm_l": Vector3(52.0, 0.0, -16.0), &"elbow_l": Vector3(16.0, 0.0, 0.0),
			&"heavy_weapon": Vector3(26.0, 6.0, 0.0),
			&"leg_l": Vector3(-30.0, 0.0, -6.0), &"knee_l": Vector3(-70.0, 0.0, 0.0),
			&"leg_r": Vector3(82.0, 0.0, 6.0), &"knee_r": Vector3(-105.0, 0.0, 0.0),
		}),
		_mp(&"leap_slash_rise", {
			&"hips_pos": Vector3(0.0, -0.18, -0.05),
			&"chest": Vector3(-16.0, -18.0, 0.0), &"head": Vector3(8.0, 8.0, 0.0),
			&"arm_r": Vector3(70.0, 0.0, 26.0), &"elbow_r": Vector3(18.0, 0.0, 0.0),
			&"arm_l": Vector3(66.0, 0.0, -26.0), &"elbow_l": Vector3(20.0, 0.0, 0.0),
			&"heavy_weapon": Vector3(70.0, 55.0, 0.0),
			&"leg_l": Vector3(-12.0, 0.0, -6.0), &"knee_l": Vector3(-70.0, 0.0, 0.0),
			&"leg_r": Vector3(46.0, 0.0, 6.0), &"knee_r": Vector3(-74.0, 0.0, 0.0),
		}),
		_mp(&"heavy_q_charge", {
			&"hips_pos": Vector3(0.0, -0.48, -0.10),
			&"chest": Vector3(-20.0, 10.0, 0.0), &"head": Vector3(-18.0, -5.0, 0.0),
			&"arm_r": Vector3(40.0, 0.0, 20.0), &"elbow_r": Vector3(20.0, 0.0, 0.0),
			&"arm_l": Vector3(30.0, 0.0, -15.0), &"elbow_l": Vector3(30.0, 0.0, 0.0),
			&"heavy_weapon": Vector3(-130.0, 40.0, 0.0),
			&"leg_l": Vector3(-30.0, 0.0, -6.0), &"knee_l": Vector3(-70.0, 0.0, 0.0),
			&"leg_r": Vector3(82.0, 0.0, 6.0), &"knee_r": Vector3(-105.0, 0.0, 0.0),
		}),
		_mp(&"leap_slash_back", {
			&"hips_pos": Vector3(0.0, -0.08, 0.0),
			&"chest": Vector3(-10.0, -23.0, 0.0), &"head": Vector3(5.0, 10.0, 0.0),
			&"arm_r": Vector3(-10.0, 0.0, 20.0), &"elbow_r": Vector3(40.0, 0.0, 0.0),
			&"arm_l": Vector3(20.0, 0.0, -20.0), &"elbow_l": Vector3(40.0, 0.0, 0.0),
			&"heavy_weapon": Vector3(-55.0, 25.0, 6.0),
			&"leg_l": Vector3(12.0, 0.0, -6.0), &"knee_l": Vector3(-16.0, 0.0, 0.0),
			&"leg_r": Vector3(-10.0, 0.0, 6.0), &"knee_r": Vector3(-12.0, 0.0, 0.0),
		}),
		_mp(&"guardian_leap", {
			&"hips_pos": Vector3(0.0, 0.08, 0.0),
			&"chest": Vector3(-14.0, 0.0, 0.0), &"head": Vector3(6.0, 0.0, 0.0),
			&"arm_r": Vector3(158.0, 0.0, 24.0), &"elbow_r": Vector3(26.0, 0.0, 0.0),
			&"arm_l": Vector3(158.0, 0.0, -24.0), &"elbow_l": Vector3(26.0, 0.0, 0.0),
			&"heavy_weapon": Vector3(162.0, 0.0, 0.0),
			&"leg_l": Vector3(64.0, 0.0, -9.0), &"knee_l": Vector3(-102.0, 0.0, 0.0),
			&"leg_r": Vector3(50.0, 0.0, 9.0), &"knee_r": Vector3(-92.0, 0.0, 0.0),
		}),
	]
	var poses: Dictionary = {}
	for entry in entries:
		poses[entry[0]] = entry[1]
	return poses

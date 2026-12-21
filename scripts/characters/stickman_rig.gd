@tool
class_name StickmanRig
extends Node3D
## Procedural ink stickman rig.
##
## Builds the whole swordsman from primitives, blends between key poses and
## renders skill feedback (charge ring, blade glow, roll spin). Poses use local
## Euler degrees; limb rest direction is -Y, character forward is -Z.

const INK := Color(0.095, 0.085, 0.075)
const RED := Color(0.78, 0.14, 0.10)
const STEEL := Color(0.82, 0.84, 0.86)
const DARK := Color(0.045, 0.04, 0.035)

const HIP_HEIGHT := 0.93
const THIGH_LEN := 0.43
const SHIN_LEN := 0.44
const UPPER_ARM := 0.31
const FOREARM := 0.30

const JOINTS: Array[StringName] = [
	&"hips", &"chest", &"head",
	&"arm_l", &"elbow_l", &"arm_r", &"elbow_r",
	&"leg_l", &"knee_l", &"leg_r", &"knee_r", &"weapon",
]

static var POSES: Dictionary = _build_poses()

var _joints: Dictionary = {}
var _spin: Node3D
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _blade_mat: StandardMaterial3D

var _current: Dictionary = {}
var _target: Dictionary = {}
var _current_pos := Vector3.ZERO
var _target_pos := Vector3.ZERO
var _active_pose: StringName = &""
var _built := false
var _anim_driven := false
var _time := 0.0
var _run_phase := 0.0
var _roll_angle := 0.0
var _charge_level := -1
var _charge_progress := 0.0


func _ready() -> void:
	if _built:
		return
	_built = true
	_build()
	set_pose(&"idle")
	_current = _target.duplicate()
	_current_pos = _target_pos
	_apply()


func _process(delta: float) -> void:
	if _anim_driven:
		return
	_time += delta
	if _active_pose == &"run":
		_run_phase += delta * 13.0
	elif _active_pose == &"crouch_run":
		_run_phase += delta * 9.0
	var k := 1.0 - exp(-16.0 * delta)
	for joint in JOINTS:
		_current[joint] = (_current[joint] as Vector3).lerp(_target[joint], k)
	_current_pos = _current_pos.lerp(_target_pos, k)
	_apply()
	_update_feedback()


## Smoothly move to a named stance ("idle", "run", "<skill>_windup", ...).
func set_pose(pose_name: StringName) -> void:
	assert(POSES.has(pose_name), "Unknown rig pose: %s" % pose_name)
	if pose_name == _active_pose:
		return
	_active_pose = pose_name
	var pose: Dictionary = POSES[pose_name]
	for joint in JOINTS:
		_target[joint] = _deg_vec(pose[joint] as Vector3)
	_target_pos = pose[&"hips_pos"] as Vector3
	if pose_name == &"run" or pose_name == &"crouch_run":
		_run_phase = 0.0


## level < 0 hides charge feedback. level is the effective charge level.
func set_charge(level: int, progress: float) -> void:
	_charge_level = level
	_charge_progress = progress


## Sets the forward-roll spin; 0 resets the upright stance.
func set_roll_angle(angle: float) -> void:
	_roll_angle = angle


func _build() -> void:
	var ink := _material(INK)
	var red := _material(RED)
	var dark := _material(DARK)
	_blade_mat = _material(STEEL)

	_spin = _node(self, &"Spin", Vector3(0.0, HIP_HEIGHT, 0.0))
	_joints[&"hips"] = _node(_spin, &"hips", Vector3.ZERO)

	for side in [&"l", &"r"]:
		var sx := -1.0 if side == &"l" else 1.0
		var leg := _joint(&"leg_" + side, Vector3(0.13 * sx, -0.03, 0.0))
		_limb(leg, 0.055, THIGH_LEN, ink)
		var knee := _joint(&"knee_" + side, Vector3(0.0, -THIGH_LEN, 0.0), leg)
		_limb(knee, 0.048, SHIN_LEN, ink)
		_mesh(knee, _box_mesh(Vector3(0.13, 0.07, 0.27)), ink, Vector3(0.0, -SHIN_LEN, -0.06))

	var chest := _joint(&"chest", Vector3(0.0, 0.02, 0.0))
	_mesh(chest, _capsule_mesh(0.085, 0.62), ink, Vector3(0.0, 0.30, 0.0))

	var head := _joint(&"head", Vector3(0.0, 0.68, 0.0), chest)
	_mesh(head, _sphere_mesh(0.15), ink, Vector3(0.0, 0.12, 0.0))

	var band := _mesh(head, _torus_mesh(0.132, 0.172), red, Vector3(0.0, 0.185, 0.0))
	band.rotation_degrees = Vector3(6.0, 0.0, -4.0)
	var ribbon_a := _mesh(head, _box_mesh(Vector3(0.045, 0.27, 0.018)), red, Vector3(5.0, 8.0, 17.0))
	ribbon_a.name = "RibbonA"
	ribbon_a.rotation_degrees = Vector3(32.0, 0.0, -14.0)
	var ribbon_b := _mesh(head, _box_mesh(Vector3(0.035, 0.21, 0.018)), red, Vector3(-3.0, 3.0, 19.0))
	ribbon_b.name = "RibbonB"
	ribbon_b.rotation_degrees = Vector3(46.0, 0.0, 18.0)

	for side in [&"l", &"r"]:
		var sx := -1.0 if side == &"l" else 1.0
		var arm := _joint(&"arm_" + side, Vector3(0.22 * sx, 0.53, 0.0), chest)
		_limb(arm, 0.052, UPPER_ARM, ink)
		var elbow := _joint(&"elbow_" + side, Vector3(0.0, -UPPER_ARM, 0.0), arm)
		_limb(elbow, 0.046, FOREARM, ink)
		_mesh(elbow, _sphere_mesh(0.062), ink, Vector3(0.0, -FOREARM, 0.0))

	_build_sword(_joint(&"weapon", Vector3(0.0, -FOREARM, 0.0), _joints[&"elbow_r"]), red, dark, ink)
	_build_charge_ring()


func _build_sword(weapon: Node3D, red: Material, dark: Material, ink: Material) -> void:
	var model := _sword_model(weapon)
	_mesh(model, _capsule_mesh(0.036, 0.38, 6), dark, Vector3(0.0, 0.02, 0.0))
	_mesh(model, _sphere_mesh(0.058), red, Vector3(0.0, 0.23, 0.0))
	var tassel := _mesh(model, _box_mesh(Vector3(0.035, 0.24, 0.02)), red, Vector3(0.0, 0.36, 0.07))
	tassel.rotation_degrees = Vector3(-28.0, 0.0, 8.0)
	_mesh(model, _box_mesh(Vector3(0.39, 0.075, 0.125)), red, Vector3(0.0, -0.17, 0.0))
	_mesh(model, _box_mesh(Vector3(0.24, 1.28, 0.06)), _blade_mat, Vector3(0.0, -0.85, 0.0))
	_mesh(model, _box_mesh(Vector3(0.05, 1.16, 0.068)), ink, Vector3(0.0, -0.86, 0.0))

	var tip_mesh := CylinderMesh.new()
	tip_mesh.top_radius = 0.0
	tip_mesh.bottom_radius = 0.17
	tip_mesh.height = 0.30
	tip_mesh.radial_segments = 4
	tip_mesh.rings = 1
	var tip := _mesh(model, tip_mesh, _blade_mat, Vector3(0.0, -1.64, 0.0))
	tip.rotation_degrees = Vector3(180.0, 0.0, 0.0)
	tip.scale = Vector3(0.24 / 0.17, 1.0, 0.06 / 0.17)


func _sword_model(weapon: Node3D) -> Node3D:
	var model := Node3D.new()
	model.name = "SwordModel"
	model.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	weapon.add_child(model)
	return model

func _build_charge_ring() -> void:
	_ring_mat = _material(Color(INK, 0.8))
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring = _mesh(self, _torus_mesh(0.90, 0.945), _ring_mat, Vector3(0.0, 0.035, 0.0))
	_ring.name = "ChargeRing"
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.visible = false


func _apply() -> void:
	_spin.rotation.x = _roll_angle
	var extra := _procedural_offsets()
	for joint in JOINTS:
		var rot: Vector3 = _current[joint] + extra.get(joint, Vector3.ZERO)
		_joints[joint].rotation = rot
	_joints[&"hips"].position = _current_pos + extra.get(&"hips_pos", Vector3.ZERO)


func _procedural_offsets() -> Dictionary:
	match _active_pose:
		&"idle":
			var breath := sin(_time * 1.9)
			return {
				&"chest": Vector3(breath * 0.022, 0.0, 0.0),
				&"hips_pos": Vector3(0.0, breath * 0.012, 0.0),
				&"weapon": Vector3(breath * 0.03, 0.0, 0.0),
			}
		&"run":
			var s := sin(_run_phase)
			var c := cos(_run_phase)
			return {
				&"leg_l": Vector3(s * 0.80, 0.0, 0.0),
				&"leg_r": Vector3(-s * 0.80, 0.0, 0.0),
				&"knee_l": Vector3(-0.20 - 0.90 * maxf(0.0, -s), 0.0, 0.0),
				&"knee_r": Vector3(-0.20 - 0.90 * maxf(0.0, s), 0.0, 0.0),
				&"hips_pos": Vector3(0.0, 0.045 * absf(c), 0.0),
				&"chest": Vector3(0.0, c * 0.06, 0.0),
				&"arm_l": Vector3(0.0, 0.0, 0.0) + Vector3(c * 0.14, 0.0, 0.0),
			}
		&"crouch_idle":
			var breath := sin(_time * 2.1)
			return {
				&"chest": Vector3(breath * 0.02, 0.0, 0.0),
				&"hips_pos": Vector3(0.0, breath * 0.008, 0.0),
				&"weapon": Vector3(breath * 0.025, 0.0, 0.0),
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
				&"arm_l": Vector3(c * 0.10, 0.0, 0.0),
			}
	if _charge_level >= 0:
		var amp := 0.004 + 0.005 * float(_charge_level)
		var tremble := sin(_time * 52.0)
		return {
			&"weapon": Vector3(tremble * amp, 0.0, tremble * amp * 0.6),
			&"chest": Vector3(sin(_time * 47.0) * amp * 0.6, 0.0, 0.0),
		}
	return {}


func _update_feedback() -> void:
	_ring.visible = _charge_level >= 0
	if _ring.visible:
		var color := Skills.level_color(_charge_level)
		var pulse := 0.5 + 0.5 * sin(_time * (8.0 + 4.0 * _charge_level))
		var boil := pulse * 0.10 if _charge_level == Skills.MAX_CHARGE_LEVEL else 0.0
		var s := 0.74 + 0.32 * _charge_progress + boil
		_ring.scale = Vector3(s, 1.0, s)
		_ring_mat.albedo_color = Color(color.r, color.g, color.b, 0.55 + 0.12 * _charge_level + 0.15 * pulse)

	var blade_color := STEEL
	if _charge_level >= 0:
		var level_color := Skills.level_color(_charge_level)
		var pulse_boost := 0.12 * sin(_time * 14.0)
		var glow := clampf(0.30 + 0.20 * _charge_level + pulse_boost, 0.0, 1.0)
		blade_color = STEEL.lerp(level_color, glow)
	_blade_mat.albedo_color = blade_color


# --- Primitive helpers -----------------------------------------------------

func _deg_vec(degrees: Vector3) -> Vector3:
	return Vector3(deg_to_rad(degrees.x), deg_to_rad(degrees.y), deg_to_rad(degrees.z))

func _joint(joint_name: StringName, pos: Vector3, parent: Node3D = null) -> Node3D:
	if parent == null:
		parent = _joints[&"hips"]
	var node := _node(parent, joint_name, pos)
	_joints[joint_name] = node
	return node


func _node(parent: Node3D, node_name: StringName, pos: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	node.position = pos
	parent.add_child(node)
	return node


func _limb(parent: Node3D, radius: float, length: float, material: Material) -> MeshInstance3D:
	return _mesh(parent, _capsule_mesh(radius, length), material, Vector3(0.0, -length * 0.5, 0.0))


func _mesh(parent: Node3D, mesh: Mesh, material: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	parent.add_child(instance)
	return instance


func _material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _capsule_mesh(radius: float, height: float, segments := 10) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = height
	m.radial_segments = segments
	m.rings = 2
	return m


func _sphere_mesh(radius: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 16
	m.rings = 8
	return m


func _box_mesh(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


func _torus_mesh(inner: float, outer: float) -> TorusMesh:
	var m := TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = outer
	m.rings = 48
	m.ring_segments = 10
	return m


# --- Pose library ----------------------------------------------------------

static func _pose(key: StringName, overrides: Dictionary) -> Array:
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
	}
	for key_name in overrides:
		pose[key_name] = overrides[key_name]
	return [key, pose]


static func _build_poses() -> Dictionary:
	var entries: Array = [
		_pose(&"idle", {
			&"hips_pos": Vector3(0.0, -0.04, 0.0),
			&"chest": Vector3(-3.0, 0.0, 0.0),
			&"head": Vector3(2.0, 0.0, 0.0),
			&"arm_r": Vector3(35.0, 0.0, 22.0), &"elbow_r": Vector3(125.0, 0.0, 0.0),
			&"weapon": Vector3(60.0, 0.0, 0.0),
			&"arm_l": Vector3(-8.0, 0.0, -12.0), &"elbow_l": Vector3(12.0, 0.0, 0.0),
			&"leg_l": Vector3(10.0, 0.0, -5.0), &"knee_l": Vector3(-14.0, 0.0, 0.0),
			&"leg_r": Vector3(-8.0, 0.0, 6.0), &"knee_r": Vector3(-10.0, 0.0, 0.0),
		}),
		_pose(&"run", {
			&"hips_pos": Vector3(0.0, -0.05, 0.0),
			&"chest": Vector3(-16.0, 0.0, 0.0),
			&"head": Vector3(10.0, 0.0, 0.0),
			&"arm_r": Vector3(-35.0, 0.0, 22.0), &"elbow_r": Vector3(28.0, 0.0, 0.0),
			&"weapon": Vector3(-95.0, 0.0, 0.0),
			&"arm_l": Vector3(38.0, 0.0, -12.0), &"elbow_l": Vector3(70.0, 0.0, 0.0),
			&"leg_l": Vector3(8.0, 0.0, -4.0), &"leg_r": Vector3(-8.0, 0.0, 4.0),
		}),
		_pose(&"charged_windup", {
			&"hips_pos": Vector3(0.0, -0.11, 0.03),
			&"chest": Vector3(6.0, -26.0, 0.0),
			&"head": Vector3(-4.0, 14.0, 0.0),
			&"arm_r": Vector3(198.0, 0.0, 16.0), &"elbow_r": Vector3(32.0, 0.0, 0.0),
			&"weapon": Vector3(-28.0, 0.0, 0.0),
			&"arm_l": Vector3(165.0, 0.0, -20.0), &"elbow_l": Vector3(42.0, 0.0, 0.0),
			&"leg_l": Vector3(22.0, 0.0, -8.0), &"knee_l": Vector3(-26.0, 0.0, 0.0),
			&"leg_r": Vector3(-16.0, 0.0, 8.0), &"knee_r": Vector3(-20.0, 0.0, 0.0),
		}),
		_pose(&"charged_strike", {
			&"hips_pos": Vector3(0.0, -0.15, -0.05),
			&"chest": Vector3(-20.0, 20.0, 0.0),
			&"head": Vector3(12.0, -10.0, 0.0),
			&"arm_r": Vector3(92.0, 0.0, 6.0), &"elbow_r": Vector3(8.0, 0.0, 0.0),
			&"weapon": Vector3(-32.0, 0.0, 0.0),
			&"arm_l": Vector3(-24.0, 0.0, -42.0), &"elbow_l": Vector3(22.0, 0.0, 0.0),
			&"leg_l": Vector3(34.0, 0.0, -7.0), &"knee_l": Vector3(-34.0, 0.0, 0.0),
			&"leg_r": Vector3(-26.0, 0.0, 7.0), &"knee_r": Vector3(-16.0, 0.0, 0.0),
		}),
		_pose(&"overhead_windup", {
			&"hips_pos": Vector3(0.0, -0.08, 0.02),
			&"chest": Vector3(4.0, -18.0, 0.0),
			&"head": Vector3(-2.0, 10.0, 0.0),
			&"arm_r": Vector3(185.0, 0.0, 18.0), &"elbow_r": Vector3(38.0, 0.0, 0.0),
			&"weapon": Vector3(-30.0, 0.0, 0.0),
			&"arm_l": Vector3(120.0, 0.0, -15.0), &"elbow_l": Vector3(55.0, 0.0, 0.0),
			&"leg_l": Vector3(16.0, 0.0, -6.0), &"knee_l": Vector3(-20.0, 0.0, 0.0),
			&"leg_r": Vector3(-12.0, 0.0, 6.0), &"knee_r": Vector3(-16.0, 0.0, 0.0),
		}),
		_pose(&"overhead_strike", {
			&"hips_pos": Vector3(0.0, -0.14, -0.04),
			&"chest": Vector3(-24.0, 14.0, 0.0),
			&"head": Vector3(14.0, -8.0, 0.0),
			&"arm_r": Vector3(84.0, 0.0, 6.0), &"elbow_r": Vector3(6.0, 0.0, 0.0),
			&"weapon": Vector3(-34.0, 0.0, 0.0),
			&"arm_l": Vector3(40.0, 0.0, 20.0), &"elbow_l": Vector3(25.0, 0.0, 0.0),
			&"leg_l": Vector3(28.0, 0.0, -6.0), &"knee_l": Vector3(-30.0, 0.0, 0.0),
			&"leg_r": Vector3(-24.0, 0.0, 6.0), &"knee_r": Vector3(-14.0, 0.0, 0.0),
		}),
		_pose(&"strong_windup", {
			&"hips_pos": Vector3(0.0, -0.15, 0.04),
			&"chest": Vector3(9.0, -38.0, 0.0),
			&"head": Vector3(-5.0, 20.0, 0.0),
			&"arm_r": Vector3(208.0, 0.0, 16.0), &"elbow_r": Vector3(26.0, 0.0, 0.0),
			&"weapon": Vector3(-16.0, 0.0, 0.0),
			&"arm_l": Vector3(175.0, 0.0, -18.0), &"elbow_l": Vector3(34.0, 0.0, 0.0),
			&"leg_l": Vector3(26.0, 0.0, -9.0), &"knee_l": Vector3(-30.0, 0.0, 0.0),
			&"leg_r": Vector3(-18.0, 0.0, 9.0), &"knee_r": Vector3(-22.0, 0.0, 0.0),
		}),
		_pose(&"strong_strike", {
			&"hips_pos": Vector3(0.0, -0.19, -0.07),
			&"chest": Vector3(-28.0, 24.0, 0.0),
			&"head": Vector3(16.0, -12.0, 0.0),
			&"arm_r": Vector3(78.0, 0.0, 5.0), &"elbow_r": Vector3(12.0, 0.0, 0.0),
			&"weapon": Vector3(-26.0, 0.0, 0.0),
			&"arm_l": Vector3(-34.0, 0.0, -38.0), &"elbow_l": Vector3(18.0, 0.0, 0.0),
			&"leg_l": Vector3(34.0, 0.0, -7.0), &"knee_l": Vector3(-36.0, 0.0, 0.0),
			&"leg_r": Vector3(-28.0, 0.0, 7.0), &"knee_r": Vector3(-16.0, 0.0, 0.0),
		}),
		_pose(&"true_windup", {
			&"hips_pos": Vector3(0.0, -0.21, 0.05),
			&"chest": Vector3(12.0, -46.0, 0.0),
			&"head": Vector3(-7.0, 24.0, 0.0),
			&"arm_r": Vector3(214.0, 0.0, 14.0), &"elbow_r": Vector3(18.0, 0.0, 0.0),
			&"weapon": Vector3(-8.0, 0.0, 0.0),
			&"arm_l": Vector3(185.0, 0.0, -16.0), &"elbow_l": Vector3(26.0, 0.0, 0.0),
			&"leg_l": Vector3(30.0, 0.0, -10.0), &"knee_l": Vector3(-34.0, 0.0, 0.0),
			&"leg_r": Vector3(-20.0, 0.0, 10.0), &"knee_r": Vector3(-24.0, 0.0, 0.0),
		}),
		_pose(&"true_strike", {
			&"hips_pos": Vector3(0.0, -0.26, -0.09),
			&"chest": Vector3(-36.0, 22.0, 0.0),
			&"head": Vector3(20.0, -10.0, 0.0),
			&"arm_r": Vector3(76.0, 0.0, 4.0), &"elbow_r": Vector3(6.0, 0.0, 0.0),
			&"weapon": Vector3(-14.0, 0.0, 0.0),
			&"arm_l": Vector3(72.0, 0.0, 26.0), &"elbow_l": Vector3(18.0, 0.0, 0.0),
			&"leg_l": Vector3(40.0, 0.0, -8.0), &"knee_l": Vector3(-42.0, 0.0, 0.0),
			&"leg_r": Vector3(-34.0, 0.0, 8.0), &"knee_r": Vector3(-18.0, 0.0, 0.0),
		}),
		_pose(&"tackle", {
			&"hips_pos": Vector3(0.0, -0.17, -0.07),
			&"chest": Vector3(-34.0, 8.0, 0.0),
			&"head": Vector3(20.0, -6.0, 0.0),
			&"arm_r": Vector3(-42.0, 0.0, 32.0), &"elbow_r": Vector3(95.0, 0.0, 0.0),
			&"weapon": Vector3(-105.0, 0.0, 0.0),
			&"arm_l": Vector3(58.0, 0.0, 38.0), &"elbow_l": Vector3(98.0, 0.0, 0.0),
			&"leg_l": Vector3(42.0, 0.0, -6.0), &"knee_l": Vector3(-38.0, 0.0, 0.0),
			&"leg_r": Vector3(-38.0, 0.0, 6.0), &"knee_r": Vector3(-14.0, 0.0, 0.0),
		}),
		_pose(&"roll", {
			&"hips_pos": Vector3(0.0, -0.18, 0.0),
			&"chest": Vector3(-54.0, 0.0, 0.0),
			&"head": Vector3(-32.0, 0.0, 0.0),
			&"arm_r": Vector3(48.0, 0.0, 24.0), &"elbow_r": Vector3(112.0, 0.0, 0.0),
			&"weapon": Vector3(72.0, 0.0, 0.0),
			&"arm_l": Vector3(48.0, 0.0, -24.0), &"elbow_l": Vector3(112.0, 0.0, 0.0),
			&"leg_l": Vector3(98.0, 0.0, -6.0), &"knee_l": Vector3(-118.0, 0.0, 0.0),
			&"leg_r": Vector3(88.0, 0.0, 6.0), &"knee_r": Vector3(-118.0, 0.0, 0.0),
		}),
		_pose(&"crouch_idle", {
			&"hips_pos": Vector3(0.0, -0.36, 0.0),
			&"chest": Vector3(-24.0, 0.0, 0.0),
			&"head": Vector3(14.0, 0.0, 0.0),
			&"arm_r": Vector3(32.0, 0.0, 20.0), &"elbow_r": Vector3(105.0, 0.0, 0.0),
			&"weapon": Vector3(50.0, 0.0, 0.0),
			&"arm_l": Vector3(-18.0, 0.0, -18.0), &"elbow_l": Vector3(30.0, 0.0, 0.0),
			&"leg_l": Vector3(62.0, 0.0, -8.0), &"knee_l": Vector3(-108.0, 0.0, 0.0),
			&"leg_r": Vector3(50.0, 0.0, 8.0), &"knee_r": Vector3(-98.0, 0.0, 0.0),
		}),
		_pose(&"crouch_run", {
			&"hips_pos": Vector3(0.0, -0.34, 0.0),
			&"chest": Vector3(-30.0, 0.0, 0.0),
			&"head": Vector3(18.0, 0.0, 0.0),
			&"arm_r": Vector3(5.0, 0.0, 26.0), &"elbow_r": Vector3(70.0, 0.0, 0.0),
			&"weapon": Vector3(25.0, 0.0, 0.0),
			&"arm_l": Vector3(35.0, 0.0, -20.0), &"elbow_l": Vector3(70.0, 0.0, 0.0),
			&"leg_l": Vector3(58.0, 0.0, -7.0), &"knee_l": Vector3(-104.0, 0.0, 0.0),
			&"leg_r": Vector3(48.0, 0.0, 7.0), &"knee_r": Vector3(-96.0, 0.0, 0.0),
		}),
		_pose(&"jump_rise", {
			&"hips_pos": Vector3(0.0, -0.02, 0.0),
			&"chest": Vector3(-10.0, 0.0, 0.0),
			&"head": Vector3(6.0, 0.0, 0.0),
			&"arm_r": Vector3(-25.0, 0.0, 30.0), &"elbow_r": Vector3(65.0, 0.0, 0.0),
			&"weapon": Vector3(-15.0, 0.0, 0.0),
			&"arm_l": Vector3(-45.0, 0.0, -25.0), &"elbow_l": Vector3(45.0, 0.0, 0.0),
			&"leg_l": Vector3(55.0, 0.0, -8.0), &"knee_l": Vector3(-105.0, 0.0, 0.0),
			&"leg_r": Vector3(30.0, 0.0, 8.0), &"knee_r": Vector3(-75.0, 0.0, 0.0),
		}),
		_pose(&"jump_fall", {
			&"hips_pos": Vector3(0.0, 0.0, 0.0),
			&"chest": Vector3(-4.0, 0.0, 0.0),
			&"head": Vector3(4.0, 0.0, 0.0),
			&"arm_r": Vector3(55.0, 0.0, 25.0), &"elbow_r": Vector3(20.0, 0.0, 0.0),
			&"weapon": Vector3(35.0, 0.0, 0.0),
			&"arm_l": Vector3(40.0, 0.0, -28.0), &"elbow_l": Vector3(20.0, 0.0, 0.0),
			&"leg_l": Vector3(16.0, 0.0, -5.0), &"knee_l": Vector3(-28.0, 0.0, 0.0),
			&"leg_r": Vector3(-10.0, 0.0, 5.0), &"knee_r": Vector3(-18.0, 0.0, 0.0),
		}),
	]
	var poses: Dictionary = {}
	for entry in entries:
		poses[entry[0]] = entry[1]
	return poses

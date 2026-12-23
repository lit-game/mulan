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

const POSES_DIR := "res://resources/poses/stickman"

static var POSES: Dictionary = _load_poses(POSES_DIR)


static func _pose_anims() -> Dictionary:
	var by_name: Dictionary = {}
	for path in RigAnim.list_tres_paths(POSES_DIR):
		var asset = load(path)
		if asset is Animation and asset.resource_name != "":
			by_name[StringName(asset.resource_name)] = asset
	return by_name


static func _load_poses(dir_path: String) -> Dictionary:
	var poses: Dictionary = {}
	for path in RigAnim.list_tres_paths(dir_path):
		var asset = load(path)
		if asset is PoseDef:
			var pose_name := StringName(asset.resource_name) if asset.resource_name != "" else StringName(path.get_file().get_basename())
			poses[pose_name] = RigAnim.sample_tracks(asset, 0.0)
	return poses


func animation_moves() -> Array:
	var poses := _pose_anims()
	var moves: Array = []
	for id in Skills.MOVE_IDS:
		var move: MoveDef = load("%s/%s.tres" % [Skills.MOVE_DIR, String(id)])
		if move == null:
			continue
		var base := String(move.anim)
		var pose: Animation = poses.get(StringName(base + "_strike"))
		if pose == null:
			pose = poses.get(move.anim)
		if pose == null:
			continue
		moves.append([id, RigAnim.build_move_motion(id, pose, move.duration, move.windup, JOINTS)])
	return moves


## Sorted pose names for the preview widgets.
func pose_names() -> Array[StringName]:
	var names: Array[StringName] = []
	for key in POSES:
		names.append(StringName(key))
	names.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return names


## This rig has no stance forms.
func form_names() -> Array[StringName]:
	return []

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


const STICK_MODEL_SCENE := "res://scenes/characters/stickman_model.tscn"

func _build() -> void:
	var model := load(STICK_MODEL_SCENE).instantiate() as Node3D
	add_child(model)
	_spin = model.get_node(^"Spin")
	_ring = model.get_node(^"ChargeRing")
	model.remove_child(_spin)
	add_child(_spin)
	model.remove_child(_ring)
	add_child(_ring)
	model.free()
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.visible = false
	for joint in JOINTS:
		var node := _spin.find_child(NodePath(String(joint)), true, false)
		if node != null:
			_joints[joint] = node
	_blade_mat = (_spin.get_node(^"hips/chest/arm_r/elbow_r/weapon/SwordModel/Blade").material_override as StandardMaterial3D).duplicate()
	_ring_mat = (_ring.material_override as StandardMaterial3D).duplicate()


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

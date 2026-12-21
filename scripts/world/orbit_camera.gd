class_name OrbitCamera
extends Camera3D
## Third-person orbit camera following a target. Mouse orbits, wheel zooms,
## and a click captures the cursor. Esc is handled by the pause menu.
## add_shake() drives a decaying trauma shake for heavy hits.

@export var target_path: NodePath
@export var distance := 6.0
@export var min_distance := 3.4
@export var max_distance := 8.5
@export var target_height := 1.3
@export var dead_height_offset := 0.75
@export var dead_distance_offset := 0.65
@export var start_yaw_deg := 32.0
@export var elevation_deg := 20.0
@export var min_elevation_deg := -10.0
@export var max_elevation_deg := 62.0
@export var mouse_sensitivity := 0.0026
@export var touch_sensitivity := 0.0042
@export var zoom_step := 0.55
@export var follow_speed := 13.0

const CLOSEUP_DISTANCE := 2.8
const CLOSEUP_SIDE_START := 0.82
const CLOSEUP_SIDE_END := 0.44
const CLOSEUP_FOCUS_HEIGHT := 1.32
const CLOSEUP_RISE := -0.34
const CLOSEUP_FOV := 41.0
const CLOSEUP_BLEND_IN := 0.12
const CLOSEUP_BLEND_OUT := 0.22

var _target: Node3D
var _yaw := 0.0
var _elevation := 0.0
var _distance := 0.0
var _focus := Vector3.ZERO
var _trauma := 0.0
var _time := 0.0
var _alt_uncaptured := false
var _base_fov := 52.0
var _closeup_left := 0.0
var _closeup_duration := 0.0
var _closeup_blend := 0.0


func _ready() -> void:
	_base_fov = fov
	_yaw = deg_to_rad(start_yaw_deg)
	_elevation = deg_to_rad(elevation_deg)
	_distance = distance
	_target = get_node_or_null(target_path) as Node3D
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_snap()


func _input(event: InputEvent) -> void:
	_update_alt_capture()
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_yaw -= event.relative.x * mouse_sensitivity
		_elevation = clampf(
			_elevation + event.relative.y * mouse_sensitivity,
			deg_to_rad(min_elevation_deg), deg_to_rad(max_elevation_deg)
		)
	elif event is InputEventScreenDrag:
		var controls := get_tree().get_first_node_in_group(&"mobile_controls")
		if controls != null and controls.has_method(&"contains_joystick_point") \
				and controls.contains_joystick_point(event.position):
			return
		_yaw -= event.relative.x * touch_sensitivity
		_elevation = clampf(
			_elevation + event.relative.y * touch_sensitivity,
			deg_to_rad(min_elevation_deg), deg_to_rad(max_elevation_deg)
		)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			if not _alt_uncaptured and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not (_target is Player and _target.is_dead()):
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
				get_viewport().set_input_as_handled()
		elif Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and event.pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				_distance = maxf(min_distance, _distance - zoom_step)
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_distance = minf(max_distance, _distance + zoom_step)


func _process(delta: float) -> void:
	_time += delta
	_trauma = maxf(0.0, _trauma - delta * 2.4)
	if _closeup_left > 0.0:
		_closeup_left = maxf(0.0, _closeup_left - delta)
		if _closeup_left <= CLOSEUP_BLEND_OUT:
			_yaw = _behind_target_yaw()
	_update_alt_capture()
	if _target == null or not is_instance_valid(_target):
		return
	var tracking := _target is Player and not (_target as Player).is_dead()
	var desired_focus := Vector3(
		_target.global_position.x,
		_target.global_position.y + (target_height if tracking else dead_height_offset),
		_target.global_position.z
	)
	_focus = _focus.lerp(desired_focus, 1.0 - exp(-follow_speed * delta))
	var effective_distance := _distance if tracking else _distance + dead_distance_offset

	var cos_e := cos(_elevation)
	var offset := Vector3(sin(_yaw) * cos_e, sin(_elevation), cos(_yaw) * cos_e) * effective_distance
	var camera_pos := _focus + offset
	var look_target := _focus
	var target_fov := _base_fov
	if _closeup_left > 0.0:
		if _closeup_left > CLOSEUP_BLEND_OUT:
			_closeup_blend = minf(1.0, _closeup_blend + delta / CLOSEUP_BLEND_IN)
		else:
			var countdown := smoothstep(0.0, 1.0, _closeup_left / CLOSEUP_BLEND_OUT)
			_closeup_blend = minf(_closeup_blend, countdown)
	else:
		_closeup_blend = 0.0
	if _closeup_left > 0.0 or _closeup_blend > 0.0:
		var close_focus := Vector3(
			_target.global_position.x,
			_target.global_position.y + CLOSEUP_FOCUS_HEIGHT,
			_target.global_position.z
		)
		var close_pos := _closeup_position(close_focus)
		var weight := smoothstep(0.0, 1.0, _closeup_blend)
		camera_pos = camera_pos.lerp(close_pos, weight)
		look_target = _focus.lerp(close_focus, weight)
		target_fov = lerpf(_base_fov, CLOSEUP_FOV, weight)
	global_position = camera_pos
	look_at(look_target, Vector3.UP)
	fov = target_fov

	var shake := _trauma * _trauma
	if shake > 0.0001:
		var t := _time * 42.0
		global_position += global_basis.x * (sin(t * 1.13) * 0.14 * shake)
		global_position += global_basis.y * (sin(t * 1.71 + 0.7) * 0.11 * shake)
		rotate_object_local(Vector3.FORWARD, sin(t * 0.83 + 1.1) * 0.05 * shake)
		rotate_object_local(Vector3.RIGHT, sin(t * 1.37 + 0.3) * 0.025 * shake)


func add_shake(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.2)


func play_closeup(duration: float) -> void:
	if duration <= 0.0:
		return
	_closeup_duration = duration
	_closeup_left = duration
	_yaw = deg_to_rad(start_yaw_deg)
	_elevation = deg_to_rad(elevation_deg)
	_distance = distance


func stop_closeup() -> void:
	_closeup_left = 0.0


func is_closeup_active() -> bool:
	return _closeup_left > 0.0 or _closeup_blend > 0.0


func closeup_blend() -> float:
	return _closeup_blend


func _behind_target_yaw() -> float:
	if _target is Player and is_instance_valid(_target):
		var facing := (_target as Player).get_facing()
		facing.y = 0.0
		if facing.length_squared() >= 0.0001:
			facing = facing.normalized()
			return atan2(-facing.x, -facing.z)
	return deg_to_rad(start_yaw_deg)


## Builds the close-up framing from the CLOSEUP_* constants. The focus point
## is raised by CLOSEUP_FOCUS_HEIGHT; from it, the camera sits CLOSEUP_DISTANCE
## along the player's facing, CLOSEUP_SIDE_START -> CLOSEUP_SIDE_END to the
## right (eased over the shot), and CLOSEUP_RISE up. Looking back at the focus
## sets the angle, and CLOSEUP_FOV controls the lens. Non-player targets use
## the fixed forward/up fallback.
func _closeup_position(focus: Vector3) -> Vector3:
	if _target is Player:
		var facing := (_target as Player).get_facing()
		facing.y = 0.0
		if facing.length_squared() < 0.0001:
			facing = Vector3.FORWARD
		facing = facing.normalized()
		var right := facing.cross(Vector3.UP).normalized()
		var progress := 1.0 - clampf(_closeup_left / maxf(_closeup_duration, 0.001), 0.0, 1.0)
		var side := lerpf(CLOSEUP_SIDE_START, CLOSEUP_SIDE_END, smoothstep(0.0, 1.0, progress))
		return focus + facing * CLOSEUP_DISTANCE + right * side + Vector3.UP * CLOSEUP_RISE
	return focus + Vector3(0.0, CLOSEUP_RISE, CLOSEUP_DISTANCE)


## While LALT is held the cursor is released (visible, free to move over the UI);
## releasing it recaptures the mouse for camera control.
func _update_alt_capture() -> void:
	var want_alt := Input.is_key_pressed(KEY_ALT)
	if want_alt == _alt_uncaptured:
		return
	_alt_uncaptured = want_alt
	if want_alt:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif not (_target is Player and (_target as Player).is_dead()):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _snap() -> void:
	if _target == null or not is_instance_valid(_target):
		return
	_focus = Vector3(_target.global_position.x, target_height, _target.global_position.z)
	var cos_e := cos(_elevation)
	global_position = _focus + Vector3(sin(_yaw) * cos_e, sin(_elevation), cos(_yaw) * cos_e) * _distance
	look_at(_focus, Vector3.UP)

class_name MobileControls
extends Control
## Stable Android touch controls: TouchScreenButton for actions and a raw
## InputEventScreenTouch/Drag joystick. The overlay reveals itself on the first
## touch so desktop stays clean.

const INK := Color(0.11, 0.10, 0.09)
const PAPER := Color(0.96, 0.93, 0.86, 0.92)
const JOYSTICK_SIZE := Vector2(360.0, 360.0)
const JOYSTICK_KNOB := 64.0
const ATTACK_SIZE := 212.0
const BUTTON_SIZE := 148.0
const SMALL_SIZE := 72.0
const MEDIUM_SIZE := 1.5*SMALL_SIZE
const TINY_SIZE := 84.0
const GAP := 10.0
const EDGE := 85.0
const XEDGE := 125.0
const DEADZONE := 0.18
const DARKEN_WITH_LIT := 0.58

var _player: Player
var _menu: PauseMenu
var _center: MonsterControlCenter
var _joystick: Control
var _joystick_touch := -1
var _built := false
var _overlay_buttons := {}
var _show_controls := false
var _mouse_joystick := false
var _brightness := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(&"mobile_controls")
	visible = is_mobile() or _show_controls
	resized.connect(_on_resized)
	if visible:
		_rebuild()


## Settings toggle: force the control overlay on (e.g. desktop with a mouse).
func set_show_controls(show: bool) -> void:
	_show_controls = show
	visible = show or is_mobile()
	if visible and not _built:
		_rebuild()


func is_showing_controls() -> bool:
	return _show_controls


func set_brightness(amount: float) -> void:
	_brightness = clampf(amount, 0.0, 1.0)
	_apply_brightness()


func bind(player: Player, menu: PauseMenu, center: MonsterControlCenter) -> void:
	_player = player
	_menu = menu
	_center = center
	if _center != null:
		_center.interaction_changed.connect(_on_interaction_changed)
		_set_interact_visible(_center.can_interact())


func _set_interact_visible(visible: bool) -> void:
	var button := _overlay_buttons.get("interact") as CanvasItem
	if button != null:
		button.visible = visible and not (_menu != null and _menu.is_open())


func _on_interaction_changed(can_interact: bool) -> void:
	_set_interact_visible(can_interact)


func is_mobile() -> bool:
	return OS.has_feature("android") or OS.has_feature("ios") \
		or OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()


func contains_joystick_point(position: Vector2) -> bool:
	return _joystick != null and _joystick.get_global_rect().has_point(position)


func _on_resized() -> void:
	if visible and size.x > 0.0 and size.y > 0.0:
		_rebuild()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if not visible:
			visible = true
			_rebuild()
		if not _built:
			return
		if touch.pressed:
			if _joystick.get_global_rect().has_point(touch.position):
				_joystick_touch = touch.index
				_update_joystick(touch.position)
				get_viewport().set_input_as_handled()
		elif touch.index == _joystick_touch:
			_joystick_touch = -1
			_release_joystick()
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == _joystick_touch:
		_update_joystick(event.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		_on_mouse_button(event)
	elif event is InputEventMouseMotion and _mouse_joystick:
		_update_joystick(event.position)
		get_viewport().set_input_as_handled()


func _on_mouse_button(event: InputEventMouseButton) -> void:
	if not visible or _built == false or _joystick == null:
		return
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event.pressed:
		if _joystick.get_global_rect().has_point(event.position):
			_mouse_joystick = true
			_update_joystick(event.position)
			get_viewport().set_input_as_handled()
	else:
		if _mouse_joystick:
			_mouse_joystick = false
			_release_joystick()
			get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if not visible:
		return
	var menu_open := _menu != null and _menu.is_open()
	for child in get_children():
		if child.name == "Joystick":
			child.visible = not menu_open
	for id in _overlay_buttons:
		var button := _overlay_buttons[id] as CanvasItem
		if button != null:
			button.visible = not menu_open
			if id == "interact":
				button.visible = button.visible and _center != null and _center.can_interact()


func _rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_overlay_buttons.clear()
	_built = true
	_joystick = _add_joystick()
	var right := size.x - XEDGE
	var bottom := size.y - EDGE
	var s := minf(size.x / 1280.0, size.y / 720.0)
	var attack := Vector2(right - ATTACK_SIZE, bottom - ATTACK_SIZE)
	var attack_center := attack + Vector2(ATTACK_SIZE, ATTACK_SIZE) * 0.5
	_add_button("attack", "ATK", "attack", attack, ATTACK_SIZE)
	_add_button("skill_q", "Q", "skill_q", attack_center + Vector2(-ATTACK_SIZE - BUTTON_SIZE + 80.0, -BUTTON_SIZE * 0.5 + 58.0) * s, BUTTON_SIZE)
	_add_button("skill_e", "E", "skill_e", attack_center + Vector2(-ATTACK_SIZE * 0.5 - BUTTON_SIZE, -ATTACK_SIZE * 0.72) * s, BUTTON_SIZE)
	_add_button("skill_r", "R", "skill_r", attack_center + Vector2(-ATTACK_SIZE * 0.25 - BUTTON_SIZE*0.5, -ATTACK_SIZE * 1.23) * s, BUTTON_SIZE)
	_add_button("skill_t", "T", "skill_t", attack_center + Vector2(ATTACK_SIZE * 0.1, -ATTACK_SIZE * 0.53 - BUTTON_SIZE - 12.0) * s, BUTTON_SIZE)
	_add_button("dodge", "DGE", "dodge", attack_center + Vector2(-ATTACK_SIZE * 0.4 - SMALL_SIZE - 8.0, ATTACK_SIZE * 0.4 + SMALL_SIZE * 0.2) * s, MEDIUM_SIZE)
	_add_button("jump", "JMP", "jump", attack_center + Vector2(ATTACK_SIZE * 0.21 + TINY_SIZE, -ATTACK_SIZE * 0.5 - TINY_SIZE + 28.0) * s, MEDIUM_SIZE)
	_add_button("crouch", "CRH", "crouch", attack_center + Vector2(ATTACK_SIZE * 0.1 + SMALL_SIZE, SMALL_SIZE + 20.0) * s, TINY_SIZE)
	_add_button("pause", "II", "ui_cancel", Vector2(right - BUTTON_SIZE*0.5, EDGE*0.5), BUTTON_SIZE)
	_add_button("interact", "USE", "interact", size/2 + Vector2(BUTTON_SIZE, SMALL_SIZE * 0.5) * s, MEDIUM_SIZE)
	_apply_brightness()


func _lit_tint() -> Color:
	var shade := DARKEN_WITH_LIT * _brightness
	return Color(shade, shade, shade, 1.0)


func _apply_brightness() -> void:
	var tint := _lit_tint()
	for id in _overlay_buttons:
		var button := _overlay_buttons[id] as CanvasItem
		if button != null:
			button.self_modulate = tint
	if _joystick != null:
		var base := _joystick.get_node_or_null(^"Base") as CanvasItem
		if base != null:
			base.self_modulate = tint
		var knob := _joystick.get_node_or_null(^"Knob") as CanvasItem
		if knob != null:
			knob.self_modulate = tint


func _add_joystick() -> Control:
	var pad := Control.new()
	pad.name = "Joystick"
	pad.position = Vector2(XEDGE, size.y - JOYSTICK_SIZE.y - EDGE)
	pad.size = JOYSTICK_SIZE
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var base := Panel.new()
	base.name = "Base"
	base.set_anchors_preset(Control.PRESET_FULL_RECT)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var base_style := StyleBoxFlat.new()
	base_style.bg_color = Color(0.96, 0.93, 0.86, 0.45)
	base_style.border_color = INK
	base_style.set_border_width_all(2)
	base_style.set_corner_radius_all(int(JOYSTICK_SIZE.x * 0.5))
	base.add_theme_stylebox_override("panel", base_style)
	pad.add_child(base)
	var knob := Panel.new()
	knob.name = "Knob"
	knob.size = Vector2(JOYSTICK_KNOB, JOYSTICK_KNOB)
	knob.position = (JOYSTICK_SIZE - Vector2(JOYSTICK_KNOB, JOYSTICK_KNOB)) * 0.5
	knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var knob_style := StyleBoxFlat.new()
	knob_style.bg_color = PAPER
	knob_style.border_color = INK
	knob_style.set_border_width_all(2)
	knob_style.set_corner_radius_all(int(JOYSTICK_KNOB * 0.5))
	knob.add_theme_stylebox_override("panel", knob_style)
	pad.add_child(knob)
	add_child(pad)
	return pad


func _add_button(id: String, text: String, action: String, position: Vector2, size: float = BUTTON_SIZE) -> void:
	var button := TouchScreenButton.new()
	button.name = "Mobile%s" % id
	button.position = position
	if action != "":
		button.action = action
	else:
		button.pressed.connect(_on_mobile_back)
	button.visibility_mode = 1
	button.texture_normal = _circle_texture(PAPER, size)
	button.texture_pressed = _circle_texture(PAPER.lightened(0.10), size)
	var label := Label.new()
	label.text = text
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", int(size * 0.24))
	label.add_theme_color_override("font_color", INK)
	button.add_child(label)
	add_child(button)
	_overlay_buttons[id] = button


func _circle_texture(color: Color, size: float = BUTTON_SIZE) -> ImageTexture:
	var image := Image.create(int(size), int(size), false, Image.FORMAT_RGBA8)
	var center := Vector2(size, size) * 0.5
	var radius := size * 0.5 - 2.0
	for y in int(size):
		for x in int(size):
			var distance := Vector2(x, y) + Vector2(0.5, 0.5) - center
			if distance.length() <= radius:
				image.set_pixel(x, y, color)
	return ImageTexture.create_from_image(image)


func _update_joystick(position: Vector2) -> void:
	if _joystick == null:
		return
	var knob := _joystick.get_node_or_null(^"Knob") as Control
	var local: Vector2 = _joystick.get_global_transform().affine_inverse() * position
	var center := JOYSTICK_SIZE * 0.5
	var offset: Vector2 = local - center
	var radius := JOYSTICK_SIZE.x * 0.5 - JOYSTICK_KNOB * 0.25
	if offset.length() > radius:
		offset = offset.normalized() * radius
	var vector: Vector2 = offset / radius
	if vector.length() < DEADZONE:
		vector = Vector2.ZERO
	_set_move_actions(vector)
	if knob != null:
		knob.position = center + offset - Vector2(JOYSTICK_KNOB, JOYSTICK_KNOB) * 0.5


func _release_joystick() -> void:
	_set_move_actions(Vector2.ZERO)
	var knob := _joystick.get_node_or_null(^"Knob") as Control
	if knob != null:
		knob.position = (JOYSTICK_SIZE - Vector2(JOYSTICK_KNOB, JOYSTICK_KNOB)) * 0.5


func _set_move_actions(vector: Vector2) -> void:
	_set_action("move_left", vector.x < -DEADZONE)
	_set_action("move_right", vector.x > DEADZONE)
	_set_action("move_forward", vector.y < -DEADZONE)
	_set_action("move_back", vector.y > DEADZONE)


func _set_action(action: StringName, pressed: bool) -> void:
	if pressed:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _on_mobile_back() -> void:
	if _menu != null:
		_menu.go_back()


func _emit_action_test(action: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)

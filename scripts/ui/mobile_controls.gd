@tool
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
var ink := INK
var paper := PAPER
var joystick_size := JOYSTICK_SIZE
var joystick_knob := JOYSTICK_KNOB
var attack_size := ATTACK_SIZE
var button_size := BUTTON_SIZE
var small_size := SMALL_SIZE
var medium_size := MEDIUM_SIZE
var tiny_size := TINY_SIZE
var gap := GAP
var edge := EDGE
var xedge := XEDGE
var deadzone := DEADZONE
var darken_with_lit := DARKEN_WITH_LIT
const DEFAULT_THEME_PATH := "res://resources/ui/ink_theme.tres"
const DEFAULT_UI_LAYOUT_PATH := "res://resources/ui/mobile_controls_layout.tres"

@export var ui_theme: UiThemeDef
@export var ui_layout: UiLayout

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


func _layout() -> UiLayout:
	if ui_layout != null:
		return ui_layout
	var loaded: Variant = load(DEFAULT_UI_LAYOUT_PATH) if ResourceLoader.exists(DEFAULT_UI_LAYOUT_PATH) else UiLayout.new()
	ui_layout = loaded as UiLayout
	return ui_layout


func _layout_path() -> String:
	var path := ui_layout.resource_path if ui_layout != null else ""
	return path if path != "" else DEFAULT_UI_LAYOUT_PATH


func _layout_paths() -> Array[NodePath]:
	return [
		NodePath("Joystick"),
		NodePath("Mobileattack"),
		NodePath("Mobileskill_q"),
		NodePath("Mobileskill_e"),
		NodePath("Mobileskill_r"),
		NodePath("Mobileskill_t"),
		NodePath("Mobiledodge"),
		NodePath("Mobilejump"),
		NodePath("Mobilecrouch"),
		NodePath("Mobilepause"),
		NodePath("Mobileinteract"),
	]


func _apply_ui_layout() -> void:
	_layout().apply(self)


func _capture_ui_layout() -> bool:
	return _layout().capture(self, _layout_paths())


func _sync_ui_layout_editor() -> void:
	if _capture_ui_layout():
		ResourceSaver.save(_layout(), _layout_path())


func _theme() -> UiThemeDef:
	return ui_theme if ui_theme != null else load(DEFAULT_THEME_PATH) as UiThemeDef

func _apply_theme() -> void:
	var t := _theme()
	ink = t.ink
	paper = t.paper
	joystick_size = t.joystick_size
	joystick_knob = t.joystick_knob
	attack_size = t.attack_size
	button_size = t.button_size
	small_size = t.small_size
	medium_size = t.medium_size
	tiny_size = t.tiny_size
	gap = t.gap
	edge = t.edge
	xedge = t.xedge
	deadzone = t.deadzone
	darken_with_lit = t.darken_with_lit


func _enter_tree() -> void:
	if Engine.is_editor_hint():
		_apply_theme()
		_show_controls = true
		visible = true
		if not _built:
			_rebuild()


func _ready() -> void:
	_apply_theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(&"mobile_controls")
	if Engine.is_editor_hint():
		_show_controls = true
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
	if Engine.is_editor_hint():
		return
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
	if Engine.is_editor_hint():
		_sync_ui_layout_editor()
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
	_overlay_buttons.clear()
	_built = true
	_joystick = _add_joystick()
	var right := size.x - xedge
	var bottom := size.y - edge
	var s := minf(size.x / 1280.0, size.y / 720.0)
	var attack := Vector2(right - attack_size, bottom - attack_size)
	var attack_center := attack + Vector2(attack_size, attack_size) * 0.5
	_add_button("attack", "ATK", "attack", attack, attack_size)
	_add_button("skill_q", "Q", "skill_q", attack_center + Vector2(-attack_size - button_size + 80.0, -button_size * 0.5 + 58.0) * s, button_size)
	_add_button("skill_e", "E", "skill_e", attack_center + Vector2(-attack_size * 0.5 - button_size, -attack_size * 0.72) * s, button_size)
	_add_button("skill_r", "R", "skill_r", attack_center + Vector2(-attack_size * 0.25 - button_size*0.5, -attack_size * 1.23) * s, button_size)
	_add_button("skill_t", "T", "skill_t", attack_center + Vector2(attack_size * 0.1, -attack_size * 0.53 - button_size - 12.0) * s, button_size)
	_add_button("dodge", "DGE", "dodge", attack_center + Vector2(-attack_size * 0.4 - small_size - 8.0, attack_size * 0.4 + small_size * 0.2) * s, medium_size)
	_add_button("jump", "JMP", "jump", attack_center + Vector2(attack_size * 0.21 + tiny_size, -attack_size * 0.5 - tiny_size + 28.0) * s, medium_size)
	_add_button("crouch", "CRH", "crouch", attack_center + Vector2(attack_size * 0.1 + small_size, small_size + 20.0) * s, tiny_size)
	_add_button("pause", "II", "ui_cancel", Vector2(right - button_size*0.5, edge*0.5), button_size)
	_add_button("interact", "USE", "interact", size/2 + Vector2(button_size, small_size * 0.5) * s, medium_size)
	_apply_ui_layout()
	_apply_brightness()


func _lit_tint() -> Color:
	var shade := darken_with_lit * _brightness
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
	var pad := get_node_or_null(^"Joystick") as Control
	if pad == null:
		pad = Control.new()
		pad.name = "Joystick"
		add_child(pad)
	pad.position = Vector2(xedge, size.y - joystick_size.y - edge)
	pad.size = joystick_size
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE if not Engine.is_editor_hint() else Control.MOUSE_FILTER_STOP
	if pad.get_node_or_null(^"Base") == null:
		var base := Panel.new()
		base.name = "Base"
		base.set_anchors_preset(Control.PRESET_FULL_RECT)
		base.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var base_style := StyleBoxFlat.new()
		base_style.bg_color = Color(0.96, 0.93, 0.86, 0.45)
		base_style.border_color = ink
		base_style.set_border_width_all(2)
		base_style.set_corner_radius_all(int(joystick_size.x * 0.5))
		base.add_theme_stylebox_override("panel", base_style)
		pad.add_child(base)
	if pad.get_node_or_null(^"Knob") == null:
		var knob := Panel.new()
		knob.name = "Knob"
		knob.size = Vector2(joystick_knob, joystick_knob)
		knob.position = (joystick_size - Vector2(joystick_knob, joystick_knob)) * 0.5
		knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var knob_style := StyleBoxFlat.new()
		knob_style.bg_color = paper
		knob_style.border_color = ink
		knob_style.set_border_width_all(2)
		knob_style.set_corner_radius_all(int(joystick_knob * 0.5))
		knob.add_theme_stylebox_override("panel", knob_style)
		pad.add_child(knob)
	return pad


func _button_node(id: String) -> CanvasItem:
	return get_node_or_null(NodePath("Mobile%s" % id))


func _add_button(id: String, text: String, action: String, position: Vector2, size: float = button_size) -> void:
	var button := _button_node(id)
	if button == null:
		button = Button.new()
		button.name = "Mobile%s" % id
		add_child(button)
	button.position = position
	if button is Control:
		(button as Control).size = Vector2(size, size)
	if Engine.is_editor_hint():
		if button is Button:
			(button as Button).text = text
			(button as Button).add_theme_font_size_override("font_size", int(size * 0.24))
		var circle := StyleBoxFlat.new()
		circle.bg_color = paper
		circle.border_color = ink
		circle.set_border_width_all(2)
		circle.set_corner_radius_all(int(size * 0.5))
		button.add_theme_stylebox_override("normal", circle)
		var circle_hover := circle.duplicate() as StyleBoxFlat
		circle_hover.bg_color = paper.lightened(0.10)
		button.add_theme_stylebox_override("hover", circle_hover)
		button.add_theme_stylebox_override("pressed", circle_hover)
		button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	else:
		var touch := button as TouchScreenButton
		if touch == null:
			var pos: Vector2 = button.position
			var node_name: String = button.name
			var parent := button.get_parent()
			if parent != null:
				parent.remove_child(button)
			button.queue_free()
			touch = TouchScreenButton.new()
			touch.name = node_name
			touch.position = pos
			add_child(touch)
			button = touch
		touch.action = action
		touch.texture_normal = _circle_texture(paper, size)
		touch.texture_pressed = _circle_texture(paper.lightened(0.10), size)
		_add_touch_label(touch, text, size)
	_overlay_buttons[id] = button


func _add_touch_label(touch: TouchScreenButton, text: String, size: float) -> void:
	var label := touch.get_node_or_null(^"Label") as Label
	if label == null:
		label = Label.new()
		label.name = &"Label"
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		touch.add_child(label)
	label.text = text
	label.position = Vector2.ZERO
	label.size = Vector2(size, size)
	label.add_theme_font_size_override("font_size", int(size * 0.24))
	label.add_theme_color_override("font_color", ink)


func _circle_texture(color: Color, size: float = button_size) -> ImageTexture:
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
	var center := joystick_size * 0.5
	var offset: Vector2 = local - center
	var radius := joystick_size.x * 0.5 - joystick_knob * 0.25
	if offset.length() > radius:
		offset = offset.normalized() * radius
	var vector: Vector2 = offset / radius
	if vector.length() < deadzone:
		vector = Vector2.ZERO
	_set_move_actions(vector)
	if knob != null:
		knob.position = center + offset - Vector2(joystick_knob, joystick_knob) * 0.5


func _release_joystick() -> void:
	_set_move_actions(Vector2.ZERO)
	var knob := _joystick.get_node_or_null(^"Knob") as Control
	if knob != null:
		knob.position = (joystick_size - Vector2(joystick_knob, joystick_knob)) * 0.5


func _set_move_actions(vector: Vector2) -> void:
	_set_action("move_left", vector.x < -deadzone)
	_set_action("move_right", vector.x > deadzone)
	_set_action("move_forward", vector.y < -deadzone)
	_set_action("move_back", vector.y > deadzone)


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

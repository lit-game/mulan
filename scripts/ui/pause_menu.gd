class_name PauseMenu
extends CanvasLayer
## ESC pause menu: main page with Settings/Exit, settings page with training
## monster attacks and hero selection.

enum Page { MAIN, SETTINGS, MONSTERS }

const INK := Color(0.11, 0.10, 0.09)
const PAPER := Color(0.96, 0.93, 0.86)
const DIM := Color(0.08, 0.07, 0.06, 0.46)
const ACCENT := Color(0.88, 0.62, 0.14)
const SETTINGS_PATH := "user://settings.cfg"
const SETTINGS_SECTION := "settings"
const TIME_OF_DAY_KEY := "time_of_day"
const DEFAULT_TIME_OF_DAY := 12.0
const TIME_OF_DAY_MIN := 0.0
const TIME_OF_DAY_MAX := 24.0
const TIME_OF_DAY_STEP := 0.25
var ink := INK
var paper := PAPER
var dim := DIM
var accent := ACCENT
const DEFAULT_THEME_PATH := "res://resources/ui/ink_theme.tres"

@export var ui_theme: UiThemeDef

signal time_of_day_changed(hours: float)

var _player: Player
var _monster: TrainingMonster
var _open := false
var _page := Page.MAIN
var _syncing_hero := false
var _root: Control
var _main_panel: Control
var _settings_panel: Control
var _monster_panel: Control
var _monster_options: VBoxContainer
var _monster_center: MonsterControlCenter
var _attack_check: CheckButton
var _auto_respawn_check: CheckButton
var _undead_check: CheckButton
var _frequency_slider: HSlider
var _frequency_value: Label
var _time_slider: HSlider
var _time_value: Label
var _time_of_day := DEFAULT_TIME_OF_DAY
var _syncing_time := false
var _hero_option: OptionButton
var _controls_check: CheckButton


func _theme() -> UiThemeDef:
	return ui_theme if ui_theme != null else load(DEFAULT_THEME_PATH) as UiThemeDef

func _apply_theme() -> void:
	var t := _theme()
	ink = t.ink
	paper = t.paper
	dim = t.dim
	accent = t.accent


func _ready() -> void:
	_apply_theme()
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_time_of_day = _load_saved_time_of_day()
	_build()
	_sync_time_of_day()
	visible = false


func bind(player: Player, monster: TrainingMonster) -> void:
	_player = player
	_monster = monster
	if _attack_check != null and _monster != null:
		_attack_check.button_pressed = _monster.attacks_enabled
	_sync_undead()
	_sync_auto_respawn()
	_sync_frequency()
	_sync_hero_option()
	_sync_controls()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		toggle()
		get_viewport().set_input_as_handled()


func _on_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		close()


func is_open() -> bool:
	return _open


func page_name() -> String:
	match _page:
		Page.MAIN:
			return "main"
		Page.SETTINGS:
			return "settings"
	return "monsters"


func is_monster_attack_checked() -> bool:
	return _attack_check.button_pressed if _attack_check != null else false


func is_auto_respawn_checked() -> bool:
	return _auto_respawn_check.button_pressed if _auto_respawn_check != null else false


func is_undead_checked() -> bool:
	return _undead_check.button_pressed if _undead_check != null else false


func is_controls_checked() -> bool:
	return _controls_check.button_pressed if _controls_check != null else false


func monster_attack_frequency() -> float:
	return _monster.attack_frequency if _monster != null else 1.0


func frequency_text() -> String:
	return _frequency_value.text if _frequency_value != null else ""


func time_of_day() -> float:
	return _time_of_day


func time_text() -> String:
	return _time_value.text if _time_value != null else ""


func set_time_of_day(hours: float) -> void:
	var clamped := clampf(hours, TIME_OF_DAY_MIN, TIME_OF_DAY_MAX)
	_syncing_time = true
	if _time_slider != null:
		_time_slider.value = clamped
	_syncing_time = false
	_time_of_day = clamped
	_update_time_text()
	_save_time_of_day()
	time_of_day_changed.emit(_time_of_day)


func selected_hero_index() -> int:
	return _hero_option.get_selected_index() if _hero_option != null else -1


func bind_monster_center(center: MonsterControlCenter) -> void:
	_monster_center = center
	_sync_monster_options()


func set_monster(monster: TrainingMonster) -> void:
	_monster = monster
	if _attack_check != null and _monster != null:
		_attack_check.button_pressed = _monster.attacks_enabled
	_sync_auto_respawn()
	_sync_frequency()
	_sync_monster_options()


func open_monster_selection() -> void:
	if not _open:
		open()
	_sync_monster_options()
	_set_page(Page.MONSTERS)


func toggle() -> void:
	if _open:
		close()
	else:
		open()


func open() -> void:
	if _open:
		return
	_open = true
	if _monster != null and _attack_check != null:
		_attack_check.button_pressed = _monster.attacks_enabled
	_sync_auto_respawn()
	_sync_frequency()
	_sync_hero_option()
	_set_page(Page.MAIN)
	visible = true
	_root.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true


func close() -> void:
	if not _open:
		return
	_open = false
	visible = false
	_root.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _build() -> void:
	_root = Control.new()
	_root.name = "PauseMenuRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.visible = false
	add_child(_root)

	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = dim
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.gui_input.connect(_on_backdrop_input)
	_root.add_child(backdrop)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	_main_panel = _make_panel("PAUSED")
	var main_box := _main_panel.get_child(0) as VBoxContainer
	var settings_button := _make_button("Settings")
	var main_back_button := _make_button("BACK")
	var exit_button := _make_button("Exit")
	main_box.add_child(settings_button)
	main_box.add_child(main_back_button)
	main_box.add_child(exit_button)
	settings_button.pressed.connect(func() -> void: _set_page(Page.SETTINGS))
	main_back_button.pressed.connect(func() -> void: close())
	exit_button.pressed.connect(func() -> void: get_tree().quit())
	center.add_child(_main_panel)

	_monster_panel = _make_panel("MONSTER CONTROL")
	_monster_panel.visible = false
	var monster_box := _monster_panel.get_child(0) as VBoxContainer
	_monster_options = VBoxContainer.new()
	_monster_options.add_theme_constant_override("separation", 10)
	monster_box.add_child(_monster_options)
	var respawn_button := _make_button("Respawn Monster")
	monster_box.add_child(respawn_button)
	respawn_button.pressed.connect(func() -> void:
		if _monster_center != null:
			_monster_center.respawn_active())
	var monster_back := _make_button("Back")
	monster_box.add_child(monster_back)
	monster_back.pressed.connect(func() -> void: close())
	center.add_child(_monster_panel)

	_settings_panel = _make_panel("SETTINGS")
	_settings_panel.visible = false
	var settings_box := _settings_panel.get_child(0) as VBoxContainer
	_attack_check = CheckButton.new()
	_attack_check.text = "Training Monster Attacks"
	_attack_check.add_theme_color_override("font_color", ink)
	_attack_check.add_theme_color_override("font_hover_color", ink)
	_attack_check.add_theme_color_override("font_pressed_color", ink)
	_attack_check.toggled.connect(_on_attack_toggled)
	settings_box.add_child(_attack_check)

	var frequency_label := Label.new()
	frequency_label.text = "Monster Attack Frequency"
	frequency_label.add_theme_color_override("font_color", ink)
	settings_box.add_child(frequency_label)
	var frequency_row := HBoxContainer.new()
	frequency_row.add_theme_constant_override("separation", 12)
	_frequency_slider = HSlider.new()
	_frequency_slider.min_value = 0.5
	_frequency_slider.max_value = 3.0
	_frequency_slider.step = 0.25
	_frequency_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_frequency_slider.add_theme_color_override("font_color", ink)
	_frequency_slider.value_changed.connect(_on_frequency_changed)
	_frequency_value = Label.new()
	_frequency_value.add_theme_color_override("font_color", ink)
	_frequency_value.custom_minimum_size = Vector2(52.0, 0.0)
	frequency_row.add_child(_frequency_slider)
	frequency_row.add_child(_frequency_value)
	settings_box.add_child(frequency_row)

	var time_label := Label.new()
	time_label.text = "Game Time"
	time_label.add_theme_color_override("font_color", ink)
	settings_box.add_child(time_label)
	var time_row := HBoxContainer.new()
	time_row.add_theme_constant_override("separation", 12)
	_time_slider = HSlider.new()
	_time_slider.min_value = TIME_OF_DAY_MIN
	_time_slider.max_value = TIME_OF_DAY_MAX
	_time_slider.step = TIME_OF_DAY_STEP
	_time_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_time_slider.add_theme_color_override("font_color", ink)
	_time_slider.value_changed.connect(_on_time_of_day_changed)
	_time_value = Label.new()
	_time_value.add_theme_color_override("font_color", ink)
	_time_value.custom_minimum_size = Vector2(52.0, 0.0)
	time_row.add_child(_time_slider)
	time_row.add_child(_time_value)
	settings_box.add_child(time_row)

	_auto_respawn_check = CheckButton.new()
	_auto_respawn_check.text = "Monster Auto Respawn"
	_auto_respawn_check.add_theme_color_override("font_color", ink)
	_auto_respawn_check.add_theme_color_override("font_hover_color", ink)
	_auto_respawn_check.add_theme_color_override("font_pressed_color", ink)
	_auto_respawn_check.toggled.connect(_on_auto_respawn_toggled)
	settings_box.add_child(_auto_respawn_check)

	_undead_check = CheckButton.new()
	_undead_check.text = "Player Undead"
	_undead_check.add_theme_color_override("font_color", ink)
	_undead_check.add_theme_color_override("font_hover_color", ink)
	_undead_check.add_theme_color_override("font_pressed_color", ink)
	_undead_check.toggled.connect(_on_undead_toggled)
	settings_box.add_child(_undead_check)

	_controls_check = CheckButton.new()
	_controls_check.text = "Show Control Buttons"
	_controls_check.add_theme_color_override("font_color", ink)
	_controls_check.add_theme_color_override("font_hover_color", ink)
	_controls_check.add_theme_color_override("font_pressed_color", ink)
	_controls_check.toggled.connect(_on_controls_toggled)
	settings_box.add_child(_controls_check)

	var hero_label := Label.new()
	hero_label.text = "Change Hero"
	hero_label.add_theme_color_override("font_color", ink)
	settings_box.add_child(hero_label)
	_hero_option = OptionButton.new()
	_hero_option.add_theme_color_override("font_color", ink)
	_hero_option.add_theme_color_override("font_hover_color", ink)
	_hero_option.add_theme_color_override("font_pressed_color", ink)
	_hero_option.item_selected.connect(_on_hero_selected)
	for id in HeroRegistry.ids():
		var hero := HeroRegistry.definition(id)
		_hero_option.add_item(hero.display_name if hero != null else String(id), HeroRegistry.index_of(id))
	settings_box.add_child(_hero_option)
	var back_button := _make_button("Back")
	settings_box.add_child(back_button)
	back_button.pressed.connect(func() -> void: _set_page(Page.MAIN))
	center.add_child(_settings_panel)


func _make_panel(title_text: String) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = paper
	style.border_color = ink
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.name = "Content"
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	var title := Label.new()
	title.text = title_text
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", ink)
	box.add_child(title)
	return panel


func _make_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", 18)
	button.add_theme_color_override("font_color", ink)
	button.add_theme_color_override("font_hover_color", ink)
	button.add_theme_color_override("font_pressed_color", ink)
	button.add_theme_color_override("font_focus_color", ink)
	return button


func go_back() -> void:
	if not _open:
		return
	match _page:
		Page.MONSTERS:
			close()
		Page.MAIN:
			close()
		_:
			_set_page(Page.MAIN)


func _set_page(page: int) -> void:
	_page = page
	_main_panel.visible = page == Page.MAIN
	_settings_panel.visible = page == Page.SETTINGS
	_monster_panel.visible = page == Page.MONSTERS


func _on_attack_toggled(pressed: bool) -> void:
	if _monster != null:
		_monster.attacks_enabled = pressed


func _on_auto_respawn_toggled(pressed: bool) -> void:
	if _monster != null:
		_monster.auto_respawn = pressed


func _on_undead_toggled(pressed: bool) -> void:
	if _player != null:
		_player.undead = pressed


func _on_controls_toggled(pressed: bool) -> void:
	var controls := get_tree().get_first_node_in_group(&"mobile_controls") as MobileControls
	if controls != null:
		controls.set_show_controls(pressed)


func _sync_controls() -> void:
	if _controls_check == null:
		return
	var controls := get_tree().get_first_node_in_group(&"mobile_controls") as MobileControls
	if controls != null:
		_controls_check.button_pressed = controls.is_showing_controls()


func _sync_undead() -> void:
	if _undead_check != null and _player != null:
		_undead_check.button_pressed = _player.undead


func _sync_auto_respawn() -> void:
	if _auto_respawn_check != null and _monster != null:
		_auto_respawn_check.button_pressed = _monster.auto_respawn


func _on_frequency_changed(value: float) -> void:
	if _monster != null:
		_monster.set_attack_frequency(value)
	_update_frequency_text()


func _sync_frequency() -> void:
	if _frequency_slider != null and _monster != null:
		_frequency_slider.value = _monster.attack_frequency
	_update_frequency_text()


func _update_frequency_text() -> void:
	if _frequency_value != null:
		var value := _frequency_slider.value if _frequency_slider != null else 1.0
		_frequency_value.text = "%.2fx" % value


func _on_time_of_day_changed(value: float) -> void:
	if _syncing_time:
		return
	_time_of_day = clampf(value, TIME_OF_DAY_MIN, TIME_OF_DAY_MAX)
	_update_time_text()
	_save_time_of_day()
	time_of_day_changed.emit(_time_of_day)


func _sync_time_of_day() -> void:
	_syncing_time = true
	if _time_slider != null:
		_time_slider.value = _time_of_day
	_syncing_time = false
	_update_time_text()


func _update_time_text() -> void:
	if _time_value == null:
		return
	var total_minutes := roundi(_time_of_day * 60.0) % (24 * 60)
	var hour := int(total_minutes / 60)
	var minute := total_minutes % 60
	_time_value.text = "%02d:%02d" % [hour, minute]


func _load_saved_time_of_day() -> float:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return DEFAULT_TIME_OF_DAY
	var stored: Variant = config.get_value(SETTINGS_SECTION, TIME_OF_DAY_KEY, DEFAULT_TIME_OF_DAY)
	if not (stored is float or stored is int):
		return DEFAULT_TIME_OF_DAY
	var hours := float(stored)
	if is_nan(hours):
		return DEFAULT_TIME_OF_DAY
	return clampf(hours, TIME_OF_DAY_MIN, TIME_OF_DAY_MAX)


func _save_time_of_day() -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value(SETTINGS_SECTION, TIME_OF_DAY_KEY, _time_of_day)
	config.save(SETTINGS_PATH)


func _on_hero_selected(index: int) -> void:
	if not _syncing_hero and _player != null:
		var id := HeroRegistry.id_for_index(index)
		if id != &"":
			_player.switch_hero(id)
	_sync_hero_option()


func _sync_hero_option() -> void:
	if _hero_option == null or _player == null:
		return
	_syncing_hero = true
	_hero_option.select(maxi(0, HeroRegistry.index_of(_player.get_hero_id())))
	_syncing_hero = false

func _sync_monster_options() -> void:
	if _monster_options == null or _monster_center == null:
		return
	for child in _monster_options.get_children():
		_monster_options.remove_child(child)
		child.queue_free()
	for i in _monster_center.monsters.size():
		var monster := _monster_center.monsters[i]
		var button := _make_button(monster.display_name())
		button.disabled = i == _monster_center.active_index
		button.pressed.connect(_monster_center.select_index.bind(i))
		_monster_options.add_child(button)

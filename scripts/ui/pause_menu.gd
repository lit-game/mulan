@tool
class_name PauseMenu
extends CanvasLayer
## ESC pause menu: main page with Settings/Exit, settings page with training
## monster attacks and hero selection.

enum Page { MAIN, SETTINGS, MONSTERS, PROFILE }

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
const CRIT_RATE_KEY := "crit_rate"
const CRIT_EFFECT_KEY := "crit_effect"
const DEFAULT_CRIT_RATE := 0.05
const DEFAULT_CRIT_EFFECT := 1.5
const CRIT_RATE_MIN := 0.05
const CRIT_RATE_MAX := 1.0
const CRIT_RATE_STEP := 0.01
const CRIT_EFFECT_MIN := 1.5
const CRIT_EFFECT_MAX := 3.0
const CRIT_EFFECT_STEP := 0.01
const PROFILE_STYLE_A_KEY := "profile_style_a"
const PROFILE_STYLE_B_KEY := "profile_style_b"
const PROFILE_WILL_BUFF_KEY := "profile_will_buff"
enum ProfileStyleA { TIGER, ARMY }
enum ProfileStyleB { SEA, FOCUS }
const PROFILE_STYLE_TIGER := ProfileStyleA.TIGER
const PROFILE_STYLE_ARMY := ProfileStyleA.ARMY
const PROFILE_STYLE_SEA := ProfileStyleB.SEA
const PROFILE_STYLE_FOCUS := ProfileStyleB.FOCUS
var ink := INK
var paper := PAPER
var dim := DIM
var accent := ACCENT
const DEFAULT_THEME_PATH := "res://resources/ui/ink_theme.tres"
const DEFAULT_UI_LAYOUT_PATH := "res://resources/ui/pause_menu_layout.tres"

@export var ui_theme: UiThemeDef
@export var ui_layout: UiLayout

signal time_of_day_changed(hours: float)
signal crit_changed(rate: float, effect: float)
signal profile_changed(style_a: int, style_b: int)

var _player: Player
var _monster: TrainingMonster
var _open := false
var _page := Page.MAIN
var _syncing_hero := false
var _root: Control
var _main_panel: Control
var _settings_panel: Control
var _monster_panel: Control
var _confirm_panel: Control
var _profile_panel: Control
var _profile_style_a := PROFILE_STYLE_TIGER
var _profile_style_b := PROFILE_STYLE_SEA
var _profile_will_buff := true
var _profile_option_a: OptionButton
var _profile_option_b: OptionButton
var _will_buff_check: CheckButton
var _locale_option: OptionButton
var _monster_options: VBoxContainer
var _monster_center: MonsterControlCenter
var _attack_check: CheckButton
var _auto_respawn_check: CheckButton
var _undead_check: CheckButton
var _frequency_slider: HSlider
var _frequency_value: Label
var _crit_rate_slider: HSlider
var _crit_rate_value: Label
var _crit_effect_slider: HSlider
var _crit_effect_value: Label
var _time_slider: HSlider
var _time_value: Label
var _time_of_day := DEFAULT_TIME_OF_DAY
var _syncing_time := false
var _crit_rate := DEFAULT_CRIT_RATE
var _crit_effect := DEFAULT_CRIT_EFFECT
var _syncing_crit := false
var _hero_option: OptionButton
var _controls_check: CheckButton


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
		NodePath("PauseMenuRoot/Center/MainPanel/Content/SettingsButton"),
		NodePath("PauseMenuRoot/Center/MainPanel/Content/MainBackButton"),
		NodePath("PauseMenuRoot/Center/MainPanel/Content/ExitButton"),
		NodePath("PauseMenuRoot/Center/MonsterPanel/Content/MonsterOptions"),
		NodePath("PauseMenuRoot/Center/MonsterPanel/Content/RespawnButton"),
		NodePath("PauseMenuRoot/Center/MonsterPanel/Content/MonsterBackButton"),
		NodePath("PauseMenuRoot/Center/SettingsPanel/Content/AttackCheck"),
		NodePath("PauseMenuRoot/Center/SettingsPanel/Content/FrequencyLabel"),
		NodePath("PauseMenuRoot/Center/SettingsPanel/Content/FrequencySlider"),
		NodePath("PauseMenuRoot/Center/SettingsPanel/Content/FrequencyValue"),
		NodePath("PauseMenuRoot/Center/SettingsPanel/Content/TimeLabel"),
		NodePath("PauseMenuRoot/Center/SettingsPanel/Content/TimeSlider"),
		NodePath("PauseMenuRoot/Center/SettingsPanel/Content/TimeValue"),
		NodePath("PauseMenuRoot/Center/SettingsPanel/Content/AutoRespawnCheck"),
		NodePath("PauseMenuRoot/Center/SettingsPanel/Content/UndeadCheck"),
		NodePath("PauseMenuRoot/Center/SettingsPanel/Content/ControlsCheck"),
		NodePath("PauseMenuRoot/Center/SettingsPanel/Content/HeroLabel"),
		NodePath("PauseMenuRoot/Center/SettingsPanel/Content/HeroOption"),
		NodePath("PauseMenuRoot/Center/SettingsPanel/Content/SettingsBackButton"),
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
	dim = t.dim
	accent = t.accent


func _ready() -> void:
	_apply_theme()
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_time_of_day = _load_saved_time_of_day()
	_load_saved_crit()
	_load_saved_profile()
	_build()
	_sync_time_of_day()
	_sync_crit()
	_sync_profile_options()
	if Engine.is_editor_hint():
		_open = true
		visible = true
		_root.visible = true
		_set_page(Page.MAIN)
	else:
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
	_sync_hero_profile()


func _sync_hero_profile() -> void:
	if _player == null:
		return
	var hero := _player.get_hero()
	if hero != null and hero.has_method(&"configure_profile"):
		hero.configure_profile(_profile_style_a, _profile_style_b, _crit_rate, _crit_effect)
	if hero != null and "will_buff_enabled" in hero:
		hero.will_buff_enabled = _profile_will_buff


func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	if event.is_action_pressed(&"ui_cancel"):
		toggle()
		get_viewport().set_input_as_handled()
	if _open and _page == Page.SETTINGS and event.is_action_pressed(&"ui_profile"):
		_set_page(Page.PROFILE)
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		_sync_ui_layout_editor()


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
		Page.PROFILE:
			return "profile"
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


func crit_rate() -> float:
	return _crit_rate


func crit_effect() -> float:
	return _crit_effect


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
	return _hero_option.selected if _hero_option != null else -1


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
	center.name = "Center"
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	_main_panel = _make_panel(tr("PAUSED"), "MainPanel", Vector2(360.0, 280.0))
	var main_content := _panel_content(_main_panel)
	var settings_button := _make_button(tr("Settings"))
	settings_button.name = "SettingsButton"
	var main_back_button := _make_button(tr("BACK"))
	main_back_button.name = "MainBackButton"
	var exit_button := _make_button(tr("Exit"))
	exit_button.name = "ExitButton"
	_place_column(main_content, [settings_button, main_back_button, exit_button], Vector2(24.0, 76.0), Vector2(312.0, 44.0), 14.0)
	settings_button.pressed.connect(func() -> void: _set_page(Page.SETTINGS))
	main_back_button.pressed.connect(func() -> void: close())
	exit_button.pressed.connect(func() -> void:
		_main_panel.visible = false
		_confirm_panel.visible = true)
	center.add_child(_main_panel)

	_monster_panel = _make_panel(tr("MONSTER CONTROL"), "MonsterPanel", Vector2(420.0, 360.0))
	_monster_panel.visible = false
	var monster_content := _panel_content(_monster_panel)
	_monster_options = VBoxContainer.new()
	_monster_options.name = "MonsterOptions"
	_monster_options.position = Vector2(24.0, 72.0)
	_monster_options.size = Vector2(372.0, 180.0)
	_monster_options.add_theme_constant_override("separation", 10)
	monster_content.add_child(_monster_options)
	var respawn_button := _make_button(tr("Respawn Monster"))
	respawn_button.name = "RespawnButton"
	var monster_back := _make_button(tr("Back"))
	monster_back.name = "MonsterBackButton"
	_place_row(monster_content, [respawn_button, monster_back], Vector2(24.0, 268.0), Vector2(176.0, 44.0), 20.0)
	respawn_button.pressed.connect(func() -> void:
		if _monster_center != null:
			_monster_center.respawn_active())
	monster_back.pressed.connect(func() -> void: close())
	center.add_child(_monster_panel)

	_settings_panel = _make_panel(tr("SETTINGS"), "SettingsPanel", Vector2(460.0, 720.0))
	_settings_panel.visible = false
	var settings_content := _panel_content(_settings_panel)
	var settings_box := VBoxContainer.new()
	settings_box.name = "SettingsBox"
	settings_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	settings_box.offset_left = 24.0
	settings_box.offset_top = 64.0
	settings_box.offset_right = -24.0
	settings_box.offset_bottom = -24.0
	settings_box.add_theme_constant_override("separation", 10)
	settings_content.add_child(settings_box)

	_attack_check = CheckButton.new()
	_attack_check.name = "AttackCheck"
	_attack_check.text = tr("Training Monster Attacks")
	_attack_check.add_theme_color_override("font_color", ink)
	_attack_check.add_theme_color_override("font_hover_color", ink)
	_attack_check.add_theme_color_override("font_pressed_color", ink)
	_attack_check.toggled.connect(_on_attack_toggled)
	settings_box.add_child(_attack_check)

	settings_box.add_child(_make_setting_label(tr("Monster Attack Frequency")))
	_frequency_slider = HSlider.new()
	_frequency_slider.name = "FrequencySlider"
	_frequency_slider.min_value = 0.5
	_frequency_slider.max_value = 3.0
	_frequency_slider.step = 0.25
	_frequency_slider.value_changed.connect(_on_frequency_changed)
	settings_box.add_child(_make_slider_row(_frequency_slider, _make_value_label()))
	_frequency_value = settings_box.get_child(settings_box.get_child_count() - 1).get_child(1)

	settings_box.add_child(_make_setting_label(tr("Game Time")))
	_time_slider = HSlider.new()
	_time_slider.name = "TimeSlider"
	_time_slider.min_value = TIME_OF_DAY_MIN
	_time_slider.max_value = TIME_OF_DAY_MAX
	_time_slider.step = TIME_OF_DAY_STEP
	_time_slider.value_changed.connect(_on_time_of_day_changed)
	settings_box.add_child(_make_slider_row(_time_slider, _make_value_label()))
	_time_value = settings_box.get_child(settings_box.get_child_count() - 1).get_child(1)

	settings_box.add_child(_make_setting_label(tr("Crit Rate")))
	_crit_rate_slider = HSlider.new()
	_crit_rate_slider.name = "CritRateSlider"
	_crit_rate_slider.min_value = CRIT_RATE_MIN
	_crit_rate_slider.max_value = CRIT_RATE_MAX
	_crit_rate_slider.step = CRIT_RATE_STEP
	_crit_rate_slider.value_changed.connect(_on_crit_rate_changed)
	settings_box.add_child(_make_slider_row(_crit_rate_slider, _make_value_label()))
	_crit_rate_value = settings_box.get_child(settings_box.get_child_count() - 1).get_child(1)

	settings_box.add_child(_make_setting_label(tr("Crit Effect")))
	_crit_effect_slider = HSlider.new()
	_crit_effect_slider.name = "CritEffectSlider"
	_crit_effect_slider.min_value = CRIT_EFFECT_MIN
	_crit_effect_slider.max_value = CRIT_EFFECT_MAX
	_crit_effect_slider.step = CRIT_EFFECT_STEP
	_crit_effect_slider.value_changed.connect(_on_crit_effect_changed)
	settings_box.add_child(_make_slider_row(_crit_effect_slider, _make_value_label()))
	_crit_effect_value = settings_box.get_child(settings_box.get_child_count() - 1).get_child(1)

	_auto_respawn_check = CheckButton.new()
	_auto_respawn_check.name = "AutoRespawnCheck"
	_auto_respawn_check.text = tr("Monster Auto Respawn")
	_auto_respawn_check.add_theme_color_override("font_color", ink)
	_auto_respawn_check.add_theme_color_override("font_hover_color", ink)
	_auto_respawn_check.add_theme_color_override("font_pressed_color", ink)
	_auto_respawn_check.toggled.connect(_on_auto_respawn_toggled)
	settings_box.add_child(_auto_respawn_check)

	_undead_check = CheckButton.new()
	_undead_check.name = "UndeadCheck"
	_undead_check.text = tr("Player Undead")
	_undead_check.add_theme_color_override("font_color", ink)
	_undead_check.add_theme_color_override("font_hover_color", ink)
	_undead_check.add_theme_color_override("font_pressed_color", ink)
	_undead_check.toggled.connect(_on_undead_toggled)
	settings_box.add_child(_undead_check)

	_controls_check = CheckButton.new()
	_controls_check.name = "ControlsCheck"
	_controls_check.text = tr("Show Control Buttons")
	_controls_check.add_theme_color_override("font_color", ink)
	_controls_check.add_theme_color_override("font_hover_color", ink)
	_controls_check.add_theme_color_override("font_pressed_color", ink)
	_controls_check.toggled.connect(_on_controls_toggled)
	settings_box.add_child(_controls_check)

	settings_box.add_child(_make_setting_label(tr("Change Hero")))
	_hero_option = OptionButton.new()
	_hero_option.name = "HeroOption"
	_hero_option.add_theme_color_override("font_color", ink)
	_hero_option.add_theme_color_override("font_hover_color", ink)
	_hero_option.add_theme_color_override("font_pressed_color", ink)
	_hero_option.item_selected.connect(_on_hero_selected)
	settings_box.add_child(_hero_option)
	_rebuild_hero_options()

	settings_box.add_child(_make_setting_label(tr("Language")))
	_locale_option = OptionButton.new()
	_locale_option.name = "LocaleOption"
	_locale_option.add_theme_color_override("font_color", ink)
	_locale_option.add_theme_color_override("font_hover_color", ink)
	_locale_option.add_theme_color_override("font_pressed_color", ink)
	_locale_option.item_selected.connect(_on_locale_selected)
	settings_box.add_child(_locale_option)
	_rebuild_locale_options()

	var settings_buttons := HBoxContainer.new()
	settings_buttons.name = "SettingsButtons"
	settings_buttons.add_theme_constant_override("separation", 20)
	settings_box.add_child(settings_buttons)
	var back_button := _make_button(tr("Back"))
	back_button.name = "SettingsBackButton"
	back_button.pressed.connect(func() -> void: _set_page(Page.MAIN))
	settings_buttons.add_child(back_button)
	var profile_button := _make_button(tr("Hero Profile"))
	profile_button.name = "HeroProfileButton"
	profile_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	profile_button.pressed.connect(func() -> void: _set_page(Page.PROFILE))
	settings_buttons.add_child(profile_button)
	center.add_child(_settings_panel)

	_profile_panel = _make_panel(tr("Hero Profile"), "ProfilePanel", Vector2(460.0, 320.0))
	_profile_panel.visible = false
	var profile_content := _panel_content(_profile_panel)
	var style_a_label := Label.new()
	style_a_label.name = "ProfileStyleALabel"
	style_a_label.text = tr("Lineage")
	style_a_label.position = Vector2(24.0, 72.0)
	style_a_label.size = Vector2(412.0, 24.0)
	style_a_label.add_theme_color_override("font_color", ink)
	profile_content.add_child(style_a_label)
	_profile_option_a = OptionButton.new()
	_profile_option_a.name = "ProfileStyleAOption"
	_profile_option_a.position = Vector2(24.0, 102.0)
	_profile_option_a.size = Vector2(412.0, 32.0)
	_profile_option_a.add_theme_color_override("font_color", ink)
	_profile_option_a.add_theme_color_override("font_hover_color", ink)
	_profile_option_a.add_theme_color_override("font_pressed_color", ink)
	_profile_option_a.item_selected.connect(_on_profile_style_a_selected)
	profile_content.add_child(_profile_option_a)
	var style_b_label := Label.new()
	style_b_label.name = "ProfileStyleBLabel"
	style_b_label.text = tr("Lineage")
	style_b_label.position = Vector2(24.0, 152.0)
	style_b_label.size = Vector2(412.0, 24.0)
	style_b_label.add_theme_color_override("font_color", ink)
	profile_content.add_child(style_b_label)
	_profile_option_b = OptionButton.new()
	_profile_option_b.name = "ProfileStyleBOption"
	_profile_option_b.position = Vector2(24.0, 182.0)
	_profile_option_b.size = Vector2(412.0, 32.0)
	_profile_option_b.add_theme_color_override("font_color", ink)
	_profile_option_b.add_theme_color_override("font_hover_color", ink)
	_profile_option_b.add_theme_color_override("font_pressed_color", ink)
	_profile_option_b.item_selected.connect(_on_profile_style_b_selected)
	profile_content.add_child(_profile_option_b)
	_will_buff_check = CheckButton.new()
	_will_buff_check.name = "WillBuffCheck"
	_will_buff_check.text = tr("Will Buff")
	_will_buff_check.position = Vector2(24.0, 226.0)
	_will_buff_check.size = Vector2(412.0, 32.0)
	_will_buff_check.add_theme_color_override("font_color", ink)
	_will_buff_check.add_theme_color_override("font_hover_color", ink)
	_will_buff_check.add_theme_color_override("font_pressed_color", ink)
	_will_buff_check.toggled.connect(_on_will_buff_toggled)
	profile_content.add_child(_will_buff_check)
	var profile_back := _make_button(tr("Back"))
	profile_back.name = "ProfileBackButton"
	profile_back.position = Vector2(24.0, 272.0)
	profile_back.size = Vector2(176.0, 44.0)
	profile_back.pressed.connect(func() -> void: _set_page(Page.SETTINGS))
	profile_content.add_child(profile_back)
	center.add_child(_profile_panel)
	_rebuild_profile_options()

	_confirm_panel = _make_panel(tr("Quit game?"), "ConfirmPanel", Vector2(360.0, 180.0))
	_confirm_panel.visible = false
	var confirm_content := _panel_content(_confirm_panel)
	var confirm_yes := _make_button(tr("Yes quit"))
	confirm_yes.name = "ConfirmYesButton"
	var confirm_no := _make_button(tr("Cancel"))
	confirm_no.name = "ConfirmNoButton"
	_place_row(confirm_content, [confirm_yes, confirm_no], Vector2(24.0, 96.0), Vector2(148.0, 44.0), 20.0)
	confirm_yes.pressed.connect(func() -> void: get_tree().quit())
	confirm_no.pressed.connect(func() -> void:
		_confirm_panel.visible = false
		_main_panel.visible = true)
	center.add_child(_confirm_panel)
	_apply_ui_layout()


func _place_column(content: Control, controls: Array[Control], origin: Vector2, size: Vector2, separation: float) -> void:
	var y := origin.y
	for control in controls:
		control.position = Vector2(origin.x, y)
		control.size = size
		content.add_child(control)
		y += size.y + separation


func _place_row(content: Control, controls: Array[Control], origin: Vector2, size: Vector2, separation: float) -> void:
	var x := origin.x
	for control in controls:
		control.position = Vector2(x, origin.y)
		control.size = size
		content.add_child(control)
		x += size.x + separation


func _make_panel(title_text: String, panel_name: String, panel_size: Vector2) -> Panel:
	var panel := Panel.new()
	panel.name = panel_name
	panel.custom_minimum_size = panel_size
	var style := StyleBoxFlat.new()
	style.bg_color = paper
	style.border_color = ink
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel", style)
	var content := Control.new()
	content.name = "Content"
	content.set_anchors_preset(Control.PRESET_FULL_RECT)
	content.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.add_child(content)
	var title := Label.new()
	title.name = "Title"
	title.text = title_text
	title.position = Vector2(24.0, 18.0)
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", ink)
	content.add_child(title)
	return panel


func _panel_content(panel: Control) -> Control:
	return panel.get_node(^"Content") as Control


func _make_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", 18)
	button.add_theme_color_override("font_color", ink)
	button.add_theme_color_override("font_hover_color", ink)
	button.add_theme_color_override("font_pressed_color", ink)
	button.add_theme_color_override("font_focus_color", ink)
	return button


func _make_setting_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", ink)
	return label


func _make_value_label() -> Label:
	var label := Label.new()
	label.custom_minimum_size = Vector2(96.0, 0.0)
	label.add_theme_color_override("font_color", ink)
	return label


func _make_slider_row(slider: HSlider, value_label: Label) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(slider)
	row.add_child(value_label)
	return row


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
	_profile_panel.visible = page == Page.PROFILE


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


func _on_crit_rate_changed(value: float) -> void:
	if _syncing_crit:
		return
	_crit_rate = clampf(value, CRIT_RATE_MIN, CRIT_RATE_MAX)
	_update_crit_text()
	_save_crit()
	_sync_hero_profile()
	crit_changed.emit(_crit_rate, _crit_effect)


func _on_crit_effect_changed(value: float) -> void:
	if _syncing_crit:
		return
	_crit_effect = clampf(value, CRIT_EFFECT_MIN, CRIT_EFFECT_MAX)
	_update_crit_text()
	_save_crit()
	_sync_hero_profile()
	crit_changed.emit(_crit_rate, _crit_effect)


func _sync_crit() -> void:
	_syncing_crit = true
	if _crit_rate_slider != null:
		_crit_rate_slider.value = _crit_rate
	if _crit_effect_slider != null:
		_crit_effect_slider.value = _crit_effect
	_syncing_crit = false
	_update_crit_text()


func _update_crit_text() -> void:
	if _crit_rate_value != null:
		_crit_rate_value.text = "%.0f%%" % (_crit_rate * 100.0)
	if _crit_effect_value != null:
		_crit_effect_value.text = "%.0f%%" % (_crit_effect * 100.0)


func _load_saved_crit() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		_crit_rate = DEFAULT_CRIT_RATE
		_crit_effect = DEFAULT_CRIT_EFFECT
		return
	_crit_rate = _read_crit_value(config, CRIT_RATE_KEY, DEFAULT_CRIT_RATE, CRIT_RATE_MIN, CRIT_RATE_MAX)
	_crit_effect = _read_crit_value(config, CRIT_EFFECT_KEY, DEFAULT_CRIT_EFFECT, CRIT_EFFECT_MIN, CRIT_EFFECT_MAX)


func _read_crit_value(config: ConfigFile, key: String, fallback: float, low: float, high: float) -> float:
	var stored: Variant = config.get_value(SETTINGS_SECTION, key, fallback)
	if not (stored is float or stored is int):
		return fallback
	var value := float(stored)
	if is_nan(value):
		return fallback
	return clampf(value, low, high)


func _save_crit() -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value(SETTINGS_SECTION, CRIT_RATE_KEY, _crit_rate)
	config.set_value(SETTINGS_SECTION, CRIT_EFFECT_KEY, _crit_effect)
	config.save(SETTINGS_PATH)


func _on_hero_selected(index: int) -> void:
	if not _syncing_hero and _player != null:
		var ids := _hero_ids()
		if index >= 0 and index < ids.size():
			_player.switch_hero(ids[index])
	_sync_hero_option()
	_sync_hero_profile()


func _rebuild_locale_options() -> void:
	if _locale_option == null:
		return
	_locale_option.clear()
	for locale in _available_locales():
		_locale_option.add_item(_locale_name(locale), _available_locales().find(locale))
	_sync_locale_option()


func _sync_locale_option() -> void:
	if _locale_option == null:
		return
	var current := TranslationServer.get_locale()
	var index := _available_locales().find(current)
	_locale_option.select(maxi(0, index))


func _on_locale_selected(index: int) -> void:
	var locales := _available_locales()
	if index < 0 or index >= locales.size():
		return
	_i18n().set_locale(locales[index])


func _i18n() -> Node:
	return Engine.get_main_loop().root.get_node_or_null("I18n")


func _available_locales() -> Array[String]:
	var node := _i18n()
	if node != null and node.has_method(&"get_available_locales"):
		return node.get_available_locales()
	return ["en", "zh_CN"]


func _locale_name(locale: String) -> String:
	var node := _i18n()
	if node != null and node.has_method(&"get_locale_name"):
		return node.get_locale_name(locale)
	return locale


func _sync_hero_option() -> void:
	if _hero_option == null:
		return
	_rebuild_hero_options()
	if _player != null:
		_syncing_hero = true
		_hero_option.select(maxi(0, _hero_ids().find(_player.get_hero_id())))
		_syncing_hero = false


func _rebuild_hero_options() -> void:
	if _hero_option == null:
		return
	var selected: int = _hero_option.selected
	_hero_option.clear()
	var ids := _hero_ids()
	for id in ids:
		var hero: HeroDef = _player.get_hero_definition(id) if _player != null else HeroRegistry.definition(id)
		_hero_option.add_item(hero.display_name if hero != null else String(id), ids.find(id))
	if selected >= 0 and selected < _hero_option.item_count:
		_hero_option.select(selected)


func _hero_ids() -> Array[StringName]:
	if _player != null:
		return _player._hero_ids()
	return HeroRegistry.ids()


func _on_profile_style_a_selected(index: int) -> void:
	_profile_style_a = index
	_save_profile()
	_sync_hero_profile()
	profile_changed.emit(_profile_style_a, _profile_style_b)


func _on_profile_style_b_selected(index: int) -> void:
	_profile_style_b = index
	_save_profile()
	_sync_hero_profile()
	profile_changed.emit(_profile_style_a, _profile_style_b)


func _on_will_buff_toggled(pressed: bool) -> void:
	_profile_will_buff = pressed
	_save_profile()
	_sync_hero_profile()


func _rebuild_profile_options() -> void:
	if _profile_option_a == null or _profile_option_b == null:
		return
	_profile_option_a.clear()
	_profile_option_a.add_item(tr("Unflinching Tiger Might"), ProfileStyleA.TIGER)
	_profile_option_a.add_item(tr("Army Vanguard"), ProfileStyleA.ARMY)
	_profile_option_b.clear()
	_profile_option_b.add_item(tr("Endless Battle"), ProfileStyleB.SEA)
	_profile_option_b.add_item(tr("Selfless Fervor"), ProfileStyleB.FOCUS)
	_sync_profile_options()


func _sync_profile_options() -> void:
	if _profile_option_a != null:
		_profile_option_a.select(_profile_style_a)
	if _profile_option_b != null:
		_profile_option_b.select(_profile_style_b)
	if _will_buff_check != null:
		_will_buff_check.button_pressed = _profile_will_buff


func _load_saved_profile() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return
	_profile_style_a = int(config.get_value(SETTINGS_SECTION, PROFILE_STYLE_A_KEY, PROFILE_STYLE_TIGER))
	_profile_style_b = int(config.get_value(SETTINGS_SECTION, PROFILE_STYLE_B_KEY, PROFILE_STYLE_SEA))
	_profile_will_buff = bool(config.get_value(SETTINGS_SECTION, PROFILE_WILL_BUFF_KEY, true))


func _save_profile() -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value(SETTINGS_SECTION, PROFILE_STYLE_A_KEY, _profile_style_a)
	config.set_value(SETTINGS_SECTION, PROFILE_STYLE_B_KEY, _profile_style_b)
	config.set_value(SETTINGS_SECTION, PROFILE_WILL_BUFF_KEY, _profile_will_buff)
	config.save(SETTINGS_PATH)


func profile_style_a() -> int:
	return _profile_style_a


func profile_style_b() -> int:
	return _profile_style_b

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

@tool
class_name Hud
extends Control
## Minimal ink-style HUD: target health, hero identity and resources, skill
## slots, stamina, charge meter, control hints and combat callouts.

const INK := Color(0.11, 0.10, 0.09)
const PAPER := Color(0.96, 0.93, 0.86)
const TARGET_FILL := Color(0.78, 0.14, 0.10)
const PERFECT_COLOR := Color(0.88, 0.62, 0.14)
const CALLBACK_GOLD := Color(0.94, 0.72, 0.20)
const STAMINA_BLUE := Color(0.66, 0.86, 1.0)
const STAMINA_TRACK := Color(0.20, 0.34, 0.48)
const HERO_HEALTH_FILL := Color(0.78, 0.14, 0.10)
var ink := INK
var paper := PAPER
var target_fill := TARGET_FILL
var perfect_color := PERFECT_COLOR
var callback_gold := CALLBACK_GOLD
var stamina_blue := STAMINA_BLUE
var stamina_track := STAMINA_TRACK
var hero_health_fill := HERO_HEALTH_FILL
const DEFAULT_THEME_PATH := "res://resources/ui/ink_theme.tres"
const DEFAULT_UI_LAYOUT_PATH := "res://resources/ui/hud_layout.tres"

@export var ui_theme: UiThemeDef
@export var ui_layout: UiLayout

var _player: Player
var _monster: TrainingMonster
var _hero_health := 0
var _hero_health_max := 1
var _reborn_button: Button
var _snapshot: Dictionary = {}
var _target_name := ""
var _hp := 0
var _hp_max := 1
var _stamina := 0.0
var _stamina_max := 1.0
var _stamina_flash := 0.0
var _legacy_charge_active := false
var _legacy_charge_level := 0
var _legacy_charge_progress := 0.0
var _legacy_charge_title := ""
var _callout_text := ""
var _callout_color := Color.WHITE
var _callout_time := 0.0
var _callout_duration := 1.0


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
	return [NodePath("RebornButton")]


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
	target_fill = t.target_fill
	perfect_color = t.perfect_color
	callback_gold = t.callback_gold
	stamina_blue = t.stamina_blue
	stamina_track = t.stamina_track
	hero_health_fill = t.hero_health_fill


func _ready() -> void:
	_apply_theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reborn_button = Button.new()
	_reborn_button.name = "RebornButton"
	_reborn_button.text = tr("Reborn")
	_reborn_button.visible = false
	_reborn_button.add_theme_font_size_override("font_size", 20)
	_reborn_button.add_theme_color_override("font_color", ink)
	_reborn_button.add_theme_color_override("font_hover_color", ink)
	_reborn_button.add_theme_color_override("font_pressed_color", ink)
	_reborn_button.pressed.connect(_on_reborn_pressed)
	add_child(_reborn_button)
	_apply_ui_layout()


## Wires HUD to gameplay signals; call once after both nodes are ready.
func bind(player: Player, monster: TrainingMonster) -> void:
	_player = player
	player.charge_changed.connect(_on_charge_changed)
	player.stamina_changed.connect(_on_stamina_changed)
	player.dodge_denied.connect(_on_dodge_denied)
	player.perfect_dodge.connect(_on_perfect_dodge)
	player.hit_by_attack.connect(_on_hit_by_attack)
	player.attack_deflected.connect(_on_attack_deflected)
	player.attack_countered.connect(_on_attack_countered)
	player.hero_changed.connect(_on_hero_changed)
	player.health_changed.connect(_on_hero_health_changed)
	player.player_died.connect(_on_player_died)
	player.player_reborn.connect(_on_player_reborn)
	set_monster(monster)
	_hero_health = player.health
	_hero_health_max = Player.MAX_HEALTH
	_stamina = player.get_stamina()
	_stamina_max = Skills.MAX_STAMINA
	_snapshot = player.get_hero_snapshot()
	queue_redraw()


func set_monster(monster: TrainingMonster) -> void:
	if _monster != null and _monster.health_changed.is_connected(_on_health_changed):
		_monster.health_changed.disconnect(_on_health_changed)
	_monster = monster
	if _monster != null:
		_monster.health_changed.connect(_on_health_changed)
		_target_name = _monster.display_name()
		_hp = _monster.health
		_hp_max = _monster.max_health
	queue_redraw()


func get_target_name() -> String:
	return _target_name


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		_sync_ui_layout_editor()
	if _stamina_flash > 0.0:
		_stamina_flash = maxf(0.0, _stamina_flash - delta)
	if _callout_time > 0.0:
		_callout_time = maxf(0.0, _callout_time - delta)
	if _player != null:
		_snapshot = _player.get_hero_snapshot()
	if _reborn_button != null:
		_reborn_button.visible = _player != null and _player.is_dead()
		_reborn_button.position = Vector2((size.x - _reborn_button.size.x) * 0.5, size.y - 72.0)
	queue_redraw()


func _on_health_changed(current: int, maximum: int) -> void:
	_hp = current
	_hp_max = maximum


func _on_hero_health_changed(current: int, maximum: int) -> void:
	_hero_health = current
	_hero_health_max = maximum


func _on_player_died() -> void:
	if _reborn_button != null:
		_reborn_button.visible = true


func _on_player_reborn() -> void:
	if _reborn_button != null:
		_reborn_button.visible = false


func _on_reborn_pressed() -> void:
	if _player != null:
		_player.reborn()


func _on_charge_changed(active: bool, level: int, progress: float, title: String) -> void:
	_legacy_charge_active = active
	_legacy_charge_level = level
	_legacy_charge_progress = progress
	_legacy_charge_title = title


func _on_stamina_changed(current: float, maximum: float) -> void:
	_stamina = current
	_stamina_max = maximum


func _on_dodge_denied() -> void:
	_stamina_flash = 0.35


func _on_perfect_dodge() -> void:
	_show_callout("PERFECT DODGE", perfect_color, 1.05)


func _on_attack_deflected() -> void:
	_show_callout("DEFLECT", callback_gold, 0.95)


func _on_attack_countered() -> void:
	_show_callout("COUNTER", callback_gold, 1.0)


func _on_hit_by_attack() -> void:
	_show_callout("HIT", target_fill, 0.75)


func _on_hero_changed(_id: StringName) -> void:
	if _player != null:
		_snapshot = _player.get_hero_snapshot()
		_legacy_charge_active = false


func _show_callout(text: String, color: Color, duration: float) -> void:
	_callout_text = text
	_callout_color = color
	_callout_time = duration
	_callout_duration = duration


func get_callout() -> String:
	return _callout_text if _callout_time > 0.0 else ""


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var w := size.x
	var h := size.y
	_draw_target(font, w)
	var custom_resources := false
	if _player != null:
		var hero := _player.get_hero()
		if hero != null:
			custom_resources = hero.draw_resource_hud(self, w, h)
	_draw_hero_panel(font, custom_resources)
	_draw_charge(font, w, h)
	_draw_slots(font, w, h)
	_draw_stamina(font, w, h)
	_draw_hero_health(font, w, h)
	_draw_hints(font, h)
	if _callout_time > 0.0:
		_draw_callout(font, w)


func _draw_target(font: Font, w: float) -> void:
	var bar_w := 420.0
	var bar_h := 8.0
	var x := (w - bar_w) * 0.5
	var y := 36.0
	draw_string(font, Vector2(x, y - 10.0), _target_name, HORIZONTAL_ALIGNMENT_CENTER, bar_w, 15, Color(ink, 0.9))
	_draw_bar(Rect2(x, y, bar_w, bar_h), float(_hp) / float(maxi(1, _hp_max)), target_fill, PackedFloat32Array())
	draw_string(
		font, Vector2(x, y + bar_h + 19.0), "%d / %d" % [_hp, _hp_max],
		HORIZONTAL_ALIGNMENT_CENTER, bar_w, 13, Color(ink, 0.72)
	)


func _draw_hero_panel(font: Font, skip_resources: bool) -> void:
	if _snapshot.is_empty():
		return
	var x := 26.0
	var y := 38.0
	var accent: Color = _snapshot.get("accent", perfect_color)
	var hero_name := String(_snapshot.get("name", ""))
	var form := String(_snapshot.get("form", ""))
	var status := String(_snapshot.get("status", ""))

	draw_rect(Rect2(x - 10.0, y - 25.0, 3.0, 24.0), accent, true)
	draw_string(font, Vector2(x, y), hero_name, HORIZONTAL_ALIGNMENT_LEFT, 360.0, 21, accent)
	y += 20.0
	if not form.is_empty():
		draw_string(font, Vector2(x, y), form, HORIZONTAL_ALIGNMENT_LEFT, 360.0, 11, Color(ink, 0.68))
		y += 17.0
	if not status.is_empty():
		draw_string(font, Vector2(x, y), status, HORIZONTAL_ALIGNMENT_LEFT, 420.0, 11, Color(accent.r, accent.g, accent.b, 0.95))
		y += 18.0
	else:
		y += 4.0

	var bar_w := 252.0
	var bars: Array = [] if skip_resources else _snapshot.get("bars", [])
	if bars.is_empty():
		y += 4.0
	for bar_variant in bars:
		if not (bar_variant is Dictionary):
			continue
		var bar: Dictionary = bar_variant
		var color: Color = bar.get("color", accent)
		draw_string(font, Vector2(x, y + 8.0), String(bar.get("label", "")), HORIZONTAL_ALIGNMENT_LEFT, bar_w, 10, Color(ink, 0.62))
		draw_string(font, Vector2(x, y + 8.0), String(bar.get("text", "")), HORIZONTAL_ALIGNMENT_RIGHT, bar_w, 10, Color(ink, 0.62))
		var value := float(bar.get("value", 0.0))
		var maximum := maxf(1.0, float(bar.get("max", 1.0)))
		_draw_bar(Rect2(x, y + 15.0, bar_w, 8.0), value / maximum, color, PackedFloat32Array())
		y += 40.0

	var pips_variant: Variant = _snapshot.get("pips", {})
	if not skip_resources and pips_variant is Dictionary and not (pips_variant as Dictionary).is_empty():
		var pips: Dictionary = pips_variant
		var color: Color = pips.get("color", accent)
		var filled := float(pips.get("filled", 0.0))
		var maximum := int(pips.get("max", 0))
		draw_string(font, Vector2(x, y + 8.0), String(pips.get("label", "")), HORIZONTAL_ALIGNMENT_LEFT, 260.0, 10, Color(ink, 0.62))
		for i in maximum:
			var center := Vector2(x + 13.0 + float(i) * 30.0, y + 26.0)
			draw_circle(center, 11.0, Color(paper, 0.75))
			var amount := clampf(filled - float(i), 0.0, 1.0)
			if amount > 0.0:
				draw_circle(center, 7.4 * sqrt(amount), color)
				draw_circle(center - Vector2(2.0, 2.0), 2.2 * sqrt(amount), Color(paper, 0.35))
			draw_arc(center, 10.5, 0.0, TAU, 28, Color(ink, 0.72), 1.5, true)



func _draw_charge(font: Font, w: float, h: float) -> void:
	var charge := _current_charge()
	if charge.is_empty():
		return
	var bar_w := 320.0
	var bar_h := 10.0
	var x := (w - bar_w) * 0.5
	var y := h - 176.0
	var color: Color = charge.get("color", perfect_color)
	var label := String(charge.get("label", ""))
	var level := int(charge.get("level", -1))
	if level >= 0:
		var suffix := "MAX" if level >= Skills.MAX_CHARGE_LEVEL else "Lv %d" % level
		label = "%s   %s" % [label.to_upper(), suffix]
	else:
		label = label.to_upper()
	draw_string(font, Vector2(x, y - 12.0), label, HORIZONTAL_ALIGNMENT_CENTER, bar_w, 16, color)
	var ticks := PackedFloat32Array()
	var tick_values: Variant = charge.get("ticks", [])
	if tick_values is Array:
		for tick in tick_values:
			ticks.append(float(tick))
	elif tick_values is PackedFloat32Array:
		ticks = tick_values
	_draw_bar(Rect2(x, y, bar_w, bar_h), float(charge.get("progress", 0.0)), color, ticks)


func _current_charge() -> Dictionary:
	var from_snapshot: Variant = _snapshot.get("charge", {})
	if from_snapshot is Dictionary and bool((from_snapshot as Dictionary).get("active", false)):
		return from_snapshot as Dictionary
	if _legacy_charge_active:
		return {
			"active": true,
			"label": _legacy_charge_title,
			"progress": _legacy_charge_progress,
			"color": Skills.level_color(_legacy_charge_level),
			"level": _legacy_charge_level,
			"ticks": _charge_ticks(),
		}
	return {}


func _draw_slots(font: Font, w: float, h: float) -> void:
	var slots_variant: Variant = _snapshot.get("slots", [])
	if not (slots_variant is Array):
		return
	var slots: Array = slots_variant
	if slots.is_empty():
		return
	var slot_w := 104.0
	var slot_h := 54.0
	var gap := 8.0
	var total := float(slots.size()) * slot_w + float(slots.size() - 1) * gap
	var x0 := (w - total) * 0.5
	var y := h - 130.0
	var accent: Color = _snapshot.get("accent", perfect_color)
	for i in slots.size():
		if not (slots[i] is Dictionary):
			continue
		var slot: Dictionary = slots[i]
		var x := x0 + float(i) * (slot_w + gap)
		var state := String(slot.get("state", "ready"))
		var state_color := accent
		var border_color := Color(ink, 0.78)
		match state:
			"cooldown", "disabled":
				state_color = Color(ink, 0.45)
				border_color = Color(ink, 0.40)
			"recast", "active", "charging":
				state_color = accent
				border_color = Color(accent.r, accent.g, accent.b, 0.95)
		draw_rect(Rect2(x, y, slot_w, slot_h), Color(paper, 0.78 if state != "disabled" else 0.42), true)
		draw_rect(Rect2(x, y, slot_w, slot_h), border_color, false, 2.0 if state in ["recast", "active", "charging"] else 1.2)

		var key := String(slot.get("key", ""))
		draw_string(font, Vector2(x + 8.0, y + 19.0), key, HORIZONTAL_ALIGNMENT_LEFT, 28.0, 16, state_color)
		var detail := String(slot.get("detail", ""))
		if not detail.is_empty():
			draw_string(font, Vector2(x + 8.0, y + 19.0), detail, HORIZONTAL_ALIGNMENT_RIGHT, slot_w - 15.0, 8, Color(ink, 0.48))
		var title := String(slot.get("name", ""))
		draw_string(font, Vector2(x + 8.0, y + 35.0), title, HORIZONTAL_ALIGNMENT_LEFT, slot_w - 14.0, 10, Color(ink, 0.78 if state != "disabled" else 0.38))

		var cooldown := float(slot.get("cooldown", 0.0))
		var total_time := maxf(0.001, float(slot.get("total", 1.0)))
		var state_text := state.to_upper()
		if state == "disabled":
			state_text = "NO RESOLVE"
		elif cooldown > 0.01 and state != "recast" and state != "active" and state != "charging":
			state_text = "%.1fs" % cooldown
		draw_string(font, Vector2(x + 8.0, y + 48.0), state_text, HORIZONTAL_ALIGNMENT_LEFT, slot_w - 14.0, 8, state_color)
		if cooldown > 0.01:
			var ratio := clampf(cooldown / total_time, 0.0, 1.0)
			draw_rect(Rect2(x + 1.0, y + slot_h - 4.0, (slot_w - 2.0) * ratio, 3.0), Color(ink, 0.58), true)


func _draw_stamina(_font: Font, w: float, h: float) -> void:
	_draw_stamina_ring(w, h)


func _draw_stamina_ring(w: float, h: float) -> void:
	var center := Vector2(w * 0.373, h * 0.373)
	var radius := clampf(minf(w, h) * 0.030, 16.0, 30.0)
	var thickness := clampf(radius * 0.21, 3.5, 6.0)
	var ratio := clampf(_stamina / maxf(1.0, _stamina_max), 0.0, 1.0)
	var cost := Skills.get_def(Skills.ID_ROLL).stamina_cost
	var low := _stamina_flash > 0.0 or _stamina + 0.0001 < cost
	var fill := target_fill if low else stamina_blue
	var track := Color(0.42, 0.16, 0.14, 0.55) if low else Color(stamina_track, 0.52)
	var glow := Color(1.0, 0.86, 0.82, 0.65) if low else Color(0.88, 0.98, 1.0, 0.64)
	var start := -PI * 0.5
	draw_arc(center, radius, 0.0, TAU, 64, Color(0.06, 0.14, 0.24, 0.28), thickness + 5.0, true)
	draw_arc(center, radius, 0.0, TAU, 64, track, thickness, true)
	draw_arc(center, radius - thickness * 0.9, 0.0, TAU, 48, Color(0.76, 0.90, 1.0, 0.24), 1.4, true)
	if ratio > 0.0:
		var end := start + TAU * ratio
		var segments := maxi(4, int(ceil(64.0 * ratio)))
		draw_arc(center, radius, start, end, segments, fill, thickness, true)
		draw_arc(center, radius + thickness * 0.42, start, end, segments, glow, 1.8, true)
		var marker := center + Vector2(cos(end), sin(end)) * radius
		draw_circle(marker, thickness * 0.30, Color(1.0, 0.97, 0.88, 0.92))


func _draw_hero_health(font: Font, w: float, h: float) -> void:
	var bar_w := 320.0
	var bar_h := 10.0
	var x := (w - bar_w) * 0.5
	var y := h - 54.0
	var ratio := clampf(float(_hero_health) / float(maxi(1, _hero_health_max)), 0.0, 1.0)
	draw_string(font, Vector2(x, y - 13.0), "HERO HEALTH", HORIZONTAL_ALIGNMENT_CENTER, bar_w, 11, Color(ink, 0.70))
	draw_string(font, Vector2(x, y + bar_h + 15.0), "%d / %d" % [_hero_health, _hero_health_max], HORIZONTAL_ALIGNMENT_CENTER, bar_w, 11, Color(ink, 0.62))
	_draw_bar(Rect2(x, y, bar_w, bar_h), ratio, hero_health_fill, PackedFloat32Array())


func _draw_hints(font: Font, h: float) -> void:
	var hints: Variant = _snapshot.get("hints", [])
	if not (hints is Array) or (hints as Array).is_empty():
		return
	var lines: Array = hints
	var y := h - 108.0
	for line_variant in lines:
		draw_string(font, Vector2(24.0, y), String(line_variant), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13, Color(ink, 0.68))
		y += 18.0


func _charge_ticks() -> PackedFloat32Array:
	var ticks := PackedFloat32Array()
	var full := Skills.CHARGE_TIMES[Skills.CHARGE_TIMES.size() - 1]
	for threshold in Skills.CHARGE_TIMES:
		ticks.append(threshold / full)
	return ticks


func _draw_bar(rect: Rect2, ratio: float, fill: Color, ticks: PackedFloat32Array) -> void:
	draw_rect(rect, Color(paper, 0.62), true)
	var clamped := clampf(ratio, 0.0, 1.0)
	if clamped > 0.0:
		draw_rect(Rect2(rect.position, Vector2(rect.size.x * clamped, rect.size.y)), fill, true)
	for tick in ticks:
		var tx := rect.position.x + rect.size.x * tick
		draw_line(Vector2(tx, rect.position.y - 4.0), Vector2(tx, rect.end.y + 4.0), Color(paper, 0.95), 2.0)
	draw_rect(
		Rect2(rect.position - Vector2(2.0, 2.0), rect.size + Vector2(4.0, 4.0)),
		Color(ink, 0.82), false, 1.5
	)


func _draw_callout(font: Font, w: float) -> void:
	var fade := clampf(_callout_time / 0.25, 0.0, 1.0)
	var age := _callout_duration - _callout_time
	var pop := clampf(age / 0.12, 0.0, 1.0)
	var font_size := int(round(lerpf(36.0, 28.0, pop)))
	var width := 600.0
	var x := (w - width) * 0.5
	var baseline := 148.0
	var outline := Color(ink, 0.92 * fade)
	var fill := Color(_callout_color.r, _callout_color.g, _callout_color.b, fade)
	var offsets := [
		Vector2(-2.5, -2.5), Vector2(2.5, -2.5), Vector2(-2.5, 2.5), Vector2(2.5, 2.5),
		Vector2(0.0, -3.0), Vector2(0.0, 3.0), Vector2(-3.0, 0.0), Vector2(3.0, 0.0),
	]
	for offset in offsets:
		draw_string(font, Vector2(x, baseline) + offset, _callout_text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, outline)
	draw_string(font, Vector2(x, baseline), _callout_text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, fill)

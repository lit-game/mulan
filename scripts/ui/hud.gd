class_name Hud
extends Control
## Minimal in-game HUD: target health, charge meter while charging, and the
## control legend. Everything is drawn directly to keep the ink style crisp.

const INK := Color(0.11, 0.10, 0.09)
const PAPER := Color(0.96, 0.93, 0.86)
const TARGET_FILL := Color(0.78, 0.14, 0.10)
const PERFECT_COLOR := Color(0.88, 0.62, 0.14)
const CALLBACK_GOLD := Color(0.94, 0.72, 0.20)
const STAMINA_BLUE := Color(0.66, 0.86, 1.0)
const STAMINA_TRACK := Color(0.20, 0.34, 0.48)

var _hint_lines: Array[String] = []
var _target_name := ""
var _hp := 0
var _hp_max := 1
var _charge_active := false
var _charge_level := 0
var _charge_progress := 0.0
var _charge_title := ""
var _stamina := 0.0
var _stamina_max := 1.0
var _stamina_flash := 0.0
var _callout_text := ""
var _callout_color := Color.WHITE
var _callout_time := 0.0
var _callout_duration := 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dodge_cost := int(Skills.get_def(Skills.ID_ROLL).stamina_cost)
	_hint_lines = [
		"WASD move  |  Mouse orbit  |  Wheel zoom  |  Esc free cursor",
		"LMB: tap Overhead  |  hold Charged  |  recovery: Strong -> True",
		"Space: Jump (double)  |  charging: Tackle  |  LSHIFT: Crouch",
		"LCTRL / RMB: Dodge (%d stamina)  |  Roll through a hit: PERFECT DODGE" % dodge_cost,
	]


## Wires HUD to gameplay signals; call once after both nodes are ready.
func bind(player: Player, monster: TrainingMonster) -> void:
	player.charge_changed.connect(_on_charge_changed)
	player.stamina_changed.connect(_on_stamina_changed)
	player.dodge_denied.connect(_on_dodge_denied)
	player.perfect_dodge.connect(_on_perfect_dodge)
	player.hit_by_attack.connect(_on_hit_by_attack)
	monster.health_changed.connect(_on_health_changed)
	_target_name = TrainingMonster.DISPLAY_NAME
	_hp = monster.health
	_hp_max = monster.max_health
	_stamina = player.get_stamina()
	_stamina_max = Skills.MAX_STAMINA
	queue_redraw()


func _process(delta: float) -> void:
	var needs_redraw := false
	if _stamina_flash > 0.0:
		_stamina_flash = maxf(0.0, _stamina_flash - delta)
		needs_redraw = true
	if _callout_time > 0.0:
		_callout_time = maxf(0.0, _callout_time - delta)
		needs_redraw = true
	if needs_redraw:
		queue_redraw()


func _on_health_changed(current: int, maximum: int) -> void:
	_hp = current
	_hp_max = maximum
	queue_redraw()


func _on_charge_changed(active: bool, level: int, progress: float, title: String) -> void:
	_charge_active = active
	_charge_level = level
	_charge_progress = progress
	_charge_title = title
	queue_redraw()


func _on_stamina_changed(current: float, maximum: float) -> void:
	_stamina = current
	_stamina_max = maximum
	queue_redraw()


func _on_dodge_denied() -> void:
	_stamina_flash = 0.35
	queue_redraw()


func _on_perfect_dodge() -> void:
	_show_callout("PERFECT DODGE", PERFECT_COLOR, 1.05)


func _on_hit_by_attack() -> void:
	_show_callout("HIT", TARGET_FILL, 0.75)


func _show_callout(text: String, color: Color, duration: float) -> void:
	_callout_text = text
	_callout_color = color
	_callout_time = duration
	_callout_duration = duration
	queue_redraw()


func get_callout() -> String:
	return _callout_text if _callout_time > 0.0 else ""


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var w := size.x
	var h := size.y
	_draw_target(font, w)
	_draw_stamina(font, w, h)
	if _charge_active:
		_draw_charge(font, w, h)
	_draw_hints(font, h)
	if _callout_time > 0.0:
		_draw_callout(font, w)


func _draw_target(font: Font, w: float) -> void:
	var bar_w := 420.0
	var bar_h := 8.0
	var x := (w - bar_w) * 0.5
	var y := 36.0
	draw_string(font, Vector2(x, y - 10.0), _target_name, HORIZONTAL_ALIGNMENT_CENTER, bar_w, 15, Color(INK, 0.9))
	_draw_bar(Rect2(x, y, bar_w, bar_h), float(_hp) / float(maxi(1, _hp_max)), TARGET_FILL, PackedFloat32Array())
	draw_string(
		font, Vector2(x, y + bar_h + 19.0), "%d / %d" % [_hp, _hp_max],
		HORIZONTAL_ALIGNMENT_CENTER, bar_w, 13, Color(INK, 0.72)
	)


func _draw_charge(font: Font, w: float, h: float) -> void:
	var bar_w := 300.0
	var bar_h := 9.0
	var x := (w - bar_w) * 0.5
	var y := h - 116.0
	var color := Skills.level_color(_charge_level)
	var suffix := "MAX" if _charge_level >= Skills.MAX_CHARGE_LEVEL else "Lv %d" % _charge_level
	var label := "%s   %s" % [_charge_title.to_upper(), suffix]
	draw_string(font, Vector2(x, y - 12.0), label, HORIZONTAL_ALIGNMENT_CENTER, bar_w, 17, color)
	_draw_bar(Rect2(x, y, bar_w, bar_h), _charge_progress, color, _charge_ticks())


func _draw_stamina(_font: Font, w: float, h: float) -> void:
	_draw_stamina_ring(w, h)


func _draw_stamina_ring(w: float, h: float) -> void:
	var center := Vector2(w * 0.373, h * 0.373)
	var radius := clampf(minf(w, h) * 0.030, 16.0, 30.0)
	var thickness := clampf(radius * 0.21, 3.5, 6.0)
	var ratio := clampf(_stamina / maxf(1.0, _stamina_max), 0.0, 1.0)
	var cost := Skills.get_def(Skills.ID_ROLL).stamina_cost
	var low := _stamina_flash > 0.0 or _stamina + 0.0001 < cost
	var fill := TARGET_FILL if low else STAMINA_BLUE
	var track := Color(0.42, 0.16, 0.14, 0.55) if low else Color(STAMINA_TRACK, 0.52)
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


func _charge_ticks() -> PackedFloat32Array:
	var ticks := PackedFloat32Array()
	var full := Skills.CHARGE_TIMES[Skills.CHARGE_TIMES.size() - 1]
	for threshold in Skills.CHARGE_TIMES:
		ticks.append(threshold / full)
	return ticks


func _draw_bar(rect: Rect2, ratio: float, fill: Color, ticks: PackedFloat32Array) -> void:
	draw_rect(rect, Color(PAPER, 0.62), true)
	var clamped := clampf(ratio, 0.0, 1.0)
	if clamped > 0.0:
		draw_rect(Rect2(rect.position, Vector2(rect.size.x * clamped, rect.size.y)), fill, true)
	for tick in ticks:
		var tx := rect.position.x + rect.size.x * tick
		draw_line(Vector2(tx, rect.position.y - 4.0), Vector2(tx, rect.end.y + 4.0), Color(PAPER, 0.95), 2.0)
	draw_rect(
		Rect2(rect.position - Vector2(2.0, 2.0), rect.size + Vector2(4.0, 4.0)),
		Color(INK, 0.82), false, 1.5
	)


func _draw_callout(font: Font, w: float) -> void:
	var fade := clampf(_callout_time / 0.25, 0.0, 1.0)
	var age := _callout_duration - _callout_time
	var pop := clampf(age / 0.12, 0.0, 1.0)
	var font_size := int(round(lerpf(36.0, 28.0, pop)))
	var width := 600.0
	var x := (w - width) * 0.5
	var baseline := 148.0
	var outline := Color(INK, 0.92 * fade)
	var fill := Color(_callout_color.r, _callout_color.g, _callout_color.b, fade)
	var offsets := [
		Vector2(-2.5, -2.5), Vector2(2.5, -2.5), Vector2(-2.5, 2.5), Vector2(2.5, 2.5),
		Vector2(0.0, -3.0), Vector2(0.0, 3.0), Vector2(-3.0, 0.0), Vector2(3.0, 0.0),
	]
	for offset in offsets:
		draw_string(font, Vector2(x, baseline) + offset, _callout_text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, outline)
	draw_string(font, Vector2(x, baseline), _callout_text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, fill)


func _draw_hints(font: Font, h: float) -> void:
	var y := h - 92.0
	for line in _hint_lines:
		draw_string(font, Vector2(24.0, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14, Color(INK, 0.68))
		y += 20.0

class_name Hud
extends Control
## Minimal in-game HUD: target health, charge meter while charging, and the
## control legend. Everything is drawn directly to keep the ink style crisp.

const INK := Color(0.11, 0.10, 0.09)
const PAPER := Color(0.96, 0.93, 0.86)
const TARGET_FILL := Color(0.78, 0.14, 0.10)

const HINT_LINES: Array[String] = [
	"WASD move  |  Mouse orbit  |  Wheel zoom  |  Esc free cursor",
	"LMB tap: Overhead Slash  |  hold: Charged Slash",
	"LMB during recovery: Strong Charge -> True Charge",
	"Space: Roll  |  Space while charging: Tackle",
]

var _target_name := ""
var _hp := 0
var _hp_max := 1
var _charge_active := false
var _charge_level := 0
var _charge_progress := 0.0
var _charge_title := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Wires HUD to gameplay signals; call once after both nodes are ready.
func bind(player: Player, monster: TrainingMonster) -> void:
	player.charge_changed.connect(_on_charge_changed)
	monster.health_changed.connect(_on_health_changed)
	_target_name = TrainingMonster.DISPLAY_NAME
	_hp = monster.health
	_hp_max = monster.max_health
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


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var w := size.x
	var h := size.y
	_draw_target(font, w)
	if _charge_active:
		_draw_charge(font, w, h)
	_draw_hints(font, h)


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


func _draw_hints(font: Font, h: float) -> void:
	var y := h - 92.0
	for line in HINT_LINES:
		draw_string(font, Vector2(24.0, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14, Color(INK, 0.68))
		y += 20.0

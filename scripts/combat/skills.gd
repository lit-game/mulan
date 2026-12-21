class_name Skills
extends RefCounted
## Great sword moveset design.
##
## Single source of truth for every move's timing, damage, hit shape and feel
## values. Player logic, rig posing and UI feedback read from this module; no
## other file should hardcode great sword numbers.

enum Kind { ATTACK, TACKLE, ROLL }

const ID_OVERHEAD := &"overhead_slash"
const ID_CHARGED := &"charged_slash"
const ID_STRONG := &"strong_charged_slash"
const ID_TRUE := &"true_charged_slash"
const ID_TACKLE := &"tackle"
const ID_ROLL := &"roll"

## Attack pressed and released within this window is a tap (Overhead Slash).
const TAP_TIME := 0.16
## Holding attack past these thresholds raises the charge level to 1, 2, 3.
const CHARGE_TIMES: Array[float] = [0.70, 1.30, 1.95]
const MAX_CHARGE_LEVEL := 3
## Fraction of run speed kept while charging.
const CHARGE_MOVE_SCALE := 0.35

## Dodge stamina budget and recovery. Each dodge spends Def.stamina_cost.
const MAX_STAMINA := 100.0
const STAMINA_REGEN_DELAY := 0.65
const STAMINA_REGEN_RATE := 22.0

## Shared palette per charge level (0 = uncharged .. 3 = max).
static var LEVEL_COLORS := PackedColorArray([
	Color(0.16, 0.145, 0.13),
	Color(0.80, 0.58, 0.14),
	Color(0.92, 0.42, 0.10),
	Color(0.80, 0.10, 0.08),
])


class Def:
	var id: StringName
	var display_name: String
	var kind: Kind = Kind.ATTACK
	var anim: StringName
	var damage: Array[int] = []
	var windup := 0.0
	var duration := 0.0
	var chain_from := -1.0
	var chain_to := &""
	var roll_from := -1.0
	var lunge_distance := 0.0
	var lunge_time := 0.0
	var stamina_cost := 0.0
	var hit_range := 0.0
	var hit_arc := 0.0
	var shake := 0.0
	var hit_stop := 0.0
	var iframe_start := 0.0
	var iframe_end := 0.0

	static func from_asset(asset: MoveDef) -> Def:
		var d := Def.new()
		d.id = asset.id
		d.display_name = asset.display_name
		d.kind = asset.kind
		d.anim = asset.anim
		var levels: Array[int] = []
		for value in asset.damage_levels:
			levels.append(int(value))
		d.damage = levels
		d.windup = asset.windup
		d.duration = asset.duration
		d.chain_from = asset.chain_from
		d.chain_to = asset.chain_to
		d.roll_from = asset.roll_from
		d.lunge_distance = asset.lunge_distance
		d.lunge_time = asset.lunge_time
		d.stamina_cost = asset.stamina_cost
		d.hit_range = asset.hit_range
		d.hit_arc = asset.hit_arc
		d.shake = asset.shake
		d.hit_stop = asset.hit_stop
		d.iframe_start = asset.iframe_from
		d.iframe_end = asset.iframe_to
		return d

	func damage_at(level: int) -> int:
		if damage.is_empty():
			return 0
		return damage[clampi(level, 0, damage.size() - 1)]

	func can_chain() -> bool:
		return chain_to != &"" and chain_from >= 0.0

	func can_roll_from(t: float) -> bool:
		return roll_from >= 0.0 and t >= roll_from

	func invulnerable_at(t: float) -> bool:
		return iframe_end > iframe_start and t >= iframe_start and t <= iframe_end

	## Rig pose name. Charge skills reuse their windup pose while charging.
	func pose(t: float) -> StringName:
		if kind != Kind.ATTACK:
			return anim
		return StringName(String(anim) + ("_strike" if t >= windup else "_windup"))


const MOVE_DIR := "res://resources/moves/swordsman"
const MOVE_IDS: Array[StringName] = [ID_OVERHEAD, ID_CHARGED, ID_STRONG, ID_TRUE, ID_TACKLE, ID_ROLL]

static var _defs: Dictionary = _load_defs()


static func _load_defs() -> Dictionary:
	for id in MOVE_IDS:
		if not ResourceLoader.exists("%s/%s.tres" % [MOVE_DIR, String(id)]):
			return _legacy_defs()
	var defs: Dictionary = {}
	for id in MOVE_IDS:
		defs[id] = Def.from_asset(load("%s/%s.tres" % [MOVE_DIR, String(id)]) as MoveDef)
	return defs


static func _asset_path(id: StringName) -> String:
	return "%s/%s.tres" % [MOVE_DIR, String(id)]


static func get_def(id: StringName) -> Def:
	if not _defs.has(id):
		_defs = _legacy_defs()
	assert(_defs.has(id), "Unknown skill id: %s" % id)
	return _defs[id]


static func all_defs() -> Array:
	return _defs.values()


static func _legacy_defs() -> Dictionary:
	var list: Array[Def] = [
		_def(ID_OVERHEAD, "Overhead Slash", Kind.ATTACK, &"overhead", [26], 0.19, 0.44, {
			"lunge_distance": 1.0, "lunge_time": 0.19,
			"hit_range": 2.5, "hit_arc": 65.0,
			"chain_from": 0.30, "chain_to": ID_STRONG, "roll_from": 0.32,
			"shake": 0.12, "hit_stop": 0.025,
		}),
		_def(ID_CHARGED, "Charged Slash", Kind.ATTACK, &"charged", [45, 56, 74, 102], 0.24, 0.58, {
			"lunge_distance": 1.2, "lunge_time": 0.24,
			"hit_range": 2.7, "hit_arc": 75.0,
			"chain_from": 0.36, "chain_to": ID_STRONG, "roll_from": 0.38,
			"shake": 0.25, "hit_stop": 0.04,
		}),
		_def(ID_STRONG, "Strong Charged Slash", Kind.ATTACK, &"strong", [72, 88, 112, 150], 0.28, 0.66, {
			"lunge_distance": 1.35, "lunge_time": 0.28,
			"hit_range": 2.8, "hit_arc": 75.0,
			"chain_from": 0.40, "chain_to": ID_TRUE, "roll_from": 0.42,
			"shake": 0.35, "hit_stop": 0.055,
		}),
		_def(ID_TRUE, "True Charged Slash", Kind.ATTACK, &"true", [115, 145, 195, 270], 0.38, 0.78, {
			"lunge_distance": 1.7, "lunge_time": 0.38,
			"hit_range": 3.0, "hit_arc": 85.0,
			"roll_from": 0.50,
			"shake": 0.65, "hit_stop": 0.09,
		}),
		_def(ID_TACKLE, "Tackle", Kind.TACKLE, &"tackle", [18], 0.12, 0.30, {
			"lunge_distance": 2.1, "lunge_time": 0.22,
			"hit_range": 1.7, "hit_arc": 120.0,
			"shake": 0.12, "hit_stop": 0.02,
		}),
		_def(ID_ROLL, "Roll", Kind.ROLL, &"roll", [], 0.0, 0.48, {
			"lunge_distance": 3.3, "lunge_time": 0.48,
			"stamina_cost": 25.0,
			"iframe_start": 0.0, "iframe_end": 0.48,
		}),
	]
	var defs: Dictionary = {}
	for d in list:
		defs[d.id] = d
	return defs


static func _def(
	id: StringName, display_name: String, kind: Kind, anim: StringName,
	damage: Array[int], windup: float, duration: float, tuning: Dictionary = {}
) -> Def:
	var d := Def.new()
	d.id = id
	d.display_name = display_name
	d.kind = kind
	d.anim = anim
	d.damage = damage
	d.windup = windup
	d.duration = duration
	for key in tuning:
		d.set(key, tuning[key])
	return d


## Charge level reached after holding attack for [param elapsed] seconds.
static func charge_level(elapsed: float) -> int:
	var level := 0
	for threshold in CHARGE_TIMES:
		if elapsed >= threshold:
			level += 1
	return level


## 0..1 progress over the full charge, for UI bars and glow.
static func charge_progress(elapsed: float) -> float:
	return clampf(elapsed / CHARGE_TIMES[CHARGE_TIMES.size() - 1], 0.0, 1.0)


## Tackle guarantees at least the next charge level, never lowers progress.
static func effective_level(raw_level: int, floor_level: int) -> int:
	return clampi(maxi(raw_level, floor_level), 0, MAX_CHARGE_LEVEL)


static func level_color(level: int) -> Color:
	return LEVEL_COLORS[clampi(level, 0, LEVEL_COLORS.size() - 1)]

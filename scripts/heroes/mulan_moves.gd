class_name MulanMoves
extends RefCounted
## Single source of truth for Hua Mulan's moveset.
##
## All timings, damage, hit shapes, resource rules and cooldowns live here so
## the hero state machine, rig and HUD stay free of hardcoded numbers.

enum DamageType { NORMAL, FLOW, ULTIMATE }
enum Form { LIGHT, HEAVY }

const MAX_RESOLVE := 1000.0
const MAX_PETALS := 4.0
const RESOLVE_ON_BASIC_HIT := 25
const RESOLVE_ON_SKILL_HIT := 125
const RESOLVE_ON_LIGHT_T := MAX_RESOLVE
const RESOLVE_PER_HEAVY_E_SLASH := 250.0
const RESOLVE_ON_DEFLECT := 500.0
const PETALS_ON_DEFLECT := 2.0
const RESOLVE_ON_HEAVY_R := RESOLVE_ON_DEFLECT
const PETALS_PER_HEAVY_E_SLASH := 0.5
const HEAVY_OBSERVE_Q_FULL := 3.3
const HEAVY_Q_RUSH_TIME := 0.30
const HEAVY_Q_SLASH_TIME := 0.78
const HEAVY_Q_SLASH_DEFLECT_TIME := 0.34
const R_DEFLECT_TIME := 0.24
const AIR_R_FLOAT_TIME := 0.32
const AIR_R_DEFLECT_TIME := R_DEFLECT_TIME * 1.25
const AIR_R_HIT_TIME := 0.10
const DAMAGE_REDUCTION := 0.5

const CHARGE_HOLD := 0.22
const LIGHT_Q_RECAST_WINDOW := 2.5
## the windmill spin duration:
const LIGHT_Q2_RELEASE_TIME := 0.5
const LIGHT_Q_COOLDOWN := 5.0
const LIGHT_E_COOLDOWN := 7.0
const LIGHT_R_COOLDOWN := 1.0
const HEAVY_R_COOLDOWN := 1.0
const T_COOLDOWN := 40.0

const LIGHT_BASIC_LUNGE_DISTANCE: Array[float] = [0.5, 0.5, 0.5, 0.55, 0.9]
const LIGHT_BASIC_LUNGE_TIME: Array[float] = [0.10, 0.10, 0.10, 0.11, 0.15]
const LIGHT_CHARGED_LUNGE_DISTANCE := 1.0
const LIGHT_CHARGED_LUNGE_TIME := 0.30
const LIGHT_COUNTER_LUNGE_DISTANCE := 1.2
const LIGHT_COUNTER_LUNGE_TIME := 0.20
const LIGHT_Q1_LUNGE_DISTANCE := 2.0
const LIGHT_Q1_LUNGE_TIME := 0.30
const LIGHT_Q2_HIT_FRACTIONS: Array[float] = [3.0 / 14.0, 5.0 / 14.0, 0.5, 2.0 / 3.0]
const LIGHT_Q2_ROLL_FRACTION := 2.0 / 7.0
const LIGHT_Q2_LUNGE_FRACTION := 5.0 / 12.0
const LIGHT_Q2_ROLL_FROM := LIGHT_Q2_RELEASE_TIME * LIGHT_Q2_ROLL_FRACTION
const LIGHT_Q2_LUNGE_DISTANCE := 1.8
const LIGHT_Q2_LUNGE_TIME := LIGHT_Q2_RELEASE_TIME * LIGHT_Q2_LUNGE_FRACTION
const LIGHT_Q2_WINDMILL_TURNS := 2.0
const LIGHT_Q2_WINDMILL_DIRECTION := -1.0
const LIGHT_RECAST_LUNGE_DISTANCE := 0.5
const LIGHT_RECAST_LUNGE_TIME := 0.10
const LIGHT_R_LUNGE_DISTANCE := 0.8
const LIGHT_R_LUNGE_TIME := 0.15

const HEAVY_BASIC_LUNGE_DISTANCE: Array[float] = [0.7, 0.7, 0.75, 1.0]
const HEAVY_BASIC_LUNGE_TIME: Array[float] = [0.14, 0.14, 0.15, 0.20]
const HEAVY_CHARGED_LUNGE_DISTANCE := 2.6
const HEAVY_CHARGED_LUNGE_TIME := 0.28
const HEAVY_CHARGED_FOLLOW_LUNGE_DISTANCE := 6.2
const HEAVY_CHARGED_FOLLOW_LUNGE_TIME := 0.27
const HEAVY_COUNTER_LUNGE_DISTANCE := 2.2
const HEAVY_COUNTER_LUNGE_TIME := 0.30
const HEAVY_Q_RUSH_LUNGE_FRACTION := 0.28 / 0.30
const HEAVY_Q_RUSH_LUNGE_TIME := HEAVY_Q_RUSH_TIME * HEAVY_Q_RUSH_LUNGE_FRACTION
const HEAVY_Q_RUSH_DISTANCE := 1.6
const HEAVY_Q_SLASH_LUNGE_FRACTION := 0.15 / 0.78
const HEAVY_Q_SLASH_LUNGE_TIME := HEAVY_Q_SLASH_TIME * HEAVY_Q_SLASH_LUNGE_FRACTION
const HEAVY_Q_SLASH_LUNGE_DISTANCE := 0.6
const HEAVY_Q_LOCK_RANGE := 12.0
const HEAVY_Q_PURSUIT_AHEAD_OFFSET := 2.5
const HEAVY_Q_PURSUIT_SCATTER_RADIUS := 0.55
const HEAVY_Q_PURSUIT_FIRST_DELAY := 0.08
const HEAVY_Q_PURSUIT_DELAY_STEP := 0.09
const HEAVY_Q_PURSUIT_IMPACT_DELAY := 0.18
const HEAVY_Q_PURSUIT_DAMAGE := 46
const HEAVY_Q_PURSUIT_HIT_BLEND := 0.25
const GUARDIAN_LUNGE_DISTANCE := 1.2
const GUARDIAN_LUNGE_TIME := 0.30
const GUARDIAN_KNOCKBACK := 1.0

const LE_THROW_SPEED := 22.0
const LE_RANGE := 8.5
const LE_THROW_OFFSET := 0.65
const LE_THROW_HEIGHT := 1.15
const LE_LIFETIME := 6.0
const LE_TICK := 0.5
const LE_HIT_RADIUS := 0.95
const LE_INITIAL_DAMAGE := 20
const LE_TICK_DAMAGE := 12
const LE_ORBIT_RADIUS := 0.95
const LE_ORBIT_HEIGHT := 1.25
const LE_ORBIT_BOB := 0.12
const LE_BLINK_MAX := LE_RANGE + 3.5
const LE_BLINK_PROBE_HEIGHT := 0.06
const LE_THROW_RELEASE_TIME := 0.10
const LE_RECAST_LUNGE_DISTANCE := 0.5
const LE_RECAST_LUNGE_TIME := 0.10

## Heavy E Rapid Bloom repeats one step-slash cycle (up to four times).
## FIRST_HIT: slash hit lands inside each cycle.
## STEP_TIME: forward step ends; slash starts and spends 250 Resolve.
## SLASH_END: slash phase ends HEAVY_E_SLASH_TIME after STEP_TIME; buffered input is processed or the next cycle follows.
## CYCLE_TIME: one full step + HEAVY_E_SLASH_TIME + 0.05s recovery window before the next cycle begins.
const HEAVY_E_FIRST_HIT := 0.17
const HEAVY_E_STEP_TIME := 0.13
const HEAVY_E_SLASH_TIME := 0.80
const HEAVY_E_RECOVERY := 0.05
const HEAVY_E_SLASH_END := HEAVY_E_STEP_TIME + HEAVY_E_SLASH_TIME
const HEAVY_E_CYCLE_TIME := HEAVY_E_SLASH_END + HEAVY_E_RECOVERY
const HEAVY_E_STEP_DISTANCE := 0.75
const HEAVY_E_STEP_SPEED := HEAVY_E_STEP_DISTANCE / HEAVY_E_STEP_TIME
const HEAVY_E_MAX_SLASHES := int(MAX_RESOLVE / RESOLVE_PER_HEAVY_E_SLASH)
## Turn rate applied while reading move input in the post-slash recovery gap.
const HEAVY_E_TURN_SPEED := 40.0

const LIGHT_COUNTER_TIME := 0.50
const GUARDIAN_TIME := 1.24
const GUARDIAN_IFRAME_TIME := 1.12

const ID_L1 := &"light_1"
const ID_L2 := &"light_2"
const ID_L3 := &"light_3"
const ID_L4 := &"light_4"
const ID_L5 := &"light_5"
const ID_LCHARGED := &"light_charged"
const ID_LCOUNTER := &"light_counter"
const ID_LQ1 := &"light_q1"
const ID_LQ2 := &"light_q2"
const ID_LETHROW := &"light_e_throw"
const ID_LERECAST := &"light_e_recast"
const ID_LR_SWITCH := &"light_r_switch"
const ID_AIR_R := &"air_r"
const ID_AIRBORNE_R := ID_AIR_R

const ID_H1 := &"heavy_1"
const ID_H2 := &"heavy_2"
const ID_H3 := &"heavy_3"
const ID_H4 := &"heavy_4"
const ID_HCHARGED := &"heavy_charged"
const ID_HCHARGED_FOLLOW := &"heavy_charged_follow"
const ID_HCOUNTER := &"heavy_counter"
const ID_HQ_RUSH := &"heavy_q_rush"
const ID_HQ_SLASH := &"heavy_q_slash"
const ID_HQ_PURSUIT := &"heavy_q_pursuit"
const ID_HE_RAPID := &"heavy_e_rapid"
const ID_HR_SWITCH := &"heavy_r_switch"
const ID_T_GUARDIAN := &"guardian_blade"

const BASIC_LIGHT_CHAIN: Array[StringName] = [ID_L1, ID_L2, ID_L3, ID_L4, ID_L5]
const BASIC_HEAVY_CHAIN: Array[StringName] = [ID_H1, ID_H2, ID_H3, ID_H4]


class Def:
	extends RefCounted

	var id: StringName = &""
	var display_name: String = ""
	var form: int = Form.LIGHT
	var anim: StringName = &"idle_light"
	var damage_type: int = DamageType.NORMAL
	var damage: int = 0
	var hit_times: Array = []
	var hit_range: float = 0.0
	var hit_arc: float = 360.0
	var duration: float = 0.0
	var windup: float = 0.0
	var roll_from: float = -1.0
	var chain_from: float = -1.0
	var chain_to: StringName = &""
	var lunge_distance: float = 0.0
	var lunge_time: float = 0.0
	var vertical_impulse: float = 0.0
	var knockback: float = 0.0
	var hover_from: float = -1.0
	var hover_to: float = -1.0
	var hover_min_vy: float = 0.0
	var shake: float = 0.0
	var hit_stop: float = 0.0
	var resolve_gain: int = 0
	var petals_per_hit: float = 0.0
	var spawn_at: float = -1.0
	var iframe_from: float = -1.0
	var iframe_to: float = -1.0
	var defense_from: float = -1.0
	var defense_to: float = -1.0
	var defense_kind: int = Hero.Defense.NONE
	var super_armor: bool = false
	var reduction: float = 0.0
	var reduction_from: float = -1.0
	var reduction_to: float = -1.0

	static func from_asset(asset: MoveDef) -> Def:
		var d := Def.new()
		d.id = asset.id
		d.display_name = asset.display_name
		d.form = asset.form
		d.anim = asset.anim
		d.damage_type = asset.damage_type
		d.damage = asset.damage
		var times: Array = []
		for t in asset.hit_times:
			times.append(float(t))
		d.hit_times = times
		d.hit_range = asset.hit_range
		d.hit_arc = asset.hit_arc
		d.duration = asset.duration
		d.windup = asset.windup
		d.roll_from = asset.roll_from
		d.chain_from = asset.chain_from
		d.chain_to = asset.chain_to
		d.lunge_distance = asset.lunge_distance
		d.lunge_time = asset.lunge_time
		d.vertical_impulse = asset.vertical_impulse
		d.knockback = asset.knockback
		d.hover_from = asset.hover_from
		d.hover_to = asset.hover_to
		d.hover_min_vy = asset.hover_min_vy
		d.shake = asset.shake
		d.hit_stop = asset.hit_stop
		d.resolve_gain = asset.resolve_gain
		d.petals_per_hit = asset.petals_per_hit
		d.spawn_at = asset.spawn_at
		d.iframe_from = asset.iframe_from
		d.iframe_to = asset.iframe_to
		d.defense_from = asset.defense_from
		d.defense_to = asset.defense_to
		d.defense_kind = asset.defense_kind
		d.super_armor = asset.super_armor
		d.reduction = asset.reduction
		d.reduction_from = asset.reduction_from
		d.reduction_to = asset.reduction_to
		return d

	func copy() -> Def:
		var d := Def.new()
		for prop in get_property_list():
			if (prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0:
				var value: Variant = get(prop.name)
				if value is Array:
					value = value.duplicate()
				d.set(prop.name, value)
		return d

	func can_roll_from(t: float) -> bool:
		return roll_from >= 0.0 and t >= roll_from

	func can_chain() -> bool:
		return chain_to != &"" and chain_from >= 0.0

	func first_hit_time() -> float:
		return float(hit_times[0]) if not hit_times.is_empty() else windup

	func invulnerable_at(t: float) -> bool:
		return iframe_to > iframe_from and t >= iframe_from and t <= iframe_to

	func defense_at(t: float) -> int:
		if defense_kind != Hero.Defense.NONE and defense_to > defense_from and t >= defense_from and t <= defense_to:
			return defense_kind
		return Hero.Defense.NONE

	func reduction_at(t: float) -> float:
		if reduction > 0.0 and reduction_to > reduction_from and t >= reduction_from and t <= reduction_to:
			return reduction
		return 0.0


const MOVE_DIR := "res://resources/moves/mulan"
const MOVE_IDS: Array[StringName] = [
	ID_L1, ID_L2, ID_L3, ID_L4, ID_L5, ID_LCHARGED, ID_LCOUNTER, ID_LQ1, ID_LQ2,
	ID_LETHROW, ID_LERECAST, ID_LR_SWITCH, ID_AIR_R,
	ID_H1, ID_H2, ID_H3, ID_H4, ID_HCHARGED, ID_HCHARGED_FOLLOW, ID_HCOUNTER,
	ID_HQ_RUSH, ID_HQ_SLASH, ID_HQ_PURSUIT, ID_HE_RAPID, ID_HR_SWITCH, ID_T_GUARDIAN,
]

static var _defs: Dictionary = _load_defs()


static func _load_defs() -> Dictionary:
	for id in MOVE_IDS:
		var path := "%s/%s.tres" % [MOVE_DIR, String(id)]
		if not ResourceLoader.exists(path):
			return _legacy_defs()
		var asset: Variant = load(path)
		if not (asset is MoveDef):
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
	assert(_defs.has(id), "Unknown Mulan move: %s" % id)
	return _defs[id]


static func all_defs() -> Array:
	return _defs.values()


static func is_light_basic(id: StringName) -> bool:
	return BASIC_LIGHT_CHAIN.has(id)


static func is_heavy_basic(id: StringName) -> bool:
	return BASIC_HEAVY_CHAIN.has(id)


static func basic_chain(form: int) -> Array[StringName]:
	return BASIC_HEAVY_CHAIN if form == Form.HEAVY else BASIC_LIGHT_CHAIN


static func damage_type_name(damage_type: int) -> String:
	match damage_type:
		DamageType.FLOW:
			return "FLOW"
		DamageType.ULTIMATE:
			return "ULTIMATE"
	return "NORMAL"


static func _legacy_defs() -> Dictionary:
	var lq2_hit_times: Array = []
	for fraction in LIGHT_Q2_HIT_FRACTIONS:
		lq2_hit_times.append(fraction * LIGHT_Q2_RELEASE_TIME)
	var list: Array[Def] = [
		# --- Light form: dual-blade basics (5-hit chain, each hit builds Resolve)
		_def(ID_L1, "Twin Fang I", Form.LIGHT, MulanRig.MOTION_LIGHT_SLASH, DamageType.NORMAL, 18, [0.10], 2.3, 75.0, 0.32, {
			"roll_from": 0.17, "chain_from": 0.19, "chain_to": ID_L2,
			"lunge_distance": LIGHT_BASIC_LUNGE_DISTANCE[0], "lunge_time": LIGHT_BASIC_LUNGE_TIME[0], "resolve_gain": RESOLVE_ON_BASIC_HIT,
			"shake": 0.10, "hit_stop": 0.012,
		}),
		_def(ID_L2, "Twin Fang II", Form.LIGHT, &"light_slash_b", DamageType.NORMAL, 18, [0.11], 2.3, 75.0, 0.34, {
			"roll_from": 0.18, "chain_from": 0.20, "chain_to": ID_L3,
			"lunge_distance": LIGHT_BASIC_LUNGE_DISTANCE[1], "lunge_time": LIGHT_BASIC_LUNGE_TIME[1], "resolve_gain": RESOLVE_ON_BASIC_HIT,
			"shake": 0.10, "hit_stop": 0.012,
		}),
		_def(ID_L3, "Twin Fang III", Form.LIGHT, &"light_slash_c", DamageType.NORMAL, 20, [0.12], 2.4, 80.0, 0.36, {
			"roll_from": 0.19, "chain_from": 0.21, "chain_to": ID_L4,
			"lunge_distance": LIGHT_BASIC_LUNGE_DISTANCE[2], "lunge_time": LIGHT_BASIC_LUNGE_TIME[2], "resolve_gain": RESOLVE_ON_BASIC_HIT,
			"shake": 0.11, "hit_stop": 0.014,
		}),
		_def(ID_L4, "Twin Fang IV", Form.LIGHT, &"light_slash_b", DamageType.NORMAL, 22, [0.13], 2.4, 80.0, 0.38, {
			"roll_from": 0.20, "chain_from": 0.22, "chain_to": ID_L5,
			"lunge_distance": LIGHT_BASIC_LUNGE_DISTANCE[3], "lunge_time": LIGHT_BASIC_LUNGE_TIME[3], "resolve_gain": RESOLVE_ON_BASIC_HIT,
			"shake": 0.12, "hit_stop": 0.016,
		}),
		_def(ID_L5, "Twin Fang V", Form.LIGHT, &"light_slash_c", DamageType.NORMAL, 28, [0.15], 2.6, 100.0, 0.50, {
			"roll_from": 0.27,
			"lunge_distance": LIGHT_BASIC_LUNGE_DISTANCE[4], "lunge_time": LIGHT_BASIC_LUNGE_TIME[4], "resolve_gain": RESOLVE_ON_BASIC_HIT,
			"shake": 0.18, "hit_stop": 0.022,
		}),
		_def(ID_LCHARGED, "Whirlwind Petals", Form.LIGHT, &"light_spin", DamageType.NORMAL, 16,
			[0.14, 0.26, 0.38, 0.52], 2.5, 360.0, 0.72, {
				"roll_from": 0.20, "lunge_distance": LIGHT_CHARGED_LUNGE_DISTANCE, "lunge_time": LIGHT_CHARGED_LUNGE_TIME,
				"resolve_gain": RESOLVE_ON_BASIC_HIT, "shake": 0.14, "hit_stop": 0.012,
			}),
		_def(ID_LCOUNTER, "Swift Twin Slash", Form.LIGHT, &"light_counter", DamageType.FLOW, 36,
			[0.10, 0.30], 2.6, 90.0, LIGHT_COUNTER_TIME, {
				"roll_from": 0.38, "lunge_distance": LIGHT_COUNTER_LUNGE_DISTANCE, "lunge_time": LIGHT_COUNTER_LUNGE_TIME,
				"resolve_gain": RESOLVE_ON_SKILL_HIT, "shake": 0.20, "hit_stop": 0.025,
				"iframe_from": 0.0, "iframe_to": LIGHT_COUNTER_TIME,
				"defense_from": 0.0, "defense_to": LIGHT_COUNTER_TIME, "defense_kind": Hero.Defense.COUNTER,
			}),
		_def(ID_LQ1, "Rending Air", Form.LIGHT, &"light_q_dash", DamageType.FLOW, 20,
			[0.12, 0.22, 0.32], 2.0, 360.0, 0.50, {
				"roll_from": 0.18, "lunge_distance": LIGHT_Q1_LUNGE_DISTANCE, "lunge_time": LIGHT_Q1_LUNGE_TIME,
				"resolve_gain": RESOLVE_ON_SKILL_HIT, "shake": 0.15, "hit_stop": 0.018,
			}),
		_def(ID_LQ2, "Skywheel Slash", Form.LIGHT, &"light_q_windmill", DamageType.FLOW, 24,
			lq2_hit_times, 2.6, 360.0, LIGHT_Q2_RELEASE_TIME, {
				"roll_from": LIGHT_Q2_ROLL_FROM, "lunge_distance": LIGHT_Q2_LUNGE_DISTANCE,
				"lunge_time": LIGHT_Q2_LUNGE_TIME,
				"resolve_gain": RESOLVE_ON_SKILL_HIT, "shake": 0.18, "hit_stop": 0.020,
			}),
		_def(ID_LETHROW, "Dance of Flowers", Form.LIGHT, &"light_throw", DamageType.FLOW, 0,
			[], 0.0, 360.0, 0.32, {
				"windup": LE_THROW_RELEASE_TIME, "roll_from": 0.12, "spawn_at": LE_THROW_RELEASE_TIME,
			}),
		_def(ID_LERECAST, "Gathered Bloom", Form.LIGHT, &"light_recast", DamageType.FLOW, 58,
			[0.16], 2.8, 120.0, 0.42, {
				"roll_from": 0.25, "lunge_distance": LE_RECAST_LUNGE_DISTANCE, "lunge_time": LE_RECAST_LUNGE_TIME,
				"resolve_gain": RESOLVE_ON_SKILL_HIT, "shake": 0.30, "hit_stop": 0.040,
			}),
		_def(ID_LR_SWITCH, "Blooming Edge", Form.LIGHT, &"light_switch", DamageType.FLOW, 44,
			[0.20], 3.0, 130.0, 0.48, {
				"roll_from": 0.27, "lunge_distance": LIGHT_R_LUNGE_DISTANCE, "lunge_time": LIGHT_R_LUNGE_TIME,
				"resolve_gain": int(RESOLVE_ON_HEAVY_R), "petals_per_hit": PETALS_ON_DEFLECT,
				"shake": 0.30, "hit_stop": 0.040,
				"defense_from": 0.0, "defense_to": R_DEFLECT_TIME, "defense_kind": Hero.Defense.DEFLECT,
			}),
		_def(ID_AIR_R, "Airborne R", Form.LIGHT, &"airborne_r", DamageType.FLOW, 40,
			[AIR_R_HIT_TIME], 3.0, 360.0, AIR_R_FLOAT_TIME, {
				"roll_from": AIR_R_FLOAT_TIME * 0.7,
				"resolve_gain": int(RESOLVE_ON_HEAVY_R), "petals_per_hit": PETALS_ON_DEFLECT,
				"shake": 0.28, "hit_stop": 0.035,
				"defense_from": 0.0, "defense_to": AIR_R_DEFLECT_TIME, "defense_kind": Hero.Defense.DEFLECT,
			}),

		# --- Heavy form: great-sword basics (4-hit chain)
		_def(ID_H1, "Heavy Cleave I", Form.HEAVY, MulanRig.MOTION_HEAVY_SLASH, DamageType.NORMAL, 30, [0.16], 2.5, 80.0, 0.42, {
			"roll_from": 0.24, "chain_from": 0.24, "chain_to": ID_H2,
			"lunge_distance": HEAVY_BASIC_LUNGE_DISTANCE[0], "lunge_time": HEAVY_BASIC_LUNGE_TIME[0], "shake": 0.16, "hit_stop": 0.020,
		}),
		_def(ID_H2, "Heavy Cleave II", Form.HEAVY, &"heavy_slash_b", DamageType.NORMAL, 32, [0.17], 2.5, 80.0, 0.44, {
			"roll_from": 0.25, "chain_from": 0.25, "chain_to": ID_H3,
			"lunge_distance": HEAVY_BASIC_LUNGE_DISTANCE[1], "lunge_time": HEAVY_BASIC_LUNGE_TIME[1], "shake": 0.17, "hit_stop": 0.022,
		}),
		_def(ID_H3, "Heavy Cleave III", Form.HEAVY, &"heavy_slash_a", DamageType.NORMAL, 34, [0.18], 2.6, 85.0, 0.46, {
			"roll_from": 0.26, "chain_from": 0.26, "chain_to": ID_H4,
			"lunge_distance": HEAVY_BASIC_LUNGE_DISTANCE[2], "lunge_time": HEAVY_BASIC_LUNGE_TIME[2], "shake": 0.18, "hit_stop": 0.024,
		}),
		_def(ID_H4, "Heavy Cleave IV", Form.HEAVY, MulanRig.MOTION_LEAP_SLASH, DamageType.NORMAL, 30,
			[0.20, 0.40], 2.8, 360.0, 0.64, {
				"roll_from": 0.46, "lunge_distance": HEAVY_BASIC_LUNGE_DISTANCE[3], "lunge_time": HEAVY_BASIC_LUNGE_TIME[3],
				"shake": 0.28, "hit_stop": 0.030,
			}),
		_def(ID_HCHARGED, "Charging Bull", Form.HEAVY, &"heavy_charge", DamageType.NORMAL, 68,
			[0.18], 2.9, 90.0, 0.64, {
				"roll_from": 0.27, "lunge_distance": HEAVY_CHARGED_LUNGE_DISTANCE, "lunge_time": HEAVY_CHARGED_LUNGE_TIME,
				"shake": 0.35, "hit_stop": 0.045,
			}),
		_def(ID_HCHARGED_FOLLOW, "Charging Bull Follow-up", Form.HEAVY, MulanRig.MOTION_LEAP_SLASH, DamageType.NORMAL, 48,
			[0.28], 2.8, 90.0, 0.62, {
				"roll_from": 0.50, "lunge_distance": HEAVY_CHARGED_FOLLOW_LUNGE_DISTANCE, "lunge_time": HEAVY_CHARGED_FOLLOW_LUNGE_TIME,
				"shake": 0.28, "hit_stop": 0.032,
			}),
		_def(ID_HCOUNTER, "Falling Mountain", Form.HEAVY, &"heavy_leap", DamageType.FLOW, 62,
			[0.24], 2.9, 110.0, 0.58, {
				"roll_from": 0.36, "lunge_distance": HEAVY_COUNTER_LUNGE_DISTANCE, "lunge_time": HEAVY_COUNTER_LUNGE_TIME,
				"vertical_impulse": 5.0, "shake": 0.32, "hit_stop": 0.040,
			}),
		_def(ID_HQ_RUSH, "Cangpo Advance", Form.HEAVY, &"heavy_q_rush", DamageType.FLOW, 0,
			[], 0.0, 360.0, HEAVY_Q_RUSH_TIME, {
				"roll_from": 0.12, "lunge_distance": HEAVY_Q_RUSH_DISTANCE, "lunge_time": HEAVY_Q_RUSH_LUNGE_TIME,
				"defense_from": 0.0, "defense_to": HEAVY_Q_RUSH_TIME, "defense_kind": Hero.Defense.DEFLECT,
			}),
		_def(ID_HQ_SLASH, "Cangpo Slash", Form.HEAVY, MulanRig.MOTION_LEAP_SLASH, DamageType.FLOW, 55,
			[0.16], 3.0, 100.0, HEAVY_Q_SLASH_TIME, {
				"roll_from": 0.24, "lunge_distance": HEAVY_Q_SLASH_LUNGE_DISTANCE, "lunge_time": HEAVY_Q_SLASH_LUNGE_TIME,
				"shake": 0.30, "hit_stop": 0.040,
				"defense_from": 0.0, "defense_to": HEAVY_Q_SLASH_DEFLECT_TIME, "defense_kind": Hero.Defense.DEFLECT,
				"reduction": DAMAGE_REDUCTION, "reduction_from": 0.0, "reduction_to": HEAVY_Q_SLASH_TIME,
			}),
		_def(ID_HQ_PURSUIT, "Cangpo Assault", Form.HEAVY, MulanRig.MOTION_LEAP_SLASH, DamageType.ULTIMATE, 0,
			[0.28], 0.0, 360.0, 0.90, {
				"roll_from": 0.62,
			}),
		_def(ID_HE_RAPID, "Rapid Bloom", Form.HEAVY, &"heavy_rapid", DamageType.FLOW, 28,
			[HEAVY_E_FIRST_HIT], 3.0, 360.0, HEAVY_E_CYCLE_TIME, {
				"roll_from": HEAVY_E_SLASH_END,
				"petals_per_hit": PETALS_PER_HEAVY_E_SLASH,
				"super_armor": true, "reduction": DAMAGE_REDUCTION, "reduction_from": 0.0,
				"reduction_to": HEAVY_E_CYCLE_TIME,
				"shake": 0.22, "hit_stop": 0.025,
			}),
		_def(ID_HR_SWITCH, "Blooming Return", Form.HEAVY, &"heavy_switch", DamageType.FLOW, 38,
			[0.16], 3.1, 360.0, 0.44, {
				"roll_from": 0.25,
				"resolve_gain": int(RESOLVE_ON_HEAVY_R), "petals_per_hit": PETALS_ON_DEFLECT,
				"shake": 0.28, "hit_stop": 0.035,
				"defense_from": 0.0, "defense_to": R_DEFLECT_TIME, "defense_kind": Hero.Defense.DEFLECT,
			}),
		_def(ID_T_GUARDIAN, "Guardian Blade", Form.LIGHT, &"guardian_leap", DamageType.ULTIMATE, 46,
			[0.28, 0.44, 0.60, 0.76, 0.94], 3.6, 360.0, GUARDIAN_TIME, {
				"roll_from": 0.36, "lunge_distance": GUARDIAN_LUNGE_DISTANCE, "lunge_time": GUARDIAN_LUNGE_TIME,
				"vertical_impulse": 5.8, "knockback": GUARDIAN_KNOCKBACK, "hover_from": 0.08, "hover_to": 0.58, "hover_min_vy": 0.9,
				"shake": 0.35, "hit_stop": 0.035,
				"iframe_from": 0.0, "iframe_to": GUARDIAN_IFRAME_TIME,
				"defense_from": 0.0, "defense_to": GUARDIAN_IFRAME_TIME, "defense_kind": Hero.Defense.COUNTER,
			}),
	]
	var defs: Dictionary = {}
	for d in list:
		defs[d.id] = d
	return defs


static func _def(
	id: StringName, display_name: String, form: int, anim: StringName, damage_type: int,
	damage: int, hit_times: Array, hit_range: float, hit_arc: float, duration: float,
	tuning: Dictionary = {}
) -> Def:
	var d := Def.new()
	d.id = id
	d.display_name = display_name
	d.form = form
	d.anim = anim
	d.damage_type = damage_type
	d.damage = damage
	d.hit_times = hit_times.duplicate()
	d.hit_range = hit_range
	d.hit_arc = hit_arc
	d.duration = duration
	d.windup = float(hit_times[0]) if not hit_times.is_empty() else 0.0
	for key in tuning:
		d.set(key, tuning[key])
	return d

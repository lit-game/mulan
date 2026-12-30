class_name MoveDef
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export var kind: int = 0
@export var form: int = 0
@export var anim: StringName = &""
@export var damage_type: int = 0
@export var damage: int = 0
@export var damage_percents: PackedFloat32Array = PackedFloat32Array()
@export var damage_levels: PackedInt32Array = PackedInt32Array()
@export var hit_times: PackedFloat32Array = PackedFloat32Array()
@export var hit_range: float = 0.0
@export var hit_arc: float = 0.0
@export var duration: float = 0.0
@export var windup: float = 0.0
@export var roll_from: float = -1.0
@export var chain_from: float = -1.0
@export var chain_to: StringName = &""
@export var lunge_distance: float = 0.0
@export var lunge_time: float = 0.0
@export var vertical_impulse: float = 0.0
@export var knockback: float = 0.0
@export var hover_from: float = -1.0
@export var hover_to: float = -1.0
@export var hover_min_vy: float = 0.0
@export var shake: float = 0.0
@export var hit_stop: float = 0.0
@export var resolve_gain: int = 0
@export var resolve_once: bool = false
@export var stamina_cost: float = 0.0
@export var spawn_at: float = -1.0
@export var iframe_from: float = -1.0
@export var iframe_to: float = -1.0
@export var defense_from: float = -1.0
@export var defense_to: float = -1.0
@export var defense_kind: int = 0
@export var super_armor: bool = false
@export var reduction: float = 0.0
@export var reduction_from: float = -1.0
@export var reduction_to: float = -1.0


func damage_at(level: int) -> int:
	if damage_levels.is_empty():
		return 0
	return damage_levels[clampi(level, 0, damage_levels.size() - 1)]


func can_roll_from(t: float) -> bool:
	return roll_from >= 0.0 and t >= roll_from


func can_chain() -> bool:
	return chain_to != &"" and chain_from >= 0.0


func first_hit_time() -> float:
	return float(hit_times[0]) if not hit_times.is_empty() else windup


func invulnerable_at(t: float) -> bool:
	return iframe_to > iframe_from and t >= iframe_from and t <= iframe_to


func defense_at(t: float) -> int:
	if defense_kind != 0 and defense_to > defense_from and t >= defense_from and t <= defense_to:
		return defense_kind
	return 0


func reduction_at(t: float) -> float:
	if reduction > 0.0 and reduction_to > reduction_from and t >= reduction_from and t <= reduction_to:
		return reduction
	return 0.0


func pose(t: float) -> StringName:
	if kind != 0:
		return anim
	return StringName(String(anim) + ("_strike" if t >= windup else "_windup"))

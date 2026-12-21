class_name MonsterDef
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export var max_health: int = 100
@export var hit_radius: float = 0.66
@export var revive_delay: float = 2.0
@export var attack_radius: float = 2.1
@export var attack_windup: float = 1.0
@export var attack_recover: float = 0.5
@export var attack_cooldown: float = 2.0
@export var attack_first_delay: float = 1.5
@export var attack_trigger_range: float = 5.5
@export var body_color: Color = Color(0.17, 0.16, 0.15)
@export var paper_color: Color = Color(0.95, 0.92, 0.85)
@export var seal_color: Color = Color(0.78, 0.14, 0.10)
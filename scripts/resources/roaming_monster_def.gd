class_name RoamingMonsterDef
extends MonsterDef

@export var roam_speed: float = 2.35
@export var roam_turn_speed: float = 12.0
@export var roam_preferred_range: float = 1.35
@export var lunge_windup: float = 0.55
@export var slam_windup: float = 0.95
@export var lunge_recover: float = 0.45
@export var slam_recover: float = 0.70
@export var lunge_attack_time: float = 0.30
@export var slam_attack_time: float = 0.35
@export var lunge_range: float = 2.8
@export var lunge_dash: float = 2.1
@export var lunge_hit_range: float = 1.55
@export var slam_radius: float = 2.35
@export var lunge_anim: StringName = &"lunge"
@export var slam_anim: StringName = &"charge_seal"
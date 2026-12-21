class_name WorldDef
extends Resource

@export var id: StringName = &""
@export var sun_max_elevation: float = 52.0
@export var sun_noon_azimuth: float = -34.0
@export var sun_azimuth_degrees_per_hour: float = 15.0
@export var sun_max_energy: float = 1.15
@export var sun_noon_color: Color = Color(1.0, 0.95, 0.86)
@export var sun_horizon_color: Color = Color(1.0, 0.56, 0.32)
@export var day_background_color: Color = Color(0.925, 0.895, 0.825)
@export var night_background_color: Color = Color(0.055, 0.065, 0.10)
@export var day_ambient_color: Color = Color(1.0, 0.965, 0.91)
@export var night_ambient_color: Color = Color(0.28, 0.32, 0.45)
@export var day_ambient_energy: float = 0.8
@export var dusk_brightness: float = 0.62
@export var night_brightness: float = 0.14
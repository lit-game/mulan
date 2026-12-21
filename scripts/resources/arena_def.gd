class_name ArenaDef
extends Resource

@export var id: StringName = &""
@export var floor_size: float = 80.0
@export var ink_color: Color = Color(0.12, 0.11, 0.10)
@export var floor_color: Color = Color(0.855, 0.815, 0.725)
@export var sun_color: Color = Color(0.80, 0.20, 0.13)
@export var world_layer: int = 4
@export var ring_radii: PackedFloat32Array = PackedFloat32Array([1.55, 5.8, 10.2])
@export var sun_radius: float = 4.6
@export var sun_position: Vector3 = Vector3(3.4, 7.0, -27.0)
@export var pillars: Array[ArenaPillarDef] = []
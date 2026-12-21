@tool
class_name Arena
extends Node3D
## Builds the minimal ink-wash training ground: paper floor, painted rings,
## distant ink pillars and a red sun disc. The floor and pillars have collision.

const INK := Color(0.12, 0.11, 0.10)
const FLOOR_COLOR := Color(0.855, 0.815, 0.725)
const SUN_COLOR := Color(0.80, 0.20, 0.13)
const WORLD_LAYER := 4
const DEFAULT_DEFINITION_PATH := "res://resources/worlds/ink_arena.tres"

@export var definition: ArenaDef

var _ink_mat: StandardMaterial3D


func _ready() -> void:
	if definition == null:
		definition = load(DEFAULT_DEFINITION_PATH) as ArenaDef
	_build_floor()
	_build_rings()
	_build_sun()
	_build_pillars()


func _build_floor() -> void:
	var body := StaticBody3D.new()
	body.name = "Floor"
	body.collision_layer = _def().world_layer
	body.collision_mask = 0

	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(_def().floor_size, 1.0, _def().floor_size)
	shape.shape = box
	shape.position = Vector3(0.0, -0.5, 0.0)
	body.add_child(shape)
	add_child(body)

	var material := StandardMaterial3D.new()
	material.albedo_color = _def().floor_color
	material.roughness = 1.0
	material.metallic_specular = 0.05

	var plane := PlaneMesh.new()
	var floor_size := _def().floor_size
	plane.size = Vector2(floor_size, floor_size)
	var mesh := MeshInstance3D.new()
	mesh.name = "FloorMesh"
	mesh.mesh = plane
	mesh.material_override = material
	add_child(mesh)


func _build_rings() -> void:
	_ink_mat = _material(Color(_def().ink_color, 0.50))
	for radius in _def().ring_radii:
		var width := 0.028 if radius < 5.0 else 0.045
		var ring := _torus(radius - width, radius + width)
		ring.position = Vector3(0.0, width, 0.0)
		add_child(ring)

	# Compass ticks around the outer ring.
	var outer_radius: float = _def().ring_radii[-1]
	for i in 12:
		var angle := TAU * float(i) / 12.0
		var length := 0.95 if i % 3 == 0 else 0.5
		var tick := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.07, 0.012, length)
		tick.mesh = box
		tick.material_override = _ink_mat
		tick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tick.position = Vector3(sin(angle), 0.012, cos(angle)) * (outer_radius + length * 0.5 + 0.18)
		tick.rotation.y = angle
		add_child(tick)


func _build_sun() -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = _def().sun_radius
	disc.bottom_radius = _def().sun_radius
	disc.height = 0.05
	disc.radial_segments = 64
	disc.rings = 1
	var mesh := MeshInstance3D.new()
	mesh.name = "RedSun"
	mesh.mesh = disc
	mesh.material_override = _material(_def().sun_color)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.position = _def().sun_position
	mesh.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	add_child(mesh)


func _build_pillars() -> void:
	var pillars: Array[ArenaPillarDef] = _def().pillars
	for index in pillars.size():
		var entry: ArenaPillarDef = pillars[index]
		var pillar_position := entry.position + Vector3(0.0, entry.size.y * 0.5 - 0.05, 0.0)
		var pillar_rotation := deg_to_rad(entry.rotation_z)
		var pillar := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = entry.size
		pillar.mesh = box
		pillar.material_override = _material(_def().ink_color)
		pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pillar.position = pillar_position
		pillar.rotation.z = pillar_rotation
		add_child(pillar)

		var body := StaticBody3D.new()
		body.name = "Pillar%d" % index
		body.collision_layer = _def().world_layer
		body.collision_mask = 0
		body.position = pillar_position
		body.rotation.z = pillar_rotation
		var shape := CollisionShape3D.new()
		var shape_box := BoxShape3D.new()
		shape_box.size = entry.size
		shape.shape = shape_box
		body.add_child(shape)
		add_child(body)


func _def() -> ArenaDef:
	return definition if definition != null else load(DEFAULT_DEFINITION_PATH) as ArenaDef


func _torus(inner: float, outer: float) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = 96
	mesh.ring_segments = 6
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = _ink_mat
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


func _material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

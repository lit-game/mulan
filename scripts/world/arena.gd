class_name Arena
extends Node3D
## Builds the minimal ink-wash training ground: paper floor, painted rings,
## distant ink pillars and a red sun disc. The floor and pillars have collision.

const INK := Color(0.12, 0.11, 0.10)
const FLOOR_COLOR := Color(0.855, 0.815, 0.725)
const SUN_COLOR := Color(0.80, 0.20, 0.13)
const WORLD_LAYER := 4

var _ink_mat: StandardMaterial3D


func _ready() -> void:
	_build_floor()
	_build_rings()
	_build_sun()
	_build_pillars()


func _build_floor() -> void:
	var body := StaticBody3D.new()
	body.name = "Floor"
	body.collision_layer = WORLD_LAYER
	body.collision_mask = 0

	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80.0, 1.0, 80.0)
	shape.shape = box
	shape.position = Vector3(0.0, -0.5, 0.0)
	body.add_child(shape)
	add_child(body)

	var material := StandardMaterial3D.new()
	material.albedo_color = FLOOR_COLOR
	material.roughness = 1.0
	material.metallic_specular = 0.05

	var plane := PlaneMesh.new()
	plane.size = Vector2(80.0, 80.0)
	var mesh := MeshInstance3D.new()
	mesh.name = "FloorMesh"
	mesh.mesh = plane
	mesh.material_override = material
	add_child(mesh)


func _build_rings() -> void:
	_ink_mat = _material(Color(INK, 0.50))
	for radius in [1.55, 5.8, 10.2]:
		var width := 0.028 if radius < 5.0 else 0.045
		var ring := _torus(radius - width, radius + width)
		ring.position = Vector3(0.0, width, 0.0)
		add_child(ring)

	# Compass ticks around the outer ring.
	for i in 12:
		var angle := TAU * float(i) / 12.0
		var length := 0.95 if i % 3 == 0 else 0.5
		var tick := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.07, 0.012, length)
		tick.mesh = box
		tick.material_override = _ink_mat
		tick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tick.position = Vector3(sin(angle), 0.012, cos(angle)) * (10.2 + length * 0.5 + 0.18)
		tick.rotation.y = angle
		add_child(tick)


func _build_sun() -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = 4.6
	disc.bottom_radius = 4.6
	disc.height = 0.05
	disc.radial_segments = 64
	disc.rings = 1
	var mesh := MeshInstance3D.new()
	mesh.name = "RedSun"
	mesh.mesh = disc
	mesh.material_override = _material(SUN_COLOR)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.position = Vector3(3.4, 7.0, -27.0)
	mesh.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	add_child(mesh)


func _build_pillars() -> void:
	var pillars := [
		[Vector3(-8.6, 0.0, -8.0), Vector3(0.95, 4.4, 0.95), -2.0],
		[Vector3(8.4, 0.0, -9.5), Vector3(0.80, 5.6, 0.80), 2.4],
		[Vector3(-13.5, 0.0, -15.0), Vector3(1.20, 6.8, 1.20), -1.2],
		[Vector3(12.8, 0.0, -16.5), Vector3(1.05, 5.2, 1.05), 1.6],
		[Vector3(-6.6, 0.0, -20.0), Vector3(0.90, 7.4, 0.90), -0.8],
		[Vector3(16.5, 0.0, -4.0), Vector3(1.10, 3.8, 1.10), 2.0],
		[Vector3(-16.0, 0.0, -2.0), Vector3(0.85, 3.4, 0.85), -2.6],
	]
	for index in pillars.size():
		var entry: Array = pillars[index]
		var pillar_position := (entry[0] as Vector3) + Vector3(0.0, (entry[1] as Vector3).y * 0.5 - 0.05, 0.0)
		var pillar_rotation := deg_to_rad(entry[2])
		var pillar := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = entry[1]
		pillar.mesh = box
		pillar.material_override = _material(INK)
		pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pillar.position = pillar_position
		pillar.rotation.z = pillar_rotation
		add_child(pillar)

		var body := StaticBody3D.new()
		body.name = "Pillar%d" % index
		body.collision_layer = WORLD_LAYER
		body.collision_mask = 0
		body.position = pillar_position
		body.rotation.z = pillar_rotation
		var shape := CollisionShape3D.new()
		var shape_box := BoxShape3D.new()
		shape_box.size = entry[1]
		shape.shape = shape_box
		body.add_child(shape)
		add_child(body)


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

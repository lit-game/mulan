class_name MulanFx
extends RefCounted
## Procedural visuals for Hua Mulan's thrown light blade and giant pursuit swords.

const STEEL := Color(0.84, 0.87, 0.90)
const GOLD := Color(0.92, 0.66, 0.18)
const PETAL := Color(0.80, 0.16, 0.12)
const DARK := Color(0.06, 0.055, 0.05)


static func create_thrown_blade(parent: Node) -> Node3D:
	var root := Node3D.new()
	root.name = "MulanThrownBlade"
	parent.add_child(root)

	var steel := _material(STEEL)
	var gold := _material(GOLD)
	var dark := _material(DARK)
	var petal := _material(PETAL)

	var glow := MeshInstance3D.new()
	var glow_mesh := TorusMesh.new()
	glow_mesh.inner_radius = 0.20
	glow_mesh.outer_radius = 0.23
	glow_mesh.rings = 32
	glow_mesh.ring_segments = 6
	glow.mesh = glow_mesh
	glow.material_override = _glow_material(GOLD, 0.48)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	root.add_child(glow)

	var blade := _mesh(root, _box(Vector3(0.085, 0.62, 0.035)), steel, Vector3(0.0, -0.05, 0.0))
	blade.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	var edge := _mesh(root, _box(Vector3(0.024, 0.58, 0.042)), dark, Vector3(0.0, -0.05, 0.0))
	edge.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	var guard := _mesh(root, _box(Vector3(0.22, 0.05, 0.07)), gold, Vector3(0.21, 0.0, 0.0))
	guard.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	_mesh(root, _box(Vector3(0.22, 0.06, 0.06)), dark, Vector3(0.40, 0.0, 0.0))
	_mesh(root, _sphere(0.055), petal, Vector3(0.46, 0.0, 0.0))
	return root


static func giant_sword(parent: Node, world_pos: Vector3, delay: float = 0.0) -> Node3D:
	var root := Node3D.new()
	root.name = "MulanGiantSword"
	parent.add_child(root)
	root.top_level = true
	var start_pos := world_pos + Vector3(0.0, 8.5, 0.0)
	root.global_position = start_pos
	root.rotation.y = 0.0
	root.visible = delay <= 0.0

	var steel := _material(STEEL)
	var gold := _material(GOLD)
	var dark := _material(DARK)

	var model := Node3D.new()
	model.name = "SwordModel"
	model.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	root.add_child(model)

	var aura := MeshInstance3D.new()
	var aura_mesh := _box(Vector3(0.62, 3.1, 0.20))
	aura.mesh = aura_mesh
	aura.material_override = _glow_material(GOLD, 0.28)
	aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aura.position = Vector3(0.0, 1.62, 0.0)
	model.add_child(aura)

	_mesh(model, _cylinder(0.29, 0.0, 0.38), steel, Vector3(0.0, 0.19, 0.0))
	_mesh(model, _box(Vector3(0.42, 2.55, 0.10)), steel, Vector3(0.0, 1.62, 0.0))
	_mesh(model, _box(Vector3(0.10, 2.45, 0.12)), dark, Vector3(0.0, 1.64, 0.0))
	_mesh(model, _box(Vector3(0.92, 0.11, 0.20)), gold, Vector3(0.0, 2.94, 0.0))
	_mesh(model, _box(Vector3(0.14, 0.56, 0.14)), dark, Vector3(0.0, 3.25, 0.0))
	_mesh(model, _sphere(0.13), gold, Vector3(0.0, 3.58, 0.0))

	var tween := root.create_tween()
	if delay > 0.0:
		tween.tween_interval(delay)
		tween.tween_callback(func() -> void:
			if is_instance_valid(root):
				root.visible = true
		)
	var land_pos := world_pos
	tween.tween_property(root, "global_position", land_pos, 0.18) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		if is_instance_valid(root) and is_instance_valid(parent):
			CombatFx.hit_ring(parent, land_pos + Vector3(0.0, 0.35, 0.0), GOLD, 3)
			CombatFx.enemy_burst(parent, land_pos, 1.35, PETAL)
	)
	tween.tween_property(root, "scale", Vector3(1.15, 0.72, 1.15), 0.12) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_callback(root.queue_free)
	return root


static func _mesh(parent: Node3D, mesh: Mesh, material: Material, pos: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


static func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material


static func _glow_material(color: Color, alpha: float) -> StandardMaterial3D:
	var material := _material(Color(color.r, color.g, color.b, alpha))
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material


static func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


static func _sphere(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	return mesh


static func _cylinder(top_radius: float, bottom_radius: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_radius
	mesh.bottom_radius = bottom_radius
	mesh.height = height
	mesh.radial_segments = 4
	mesh.rings = 1
	return mesh

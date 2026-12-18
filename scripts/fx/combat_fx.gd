class_name CombatFx
extends RefCounted
## Lightweight procedural combat feedback: slash arcs, impact rings and
## floating damage numbers. Every effect frees itself through its tween.

const INK := Color(0.11, 0.10, 0.09)
const PAPER := Color(0.96, 0.93, 0.86)
const DODGE_GOLD := Color(0.88, 0.62, 0.14)
const ARC_SEGMENTS := 26


static func slash_arc(
	parent: Node, origin: Vector3, forward: Vector3,
	radius: float, arc_deg: float, color: Color, strength: int
) -> void:
	var holder := Node3D.new()
	parent.add_child(holder)
	holder.global_transform = Transform3D(Basis.looking_at(forward, Vector3.UP), origin + Vector3(0.0, 1.15, 0.0))

	var mesh := _build_arc_mesh(radius, deg_to_rad(clampf(arc_deg + 25.0, 50.0, 130.0)), 0.22 + 0.06 * strength)
	var mat := _fade_material(color, 0.95)
	var arc := MeshInstance3D.new()
	arc.mesh = mesh
	arc.material_override = mat
	arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(arc)

	var life := 0.20 + 0.035 * strength
	holder.scale = Vector3(0.84, 0.88, 0.84)
	var tween := holder.create_tween().set_parallel(true)
	tween.tween_property(holder, "scale", Vector3(1.04, 1.0, 1.04), life) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(mat, "albedo_color:a", 0.0, life) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(holder.queue_free)


static func hit_ring(parent: Node, world_pos: Vector3, color: Color, strength: int) -> void:
	var ring := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.66
	mesh.outer_radius = 0.90
	mesh.rings = 40
	mesh.ring_segments = 8
	ring.mesh = mesh
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := _fade_material(color, 0.95)
	ring.material_override = mat
	parent.add_child(ring)
	ring.global_position = world_pos
	var camera := parent.get_viewport().get_camera_3d() if parent.is_inside_tree() else null
	if camera != null:
		ring.global_basis = camera.global_basis * Basis(Vector3.RIGHT, PI * 0.5)

	var start_scale := 0.22 + 0.04 * strength
	var end_scale := 0.95 + 0.22 * strength
	ring.scale = Vector3.ONE * start_scale
	var life := 0.20 + 0.03 * strength
	var tween := ring.create_tween().set_parallel(true)
	tween.tween_property(ring, "scale", Vector3.ONE * end_scale, life) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(mat, "albedo_color:a", 0.0, life) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(ring.queue_free)


static func perfect_dodge(parent: Node, world_pos: Vector3) -> void:
	hit_ring(parent, world_pos + Vector3(0.0, 1.10, 0.0), DODGE_GOLD, 2)


static func enemy_burst(parent: Node, world_pos: Vector3, radius: float, color: Color) -> void:
	var ring := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.94
	mesh.outer_radius = 1.0
	mesh.rings = 64
	mesh.ring_segments = 6
	ring.mesh = mesh
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := _fade_material(color, 0.9)
	ring.material_override = mat
	parent.add_child(ring)
	ring.global_position = Vector3(world_pos.x, 0.075, world_pos.z)
	ring.scale = Vector3(radius * 0.80, 1.0, radius * 0.80)
	var life := 0.28
	var tween := ring.create_tween().set_parallel(true)
	tween.tween_property(ring, "scale", Vector3(radius * 1.12, 1.0, radius * 1.12), life) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(mat, "albedo_color:a", 0.0, life) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(ring.queue_free)


static func damage_number(parent: Node, world_pos: Vector3, amount: int, level: int) -> void:
	var label := Label3D.new()
	label.text = str(amount)
	label.font_size = 72
	label.pixel_size = 0.0050 + 0.0008 * level
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.render_priority = 4
	label.outline_size = 18
	label.outline_modulate = PAPER
	label.modulate = Skills.level_color(level)
	parent.add_child(label)

	var drift := Vector3(randf_range(-0.35, 0.35), 0.0, randf_range(-0.2, 0.2))
	label.global_position = world_pos + Vector3(0.0, 0.85, 0.0) + drift * 0.4
	label.scale = Vector3.ONE * 0.68
	var life := 0.80 + 0.1 * level
	var tween := label.create_tween().set_parallel(true)
	tween.tween_property(label, "position", label.position + Vector3(0.0, 0.80 + 0.12 * level, 0.0) + drift, life) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "scale", Vector3.ONE * 1.12, 0.14) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.28).set_delay(life - 0.28)
	tween.tween_property(label, "outline_modulate:a", 0.0, 0.28).set_delay(life - 0.28)
	tween.chain().tween_callback(label.queue_free)


static func _fade_material(color: Color, alpha: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = true
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(color.r, color.g, color.b, alpha)
	return mat


static func _build_arc_mesh(radius: float, arc_rad: float, width: float) -> ImmediateMesh:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in ARC_SEGMENTS:
		var t0 := float(i) / ARC_SEGMENTS
		var t1 := float(i + 1) / ARC_SEGMENTS
		var o0 := _arc_point(t0, radius, arc_rad, 0.0)
		var o1 := _arc_point(t1, radius, arc_rad, 0.0)
		var i0 := _arc_point(t0, radius, arc_rad, width * _taper(t0))
		var i1 := _arc_point(t1, radius, arc_rad, width * _taper(t1))
		var a0 := _taper(t0)
		var a1 := _taper(t1)
		_vertex(mesh, o0, a0)
		_vertex(mesh, i0, a0)
		_vertex(mesh, o1, a1)
		_vertex(mesh, o1, a1)
		_vertex(mesh, i0, a0)
		_vertex(mesh, i1, a1)
	mesh.surface_end()
	return mesh


static func _arc_point(t: float, radius: float, arc_rad: float, inset: float) -> Vector3:
	var phi := lerpf(arc_rad * 0.5, -arc_rad * 0.5, t)
	var r := radius - inset
	var height := lerpf(0.52, -0.72, t) + sin(t * PI) * 0.22
	return Vector3(r * sin(phi), height, -r * cos(phi))


static func _taper(t: float) -> float:
	return pow(sin(clampf(t, 0.0, 1.0) * PI), 0.65)


static func _vertex(mesh: ImmediateMesh, point: Vector3, alpha: float) -> void:
	mesh.surface_set_color(Color(1.0, 1.0, 1.0, alpha))
	mesh.surface_add_vertex(point)

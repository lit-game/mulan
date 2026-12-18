class_name TrainingMonster
extends StaticBody3D
## Stationary meditation cylinder used as a training target.
## Regenerates after a short pause so the demo loops without a reset key.

signal health_changed(current: int, maximum: int)

const DISPLAY_NAME := "MEDITATION CYLINDER"
const MAX_HEALTH := 1200
const HIT_RADIUS := 0.66
const REVIVE_DELAY := 2.0

const BODY_COLOR := Color(0.17, 0.16, 0.15)
const PAPER_COLOR := Color(0.95, 0.92, 0.85)
const SEAL_COLOR := Color(0.78, 0.14, 0.10)

var max_health := MAX_HEALTH
var health := MAX_HEALTH
var hit_radius := HIT_RADIUS

var _alive := true
var _flash := 0.0
var _squash := 0.0
var _revive_left := 0.0
var _time := 0.0
var _visual: Node3D
var _halo: MeshInstance3D
var _body_mat: StandardMaterial3D
var _ink_mat: StandardMaterial3D


func _ready() -> void:
	add_to_group(&"damageable")
	_build_visuals()


func _process(delta: float) -> void:
	_time += delta
	_flash = maxf(0.0, _flash - delta * 6.5)
	_squash = maxf(0.0, _squash - delta * 7.0)

	if not _alive:
		_revive_left -= delta
		if _revive_left <= 0.0:
			_revive()

	var scale_factor := 1.0 if _alive else 0.62
	_visual.scale = Vector3(1.0 + 0.07 * _squash, 1.0 - 0.11 * _squash, 1.0 + 0.07 * _squash) * scale_factor
	var base := BODY_COLOR if _alive else BODY_COLOR.lerp(PAPER_COLOR, 0.55)
	_body_mat.albedo_color = base.lerp(PAPER_COLOR, _flash)
	_ink_mat.albedo_color = SEAL_COLOR.lerp(PAPER_COLOR, _flash * 0.7)

	_halo.visible = _alive
	if _halo.visible:
		_halo.rotation.y += delta * 0.7
		_halo.position.y = 2.62 + sin(_time * 1.4) * 0.06


## Called by attacks. [param emphasis] is the charge level (0..3).
func take_damage(amount: int, hit_position: Vector3, emphasis: int = 0) -> void:
	if not _alive or amount <= 0:
		return
	health = maxi(0, health - amount)
	_flash = 1.0
	_squash = 1.0
	health_changed.emit(health, max_health)
	CombatFx.damage_number(get_parent(), hit_position, amount, emphasis)
	if health == 0:
		_alive = false
		_revive_left = REVIVE_DELAY


func is_alive() -> bool:
	return _alive


func _revive() -> void:
	_alive = true
	health = max_health
	_flash = 0.6
	health_changed.emit(health, max_health)


func _build_visuals() -> void:
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)

	_body_mat = _material(BODY_COLOR)
	_ink_mat = _material(SEAL_COLOR)
	var paper_mat := _material(PAPER_COLOR)

	var body_mesh := CylinderMesh.new()
	body_mesh.top_radius = 0.62
	body_mesh.bottom_radius = 0.68
	body_mesh.height = 2.2
	body_mesh.radial_segments = 40
	body_mesh.rings = 1
	_add_mesh(_visual, body_mesh, _body_mat, Vector3(0.0, 1.1, 0.0))

	_add_band(0.56, 0.685, 0.14, paper_mat)
	_add_band(1.74, 0.655, 0.14, paper_mat)

	var talisman := _add_mesh(_visual, _box_mesh(Vector3(0.20, 0.52, 0.025)), paper_mat, Vector3(0.0, 1.30, 0.655))
	talisman.rotation_degrees = Vector3(0.0, 0.0, 2.0)
	_add_mesh(_visual, _box_mesh(Vector3(0.095, 0.095, 0.03)), _ink_mat, Vector3(0.0, 1.41, 0.668))

	_halo = _add_mesh(_visual, _torus_mesh(0.30, 0.40), _ink_mat, Vector3(0.0, 2.62, 0.0))
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _add_band(y: float, radius: float, height: float, material: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius + 0.004
	mesh.height = height
	mesh.radial_segments = 40
	mesh.rings = 1
	_add_mesh(_visual, mesh, material, Vector3(0.0, y, 0.0))


func _add_mesh(parent: Node3D, mesh: Mesh, material: Material, pos: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	parent.add_child(instance)
	return instance


func _material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _box_mesh(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


func _torus_mesh(inner: float, outer: float) -> TorusMesh:
	var m := TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = outer
	m.rings = 40
	m.ring_segments = 10
	return m

@tool
class_name TrainingMonster
extends StaticBody3D
## Stationary meditation cylinder used as a training target. It telegraphs a
## seal burst at the player's feet; dodging through it grants a Perfect Dodge.
## Regenerates after a short pause so the demo loops without a reset key.

signal health_changed(current: int, maximum: int)

enum AttackPhase { IDLE, TELEGRAPH, RECOVER }

const DISPLAY_NAME := "MEDITATION CYLINDER"
const MAX_HEALTH := 1200
const HIT_RADIUS := 0.66
const REVIVE_DELAY := 2.0

const ATTACK_RADIUS := 2.1
const ATTACK_WINDUP := 0.95
const ATTACK_RECOVER := 0.45
const ATTACK_COOLDOWN := 2.2
const ATTACK_FIRST_DELAY := 1.5
const ATTACK_TRIGGER_RANGE := 5.5

const BODY_COLOR := Color(0.17, 0.16, 0.15)
const PAPER_COLOR := Color(0.95, 0.92, 0.85)
const SEAL_COLOR := Color(0.78, 0.14, 0.10)

const DEFAULT_DEFINITION_PATH := "res://resources/monsters/training_monster.tres"

@export var definition: MonsterDef
@export var attacks_enabled := true
@export var auto_respawn := false
@export var attack_frequency := 1.0

var max_health := MAX_HEALTH
var health := MAX_HEALTH
var hit_radius := HIT_RADIUS

var _alive := true
var _flash := 0.0
var _squash := 0.0
var _death_anim := 0.0
var _revive_left := 0.0
var _time := 0.0
var _visual: Node3D
var _halo: MeshInstance3D
var _body_mat: StandardMaterial3D
var _ink_mat: StandardMaterial3D

var _attack_phase := AttackPhase.IDLE
var _attack_clock := ATTACK_FIRST_DELAY
var _attack_center := Vector3.ZERO
var _attack_glow := 0.0
var _marker: Node3D
var _marker_fill: MeshInstance3D
var _marker_ring: MeshInstance3D
var _marker_fill_mat: StandardMaterial3D
var _marker_ring_mat: StandardMaterial3D


func _ready() -> void:
	if Engine.is_editor_hint():
		attacks_enabled = false
	if definition == null:
		definition = load(DEFAULT_DEFINITION_PATH) as MonsterDef
	_apply_definition()
	add_to_group(&"damageable")
	_attack_clock = _def().attack_first_delay / attack_frequency
	_build_visuals()
	_build_attack_marker()


func _physics_process(delta: float) -> void:
	match _attack_phase:
		AttackPhase.IDLE:
			if not attacks_enabled or not _alive:
				return
			_attack_clock -= delta
			if _attack_clock <= 0.0:
				var target := _find_target()
				if target != null and _flat_distance(target.global_position, global_position) <= _def().attack_trigger_range:
					start_attack_at(target.global_position)
				else:
					_attack_clock = 0.2
		AttackPhase.TELEGRAPH:
			_attack_clock -= delta
			if _find_target() == null:
				_cancel_attack()
			elif _attack_clock <= 0.0:
				_resolve_attack()
		AttackPhase.RECOVER:
			_attack_clock -= delta
			if _attack_clock <= 0.0:
				_attack_phase = AttackPhase.IDLE
				_attack_clock = _def().attack_cooldown / attack_frequency


func _process(delta: float) -> void:
	_time += delta
	_flash = maxf(0.0, _flash - delta * 6.5)
	_squash = maxf(0.0, _squash - delta * 7.0)
	_attack_glow = move_toward(_attack_glow, 1.0 if _attack_phase == AttackPhase.TELEGRAPH else 0.0, delta * 5.0)

	if not _alive:
		_death_anim = minf(1.0, _death_anim + delta * 2.5)
		if auto_respawn:
			_revive_left -= delta
			if _revive_left <= 0.0:
				_revive()

	var death := _death_anim * _death_anim * (3.0 - 2.0 * _death_anim)
	_visual.rotation_degrees.x = -90.0 * death
	_visual.position.y = 0.70 * death
	var scale_factor := lerpf(1.0, 0.82, death) * (1.0 + 0.03 * _attack_glow)
	_visual.scale = Vector3(1.0 + 0.07 * _squash, 1.0 - 0.11 * _squash, 1.0 + 0.07 * _squash) * scale_factor
	var body_color := _def().body_color
	var paper_color := _def().paper_color
	var seal_color := _def().seal_color
	var base := body_color.lerp(paper_color, 0.55 * death)
	_body_mat.albedo_color = base.lerp(paper_color, _flash)
	var seal_glow := seal_color.lerp(Color(1.0, 0.36, 0.18), _attack_glow * 0.85)
	_ink_mat.albedo_color = seal_glow.lerp(paper_color, _flash * 0.7)

	_halo.visible = _alive
	if _halo.visible:
		_halo.rotation.y += delta * (0.7 + 5.5 * _attack_glow)
		_halo.position.y = 2.62 + sin(_time * 1.4) * 0.06
	_update_attack_marker()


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
		_revive_left = _def().revive_delay if auto_respawn else 0.0
		_cancel_attack()


func is_alive() -> bool:
	return _alive


func display_name() -> String:
	return _def().display_name


func set_active(active: bool) -> void:
	if active:
		add_to_group(&"damageable")
		visible = true
		set_process(true)
		set_physics_process(true)
	else:
		_cancel_attack()
		remove_from_group(&"damageable")
		visible = false
		set_process(false)
		set_physics_process(false)


## Starts a telegraphed seal burst centered at [param center]. Also used by
## tests to run deterministic attacks without enabling the automatic cycle.
func start_attack_at(center: Vector3) -> bool:
	if not _alive:
		return false
	_attack_center = Vector3(center.x, 0.0, center.z)
	_attack_clock = _def().attack_windup
	_attack_phase = AttackPhase.TELEGRAPH
	_marker.visible = true
	_marker.global_position = _attack_center
	_update_attack_marker()
	return true


## True while a telegraph or post-attack recovery is running.
func is_attacking() -> bool:
	return _attack_phase != AttackPhase.IDLE


func set_attack_frequency(value: float) -> void:
	attack_frequency = clampf(value, 0.25, 4.0)
	if _attack_phase == AttackPhase.IDLE and _alive:
		_attack_clock = _def().attack_cooldown / attack_frequency


func respawn() -> void:
	_alive = true
	health = max_health
	_flash = 0.6
	_squash = 0.0
	_death_anim = 0.0
	_revive_left = 0.0
	_attack_phase = AttackPhase.IDLE
	_attack_clock = _def().attack_cooldown / attack_frequency
	_attack_glow = 0.0
	if _visual != null:
		_visual.rotation_degrees = Vector3.ZERO
		_visual.position = Vector3.ZERO
	if _marker != null:
		_marker.visible = false
	health_changed.emit(health, max_health)


func _revive() -> void:
	respawn()


func _resolve_attack() -> void:
	_marker.visible = false
	_attack_glow = 0.0
	CombatFx.enemy_burst(get_parent(), _attack_center, _def().attack_radius, _def().seal_color)
	var target := _find_target()
	if target != null and _flat_distance(target.global_position, _attack_center) <= _def().attack_radius:
		target.resolve_enemy_attack(_attack_center)
	_attack_phase = AttackPhase.RECOVER
	_attack_clock = _def().attack_recover


func _cancel_attack() -> void:
	_attack_phase = AttackPhase.IDLE
	_attack_clock = _def().attack_cooldown / attack_frequency
	_attack_glow = 0.0
	if _marker != null:
		_marker.visible = false


func _find_target() -> Player:
	var node := get_tree().get_first_node_in_group(&"player")
	if node is Player and not node.is_dead():
		return node as Player
	return null


func _flat_distance(a: Vector3, b: Vector3) -> float:
	var dx := a.x - b.x
	var dz := a.z - b.z
	return sqrt(dx * dx + dz * dz)


func _def() -> MonsterDef:
	return definition if definition != null else load(DEFAULT_DEFINITION_PATH) as MonsterDef


func _apply_definition() -> void:
	max_health = _def().max_health
	health = max_health
	hit_radius = _def().hit_radius


func _build_visuals() -> void:
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)

	_body_mat = _material(_def().body_color)
	_ink_mat = _material(_def().seal_color)
	var paper_mat := _material(_def().paper_color)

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


func _build_attack_marker() -> void:
	_marker = Node3D.new()
	_marker.name = "AttackMarker"
	_marker.top_level = true
	add_child(_marker)
	_marker.visible = false

	var disc_mesh := CylinderMesh.new()
	disc_mesh.top_radius = 1.0
	disc_mesh.bottom_radius = 1.0
	disc_mesh.height = 0.012
	disc_mesh.radial_segments = 48
	disc_mesh.rings = 1
	_marker_fill_mat = _glow_material(_def().seal_color, 0.16)
	_marker_fill = _add_mesh(_marker, disc_mesh, _marker_fill_mat, Vector3(0.0, 0.045, 0.0))
	_marker_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.955
	ring_mesh.outer_radius = 1.0
	ring_mesh.rings = 64
	ring_mesh.ring_segments = 6
	_marker_ring_mat = _glow_material(_def().seal_color, 0.50)
	_marker_ring = _add_mesh(_marker, ring_mesh, _marker_ring_mat, Vector3(0.0, 0.08, 0.0))
	_marker_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _update_attack_marker() -> void:
	if _marker == null or not _marker.visible:
		return
	var progress := 1.0 - clampf(_attack_clock / _def().attack_windup, 0.0, 1.0)
	var pulse := 0.5 + 0.5 * sin(_time * (11.0 + 12.0 * progress))
	var fill_radius := _def().attack_radius * lerpf(0.18, 1.0, progress)
	_marker_fill.scale = Vector3(fill_radius, 1.0, fill_radius)
	var seal_color := _def().seal_color
	_marker_fill_mat.albedo_color = Color(seal_color.r, seal_color.g, seal_color.b, 0.10 + 0.18 * progress + 0.05 * pulse)
	_marker_ring_mat.albedo_color = Color(seal_color.r, seal_color.g, seal_color.b, 0.42 + 0.28 * pulse)
	var ring_radius := (_def().attack_radius + 0.04) * (1.0 + 0.015 * pulse)
	_marker_ring.scale = Vector3(ring_radius, 1.0, ring_radius)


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


func _glow_material(color: Color, alpha: float) -> StandardMaterial3D:
	var m := _material(Color(color.r, color.g, color.b, alpha))
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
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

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
var _anim_driven := false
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
	if not _anim_driven:
		_apply_pose(_sample_pose(), death)
	var body_color := _def().body_color
	var paper_color := _def().paper_color
	var seal_color := _def().seal_color
	var base := body_color.lerp(paper_color, 0.55 * death)
	_body_mat.albedo_color = base.lerp(paper_color, _flash)
	var seal_glow := seal_color.lerp(Color(1.0, 0.36, 0.18), _attack_glow * 0.85)
	_ink_mat.albedo_color = seal_glow.lerp(paper_color, _flash * 0.7)

	_halo.visible = _alive
	if _halo.visible and not _anim_driven:
		_halo.position.y = 2.62 + sin(_time * 1.4) * 0.06
	_update_attack_marker()


## Applies a sampled monster pose (degrees) on top of the death collapse.
func _apply_pose(pose: Dictionary, death: float) -> void:
	var visual_rot: Vector3 = pose.get(&"visual", Vector3.ZERO)
	_visual.rotation_degrees = Vector3(visual_rot.x - 90.0 * death, visual_rot.y, visual_rot.z)
	_visual.position.y = pose.get(&"hips_pos", Vector3.ZERO).y + 0.70 * death
	var halo_rot: Vector3 = pose.get(&"halo", Vector3.ZERO)
	_halo.rotation = Vector3(deg_to_rad(halo_rot.x), deg_to_rad(halo_rot.y), deg_to_rad(halo_rot.z))
	var scale_factor := lerpf(1.0, 0.82, death) * (1.0 + 0.03 * _attack_glow) * _pose_scale_multiplier()
	_visual.scale = Vector3(1.0 + 0.07 * _squash, 1.0 - 0.11 * _squash, 1.0 + 0.07 * _squash) * scale_factor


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


const MODEL_SCENE := "res://scenes/characters/training_monster.tscn"
const MOTION_DIR := "res://resources/motions/monsters"

static var MOTIONS: Dictionary = _load_motions()

static func _load_motions() -> Dictionary:
	var motions: Dictionary = {}
	for path in RigAnim.list_tres_paths(MOTION_DIR):
		var asset = load(path)
		if asset is MotionDef:
			motions[StringName(asset.resource_name)] = asset
	return motions


## One motion per authored monster animation, for the showcase AnimationPlayer.
func animation_moves() -> Array:
	var moves: Array = []
	for name in MOTIONS:
		moves.append([StringName(name), MOTIONS[name]])
	return moves


func _motion(name: StringName) -> MotionDef:
	return MOTIONS.get(name) as MotionDef


func _sample_motion(name: StringName, progress: float) -> Dictionary:
	var motion := _motion(name)
	if motion == null:
		return {}
	return RigAnim.sample_tracks(motion, clampf(progress, 0.0, 1.0) * motion.length, RigAnim.MONSTER_JOINTS)


## Returns the pose for the current attack/idle state. Subclasses override this
## to drive their own attack timeline without touching visual transforms.
func _sample_pose() -> Dictionary:
	if _attack_phase == AttackPhase.TELEGRAPH:
		return _sample_motion(_def().charge_anim, _attack_progress())
	return _sample_motion(_def().idle_anim, fposmod(_time * 0.5, 1.0))


func _attack_progress() -> float:
	if _attack_phase != AttackPhase.TELEGRAPH:
		return 0.0
	return 1.0 - clampf(_attack_clock / maxf(_def().attack_windup, 0.001), 0.0, 1.0)


func _pose_scale_multiplier() -> float:
	return 1.0


func _build_visuals() -> void:
	var visual_node := get_node_or_null(^"Visual") as Node3D
	var marker_node := get_node_or_null(^"AttackMarker") as Node3D
	if visual_node == null:
		var src := load(MODEL_SCENE).instantiate() as Node3D
		visual_node = src.get_node(^"Visual")
		marker_node = src.get_node(^"AttackMarker")
		src.remove_child(visual_node)
		visual_node.owner = null
		add_child(visual_node)
		src.remove_child(marker_node)
		marker_node.owner = null
		add_child(marker_node)
		src.free()
	_visual = visual_node
	_marker = marker_node
	_marker.visible = false
	_halo = _visual.get_node(^"Halo")
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body_mat = (_visual.get_node(^"Body").material_override as StandardMaterial3D).duplicate()
	_ink_mat = (_visual.get_node(^"Seal").material_override as StandardMaterial3D).duplicate()
	_marker_fill = _marker.get_node(^"Fill")
	_marker_ring = _marker.get_node(^"Ring")
	_marker_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker_fill_mat = (_marker_fill.material_override as StandardMaterial3D).duplicate()
	_marker_ring_mat = (_marker_ring.material_override as StandardMaterial3D).duplicate()


func _update_attack_marker() -> void:
	if _marker == null or not _marker.visible:
		return
	var progress := _attack_progress()
	var pulse := 0.5 + 0.5 * sin(_time * (11.0 + 12.0 * progress))
	var fill_radius := _def().attack_radius * lerpf(0.18, 1.0, progress)
	_marker_fill.scale = Vector3(fill_radius, 1.0, fill_radius)
	var seal_color := _def().seal_color
	_marker_fill_mat.albedo_color = Color(seal_color.r, seal_color.g, seal_color.b, 0.10 + 0.18 * progress + 0.05 * pulse)
	_marker_ring_mat.albedo_color = Color(seal_color.r, seal_color.g, seal_color.b, 0.42 + 0.28 * pulse)
	var ring_radius := (_def().attack_radius + 0.04) * (1.0 + 0.015 * pulse)
	_marker_ring.scale = Vector3(ring_radius, 1.0, ring_radius)

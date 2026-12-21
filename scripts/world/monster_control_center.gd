@tool
class_name MonsterControlCenter
extends Node3D
## Outer-ring station that switches the active training monster. Walk into the
## platform and press F to open the monster selection menu.

signal monster_changed(monster: TrainingMonster)
signal interaction_changed(can_interact: bool)

const INK := Color(0.11, 0.10, 0.09)
const PAPER := Color(0.96, 0.93, 0.86)
const ACCENT := Color(0.78, 0.14, 0.10)

@export var ink_color: Color = INK
@export var paper_color: Color = PAPER
@export var accent_color: Color = ACCENT

var monsters: Array[TrainingMonster] = []
var active_index := 0

var _menu: PauseMenu
var _player_inside := false
var _area: Area3D
var _prompt: Label3D


func _ready() -> void:
	add_to_group(&"interactable")
	_build_visuals()
	_area = Area3D.new()
	_area.name = "InteractionArea"
	_area.collision_layer = 0
	_area.collision_mask = 1
	_area.monitoring = true
	_area.monitorable = false
	add_child(_area)
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 2.35
	shape.shape = sphere
	shape.position = Vector3(0.0, 1.0, 0.0)
	_area.add_child(shape)
	_area.body_entered.connect(_on_body_entered)
	_area.body_exited.connect(_on_body_exited)


func bind_menu(menu: PauseMenu) -> void:
	_menu = menu


func set_monsters(list: Array[TrainingMonster]) -> void:
	monsters = list
	active_index = clampi(active_index, 0, maxi(0, monsters.size() - 1))
	_apply_active()


func active_monster() -> TrainingMonster:
	if active_index < 0 or active_index >= monsters.size():
		return null
	return monsters[active_index]


func select_index(index: int) -> bool:
	if index < 0 or index >= monsters.size() or index == active_index:
		return false
	active_index = index
	_apply_active()
	monster_changed.emit(active_monster())
	return true


func respawn_active() -> bool:
	var monster := active_monster()
	if monster == null:
		return false
	monster.respawn()
	return true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"interact"):
		request_interact()
		get_viewport().set_input_as_handled()


func request_interact() -> void:
	if _player_inside and _menu != null:
		_menu.open_monster_selection()


func can_interact() -> bool:
	return _player_inside and _menu != null


func _apply_active() -> void:
	for i in monsters.size():
		monsters[i].set_active(i == active_index)
	_sync_prompt()


func _sync_prompt() -> void:
	if _prompt == null:
		return
	_prompt.visible = _player_inside
	var active := active_monster()
	_prompt.text = "MONSTER CONTROL CENTER\nF: %s" % (active.display_name() if active != null else "")


func _on_body_entered(body: Node) -> void:
	if body is Player:
		_player_inside = true
		_sync_prompt()
		interaction_changed.emit(can_interact())


func _on_body_exited(body: Node) -> void:
	if body is Player:
		_player_inside = false
		_sync_prompt()
		interaction_changed.emit(can_interact())


func _build_visuals() -> void:
	var ink_mat := _material(ink_color)
	var paper_mat := _material(paper_color)
	var accent_mat := _material(accent_color)

	var platform := CylinderMesh.new()
	platform.top_radius = 1.55
	platform.bottom_radius = 1.62
	platform.height = 0.08
	platform.radial_segments = 64
	_add_mesh(platform, paper_mat, Vector3(0.0, 0.04, 0.0))

	var ring := TorusMesh.new()
	ring.inner_radius = 1.42
	ring.outer_radius = 1.54
	ring.rings = 72
	ring.ring_segments = 6
	_add_mesh(ring, ink_mat, Vector3(0.0, 0.09, 0.0))

	var core := CylinderMesh.new()
	core.top_radius = 0.22
	core.bottom_radius = 0.28
	core.height = 0.72
	core.radial_segments = 24
	_add_mesh(core, accent_mat, Vector3(0.0, 0.40, 0.0))

	for x in [-1.18, 1.18]:
		var pillar := BoxMesh.new()
		pillar.size = Vector3(0.12, 1.18, 0.12)
		_add_mesh(pillar, ink_mat, Vector3(x, 0.59, 0.0))

	_prompt = Label3D.new()
	_prompt.name = "Prompt"
	_prompt.text = "MONSTER CONTROL CENTER"
	_prompt.font_size = 44
	_prompt.pixel_size = 0.0042
	_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt.no_depth_test = true
	_prompt.outline_size = 14
	_prompt.outline_modulate = paper_color
	_prompt.position = Vector3(0.0, 2.15, 0.0)
	_prompt.visible = false
	add_child(_prompt)


func _add_mesh(mesh: Mesh, material: Material, position: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	add_child(instance)
	return instance


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.92
	material.metallic_specular = 0.08
	return material

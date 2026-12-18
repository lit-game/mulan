extends Node3D
## Wires the demo scene together: lighting angle, HUD bindings.

@onready var _player: Player = $Player
@onready var _monster: TrainingMonster = $TrainingMonster
@onready var _roaming_monster: RoamingMonster = $RoamingMonster
@onready var _monster_control_center: MonsterControlCenter = $MonsterControlCenter
@onready var _hud: Hud = $Hud/Root
@onready var _pause_menu: PauseMenu = $PauseMenu
@onready var _mobile_controls: MobileControls = $MobileControls/Root
@onready var _sun: DirectionalLight3D = $SunLight


func _ready() -> void:
	_sun.rotation_degrees = Vector3(-52.0, -34.0, 0.0)
	_hud.bind(_player, _monster)
	_pause_menu.bind(_player, _monster)
	_pause_menu.bind_monster_center(_monster_control_center)
	_mobile_controls.bind(_player, _pause_menu, _monster_control_center)
	_monster_control_center.bind_menu(_pause_menu)
	var monsters: Array[TrainingMonster] = [_monster, _roaming_monster]
	_monster_control_center.set_monsters(monsters)
	_monster_control_center.monster_changed.connect(_on_monster_changed)


func _on_monster_changed(monster: TrainingMonster) -> void:
	_hud.set_monster(monster)
	_pause_menu.set_monster(monster)

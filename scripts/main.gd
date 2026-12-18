extends Node3D
## Wires the demo scene together: lighting angle, HUD bindings.

@onready var _player: Player = $Player
@onready var _monster: TrainingMonster = $TrainingMonster
@onready var _hud: Hud = $Hud/Root
@onready var _pause_menu: PauseMenu = $PauseMenu
@onready var _sun: DirectionalLight3D = $SunLight


func _ready() -> void:
	_sun.rotation_degrees = Vector3(-52.0, -34.0, 0.0)
	_hud.bind(_player, _monster)
	_pause_menu.bind(_player, _monster)

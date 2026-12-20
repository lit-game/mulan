extends Node3D
## Wires the demo scene together: lighting angle, HUD bindings.

const SUN_MAX_ELEVATION := 52.0
const SUN_NOON_AZIMUTH := -34.0
const SUN_AZIMUTH_DEGREES_PER_HOUR := 15.0
const SUN_MAX_ENERGY := 1.15
const SUN_NOON_COLOR := Color(1.0, 0.95, 0.86)
const SUN_HORIZON_COLOR := Color(1.0, 0.56, 0.32)
const DAY_BACKGROUND_COLOR := Color(0.925, 0.895, 0.825)
const NIGHT_BACKGROUND_COLOR := Color(0.055, 0.065, 0.10)
const DAY_AMBIENT_COLOR := Color(1.0, 0.965, 0.91)
const NIGHT_AMBIENT_COLOR := Color(0.28, 0.32, 0.45)
const DAY_AMBIENT_ENERGY := 0.8
const DUSK_BRIGHTNESS := 0.62
const NIGHT_BRIGHTNESS := 0.14

@onready var _player: Player = $Player
@onready var _monster: TrainingMonster = $TrainingMonster
@onready var _roaming_monster: RoamingMonster = $RoamingMonster
@onready var _monster_control_center: MonsterControlCenter = $MonsterControlCenter
@onready var _hud: Hud = $Hud/Root
@onready var _pause_menu: PauseMenu = $PauseMenu
@onready var _mobile_controls: MobileControls = $MobileControls/Root
@onready var _world_environment: WorldEnvironment = $WorldEnvironment
@onready var _sun: DirectionalLight3D = $SunLight

var _environment: Environment
var _time_of_day := PauseMenu.DEFAULT_TIME_OF_DAY


func _ready() -> void:
	if _world_environment != null and _world_environment.environment != null:
		_world_environment.environment = _world_environment.environment.duplicate()
		_environment = _world_environment.environment
	_hud.bind(_player, _monster)
	_pause_menu.bind(_player, _monster)
	_pause_menu.bind_monster_center(_monster_control_center)
	_pause_menu.time_of_day_changed.connect(_on_time_of_day_changed)
	_mobile_controls.bind(_player, _pause_menu, _monster_control_center)
	_monster_control_center.bind_menu(_pause_menu)
	var monsters: Array[TrainingMonster] = [_monster, _roaming_monster]
	_monster_control_center.set_monsters(monsters)
	_monster_control_center.monster_changed.connect(_on_monster_changed)
	_apply_time_of_day(_pause_menu.time_of_day())


func time_of_day() -> float:
	return _time_of_day


func set_time_of_day(hours: float) -> void:
	if _pause_menu != null:
		_pause_menu.set_time_of_day(hours)
	else:
		_apply_time_of_day(hours)


func _on_time_of_day_changed(hours: float) -> void:
	_apply_time_of_day(hours)


func _apply_time_of_day(hours: float) -> void:
	_time_of_day = clampf(hours, PauseMenu.TIME_OF_DAY_MIN, PauseMenu.TIME_OF_DAY_MAX)
	var t := fposmod(_time_of_day, 24.0)
	var sun_elevation := sin((t - 6.0) / 24.0 * TAU)
	_sun.rotation_degrees = Vector3(
		-SUN_MAX_ELEVATION * sun_elevation,
		SUN_NOON_AZIMUTH + (_time_of_day - 12.0) * SUN_AZIMUTH_DEGREES_PER_HOUR,
		0.0
	)
	var day_factor := clampf(sun_elevation, 0.0, 1.0)
	_sun.light_energy = SUN_MAX_ENERGY * day_factor
	_sun.light_color = SUN_HORIZON_COLOR.lerp(SUN_NOON_COLOR, smoothstep(0.0, 0.45, day_factor))
	var brightness := lerpf(DUSK_BRIGHTNESS, 1.0, smoothstep(0.0, 0.45, sun_elevation)) if sun_elevation >= 0.0 else lerpf(DUSK_BRIGHTNESS, NIGHT_BRIGHTNESS, smoothstep(0.0, 1.0, -sun_elevation))
	_mobile_controls.set_brightness(brightness)
	if _environment != null:
		_environment.background_color = NIGHT_BACKGROUND_COLOR.lerp(DAY_BACKGROUND_COLOR, brightness)
		_environment.background_energy_multiplier = brightness
		_environment.ambient_light_color = NIGHT_AMBIENT_COLOR.lerp(DAY_AMBIENT_COLOR, brightness)
		_environment.ambient_light_energy = DAY_AMBIENT_ENERGY * brightness
		_environment.fog_light_color = _environment.background_color


func _on_monster_changed(monster: TrainingMonster) -> void:
	_hud.set_monster(monster)
	_pause_menu.set_monster(monster)

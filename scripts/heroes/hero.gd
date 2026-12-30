@abstract
class_name Hero
extends RefCounted
## Base class for playable hero kits.
##
## Player owns movement, jumping, crouching, stamina and the generic dodge
## roll. Each hero kit supplies metadata, a procedural rig and the combat
## behavior for that character. Adding a hero means adding a kit plus a row in
## HeroRegistry, without touching Player, HUD or the input map.

const T_CLOSEUP_TIME := 1.0

enum Defense { NONE, PERFECT_DODGE, DEFLECT, COUNTER }
enum Slot { Q = 0, E = 1, R = 2, T = 3 }

var player: Player
var definition: HeroDef
## Base attack value used by percentage-scaled hero moves.
var basic_attack_value: float = 10.0
var _rig: Node3D
var _t_release_active := false
var _t_release_charging := false


func attack_damage(percent: float) -> int:
	return int(round(basic_attack_value * percent))


func hero_id() -> StringName:
	return definition.id if definition != null else &""


func display_name() -> String:
	return tr(definition.display_name) if definition != null else "HERO"


func accent_color() -> Color:
	return definition.accent_color if definition != null else Color(0.80, 0.60, 0.18)


func create_rig() -> Node3D:
	if definition != null and definition.rig_script != null:
		return definition.rig_script.new() as Node3D
	return StickmanRig.new()


func on_equip(rig: Node3D) -> void:
	_rig = rig


func on_unequip() -> void:
	_rig = null


func tick(_delta: float) -> void:
	pass


func update_rig() -> void:
	pass


func on_attack_pressed() -> void:
	pass


func on_attack_released() -> void:
	pass


## Return true when the hero consumed the jump press (e.g. Tackle).
func on_jump_pressed() -> bool:
	return false


func on_slot_pressed(slot: int) -> void:
	match slot:
		Slot.Q:
			_press_q()
		Slot.E:
			_press_e()
		Slot.R:
			_press_r()
		Slot.T:
			press_t()


func _press_q() -> void:
	pass


func _press_e() -> void:
	pass


func _press_r() -> void:
	pass


func press_t() -> void:
	if player != null and player.get_state() == Player.State.FREE:
		start_t_release()


func on_slot_released(_slot: int) -> void:
	pass


func t_closeup_pose() -> StringName:
	return &"charging"


func start_t_release() -> void:
	if _t_release_active:
		return
	_t_release_active = true
	_t_release_charging = true
	_on_t_release_started()
	if player != null:
		player.start_t_closeup()


func finish_t_release() -> void:
	_t_release_active = false
	_t_release_charging = false


func is_t_release_active() -> bool:
	return _t_release_active


func is_t_release_charging() -> bool:
	return _t_release_charging


func tick_t_release() -> void:
	if not _t_release_charging or player == null or player.is_t_closeup_active():
		return
	_t_release_charging = false
	if player.get_state() != Player.State.FREE or not _start_t_release_action():
		finish_t_release()


func _on_t_release_started() -> void:
	pass


func _start_t_release_action() -> bool:
	return false


func on_roll_buffered() -> void:
	pass


func on_roll_started() -> void:
	pass


func on_roll_finished() -> void:
	pass


func on_player_died() -> void:
	pass


## Move definition shown by Player.active_skill() while in State.ATTACK.
func active_move() -> Object:
	return null


func can_start_buffered_roll() -> bool:
	return player.get_state() == Player.State.FREE


## True while the current state accepts a roll-cancel press into its buffer.
func can_buffer_roll() -> bool:
	return can_start_buffered_roll()


func is_action_invulnerable() -> bool:
	return _t_release_active or (player != null and player.is_t_closeup_active())


## True while the hero holds the player in place (e.g. charging a heavy Q).
func is_rooted() -> bool:
	return false


## True while an active move is discharging; independent projectile effects do not count.
func ignores_gravity() -> bool:
	return active_move() != null


func defense_against(_center: Vector3) -> int:
	return Defense.NONE


func on_perfect_dodge(_center: Vector3) -> void:
	pass


func on_deflect(_center: Vector3) -> void:
	pass


func on_counter(_center: Vector3) -> void:
	pass


func on_hit_by_enemy(_center: Vector3) -> void:
	pass


func get_damage_reduction() -> float:
	return 0.0


func has_super_armor() -> bool:
	return false


func hints() -> Array:
	return []


@abstract
func draw_resource_hud(_hud: Control, _width: float, _height: float) -> bool


## Presentation snapshot consumed by the HUD. Heroes can override any field.
func snapshot() -> Dictionary:
	return {
		"id": hero_id(),
		"name": display_name(),
		"accent": accent_color(),
		"form": "",
		"status": "",
		"bars": [],
		"pips": {},
		"slots": [],
		"charge": {},
		"hints": hints(),
	}

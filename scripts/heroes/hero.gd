@abstract
class_name Hero
extends RefCounted
## Base class for playable hero kits.
##
## Player owns movement, jumping, crouching, stamina and the generic dodge
## roll. Each hero kit supplies metadata, a procedural rig and the combat
## behavior for that character. Adding a hero means adding a kit plus a row in
## HeroRegistry, without touching Player, HUD or the input map.

enum Defense { NONE, PERFECT_DODGE, DEFLECT, COUNTER }
enum Slot { Q = 0, E = 1, R = 2, T = 3 }

var player: Player
var _rig: Node3D


func hero_id() -> StringName:
	return &""


func display_name() -> String:
	return "HERO"


func accent_color() -> Color:
	return Color(0.80, 0.60, 0.18)


func create_rig() -> Node3D:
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


func on_slot_pressed(_slot: int) -> void:
	pass


func on_slot_released(_slot: int) -> void:
	pass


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
	return false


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

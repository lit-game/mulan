@tool
class_name HeroShowcase
extends Node3D

var _hero: HeroDef
var _form: StringName = &""
var _pose: StringName = &""
var _preview: HeroPreview

@export var heroes: Array[HeroDef] = []
@export var active_hero: HeroDef:
	get:
		return _hero
	set(value):
		_hero = value
		_apply()

@export var form: StringName:
	get:
		return _form
	set(value):
		_form = value
		_apply()

@export var pose: StringName:
	get:
		return _pose
	set(value):
		_pose = value
		_apply()


func _ready() -> void:
	if heroes.is_empty():
		heroes.assign(HeroRegistry.heroes)
	if _hero == null:
		_hero = HeroRegistry.definition(HeroRegistry.default_id)
	_apply()


func _apply() -> void:
	if _preview == null:
		_preview = get_node_or_null(^"Preview") as HeroPreview
	if _preview == null or _hero == null:
		return
	_preview.set_preview(_hero, _form, _pose)

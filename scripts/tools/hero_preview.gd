@tool
class_name HeroPreview
extends Node3D

var _hero: HeroDef

@export var hero: HeroDef:
	get:
		return _hero
	set(value):
		_hero = value
		if is_inside_tree():
			_rebuild()

@export var form: StringName = &""
@export var pose: StringName = &""


func _ready() -> void:
	_rebuild()


func set_preview(next_hero: HeroDef, next_form: StringName, next_pose: StringName) -> void:
	_hero = next_hero
	form = next_form
	pose = next_pose
	_rebuild()


func _rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	if _hero == null or _hero.rig_script == null:
		return
	var rig := _hero.rig_script.new() as Node3D
	if rig == null:
		return
	add_child(rig)
	if form != &"" and rig.has_method(&"set_form"):
		rig.call(&"set_form", form)
	if pose != &"" and rig.has_method(&"set_pose"):
		rig.call(&"set_pose", pose)

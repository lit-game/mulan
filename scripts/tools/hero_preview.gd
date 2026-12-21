@tool
class_name HeroPreview
extends Node3D

const ANIM_DIR := "res://resources/motions/mulan"

var _hero: HeroDef
var _rebuilt := false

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
	_populate_animations()
	_rebuild()


func set_preview(next_hero: HeroDef, next_form: StringName, next_pose: StringName) -> void:
	_hero = next_hero
	form = next_form
	pose = next_pose
	_rebuilt = false
	_rebuild()


func _rebuild() -> void:
	if _rebuilt:
		return
	_rebuilt = true
	for child in get_children():
		if child is AnimationPlayer:
			continue
		remove_child(child)
		child.queue_free()
	if _hero == null or _hero.rig_script == null:
		return
	var rig := _hero.rig_script.new() as Node3D
	if rig == null:
		return
	rig.name = &"Rig"
	rig._built = true
	add_child(rig)
	if rig.has_method(&"_build_mulan"):
		rig.call(&"_build_mulan")
	elif rig.has_method(&"_build"):
		rig.call(&"_build")
	if rig.has_method(&"set_form"):
		rig.call(&"set_form", form if form != &"" else &"light")
	if rig.has_method(&"set_pose"):
		rig.call(&"set_pose", pose if pose != &"" else &"idle_light")
	rig._current = rig._target.duplicate(true)
	rig._current_pos = rig._target_pos
	if rig.has_method(&"_apply"):
		rig.call(&"_apply")
	var ap := get_node_or_null(^"MotionAnim") as AnimationPlayer
	if ap != null:
		rig._anim_driven = true
		if ap.get_animation_list().size() > 0:
			ap.play(ap.get_animation_list()[0])


func _populate_animations() -> void:
	var ap := get_node_or_null(^"MotionAnim") as AnimationPlayer
	if ap == null:
		return
	var lib := AnimationLibrary.new()
	var dir := DirAccess.open(ANIM_DIR)
	if dir == null:
		return
	dir.list_dir_begin()
	var file := dir.get_next()
	while file != "":
		if file.get_extension() == "anim":
			var anim: Animation = load("%s/%s" % [ANIM_DIR, file])
			if anim != null:
				lib.add_animation(file.get_basename(), anim)
		file = dir.get_next()
	dir.list_dir_end()
	if lib.get_animation_list().size() > 0:
		ap.add_animation_library(&"", lib)

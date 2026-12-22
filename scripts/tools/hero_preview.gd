@tool
class_name HeroPreview
extends Node3D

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
	var ap := get_node_or_null(^"MotionAnim") as AnimationPlayer
	if ap != null:
		_clear_animations(ap)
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
	if ap != null:
		_populate_animations(ap, rig)
		rig._anim_driven = true
		_play_default_animation(ap)


func _clear_animations(ap: AnimationPlayer) -> void:
	ap.stop()
	for lib_name in ap.get_animation_library_list():
		ap.remove_animation_library(lib_name)


## Adds every pose and motion resource exposed by the rig to the AnimationPlayer
## so the Animation panel lists all of them.
func _populate_animations(ap: AnimationPlayer, rig: Node3D) -> void:
	if not rig.has_method(&"animation_dirs"):
		return
	var lib := AnimationLibrary.new()
	var seen: Dictionary = {}
	for dir_path in rig.call(&"animation_dirs"):
		for path in RigAnim.list_tres_paths(dir_path):
			var asset = load(path)
			if asset is Animation:
				var anim_name := StringName(asset.resource_name) if asset.resource_name != "" else StringName(path.get_file().get_basename())
				if not seen.has(anim_name):
					seen[anim_name] = true
					lib.add_animation(anim_name, asset)
	if lib.get_animation_list().size() > 0:
		ap.add_animation_library(&"", lib)


func _play_default_animation(ap: AnimationPlayer) -> void:
	if pose != &"" and ap.has_animation(pose):
		ap.play(pose)
	elif ap.get_animation_list().size() > 0:
		ap.play(ap.get_animation_list()[0])

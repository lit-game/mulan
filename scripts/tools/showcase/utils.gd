@tool
@abstract
class_name ShowcaseUtils
extends Node3D

var _hero := HeroRegistry.definition(HeroRegistry.default_id)

var _rebuilt := false
var _rig: Node3D
var _ui: CanvasLayer

var _hero_opt: OptionButton

class Item:
	var opt: OptionButton
	var name: StringName
	var show_ui_ge: int
	var utils: ShowcaseUtils
	func _init(utils_: ShowcaseUtils, name_: StringName, show_ui_ge_ := 0) -> void:
		self.name = name_
		self.show_ui_ge = show_ui_ge_
		self.utils = utils_
	var _val: StringName
	func _set_hero(h: HeroDef) -> void:
		_val = h.get("default_"+String(name))
		assert(_val != null)
	var val: StringName:
		get: return _val
		set(v):
			_val = v
			utils._queue_rebuild()

	var names: Array[StringName]:
		get:
			var meth_name: StringName = name+"_names"
			var _rig := utils._rig
			if _rig.has_method(meth_name):
				return _rig.call(meth_name)
			return []

@abstract
func get_pose_item() -> Item

@abstract
func get_items() -> Array[Item]

func add_item(name: StringName) -> void:
	get_items().append(Item.new(self, name))

func _set_hero(h: CharacterDef) -> void:
	assert(h != null)
	_hero = h
	for i in get_items():
		i._set_hero(h)


func _ready() -> void:
	_set_hero(_hero)
	_build_ui()
	_rebuild()


## Exposes hero/form/pose as inspector dropdowns whose items come from the
## roster and the active rig, so they can be changed in the editor without
## running the scene.
var hero: StringName:
	get: return _hero.id
	set(v): _set_hero_by_id(v)

func _get(k: StringName):
	for i in get_items():
		if i.name == k: return i.val
	return null
func _set(k: StringName, v: Variant) -> bool:
	for i in get_items():
		if i.name == k:
			i.val = v
			return true
	return false

func _get_property_list() -> Array[Dictionary]:
	var props: Array[Dictionary] = []
	var hero_ids := PackedStringArray()
	for hero_def in HeroRegistry.heroes:
		hero_ids.append(String(hero_def.id))
	var add_item = func(name_: String, hint: String) -> void:
		props.append({
			"name": name_,
			"type": TYPE_STRING_NAME,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": hint,
			"usage": PROPERTY_USAGE_DEFAULT,
		})

	add_item.call("hero", ",".join(hero_ids))
	for i in get_items():
		var names = i.names
		if names.size() > i.show_ui_ge:
			add_item.call(i.name, _enum_hint(names))
	return props


func _enum_hint(values: Array) -> String:
	var parts := PackedStringArray()
	for value in values:
		parts.append(String(value))
	return ",".join(parts)


func _queue_rebuild() -> void:
	if is_inside_tree():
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
		if child is AnimationPlayer or child == _ui:
			continue
		remove_child(child)
		child.queue_free()
	var rig := _hero.rig_script.new() as Node3D
	if rig == null:
		_rig = null
		return
	_rig = rig
	rig.name = &"Rig"
	rig._built = true
	add_child(rig)
	if rig.has_method(&"_build_mulan"):
		rig.call(&"_build_mulan")
	elif rig.has_method(&"_build"):
		rig.call(&"_build")
	for i in get_items():
		var name_ := "set_" + i.name
		if rig.has_method(name_):
			rig.call(name_, i.val)
	rig._current = rig._target.duplicate(true)
	rig._current_pos = rig._target_pos
	if rig.has_method(&"_apply"):
		rig.call(&"_apply")
	if ap != null:
		_populate_animations(ap, rig)
		rig._anim_driven = true
		_play_default_animation(ap)
	_refresh_widgets()


func _clear_animations(ap: AnimationPlayer) -> void:
	ap.stop()
	for lib_name in ap.get_animation_library_list():
		ap.remove_animation_library(lib_name)


## Adds one animation per move to the AnimationPlayer, named by move id and
## referencing the move's existing pose/motion resource (no duplicated data).
func _populate_animations(ap: AnimationPlayer, rig: Node3D) -> void:
	if not rig.has_method(&"animation_moves"):
		return
	var lib := AnimationLibrary.new()
	for entry in rig.call(&"animation_moves"):
		lib.add_animation(entry[0], entry[1])
	if lib.get_animation_list().size() > 0:
		ap.add_animation_library(&"", lib)


func _resolve_hero(value: Variant) -> HeroDef:
	if value is HeroDef:
		return value
	var key := String(value)
	for hero_def in HeroRegistry.heroes:
		if String(hero_def.id) == key or hero_def.display_name == key:
			return hero_def
	assert(false, "unreachable")
	return null


func _play_default_animation(ap: AnimationPlayer) -> void:
	var _pose_item := get_pose_item()
	if _pose_item == null: return
	var default_pose := _pose_item.val
	if default_pose != &"" and ap.has_animation(default_pose):
		ap.play(default_pose)
	elif ap.get_animation_list().size() > 0:
		ap.play(ap.get_animation_list()[0])


## Runtime/game-view overlay; the inspector dropdowns cover editor-time selection.
func _build_ui() -> void:
	if _ui != null:
		return
	_ui = CanvasLayer.new()
	_ui.name = &"PreviewUI"
	_ui.layer = 10
	add_child(_ui)
	var box := VBoxContainer.new()
	box.name = &"Box"
	box.set_anchors_preset(Control.PRESET_TOP_LEFT)
	box.offset_left = 12.0
	box.offset_top = 12.0
	box.offset_right = 240.0
	box.offset_bottom = 180.0
	box.add_theme_constant_override(&"separation", 4)
	_ui.add_child(box)
	_hero_opt = _add_row(box, "Hero")
	for i in get_items():
		i.opt = _add_row(box, i.name)

func _add_row(box: VBoxContainer, label_text: String) -> OptionButton:
	var label := Label.new()
	label.text = label_text
	box.add_child(label)
	var opt := OptionButton.new()
	opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(opt)
	return opt


func _populate_heroes() -> void:
	_hero_opt.clear()
	for i in HeroRegistry.heroes.size():
		_hero_opt.add_item(HeroRegistry.heroes[i].display_name, i)
	var idx := HeroRegistry.heroes.find(_hero)
	if idx >= 0:
		_hero_opt.select(idx)


## Repopulates the form/pose lists from the built rig and syncs the selection.
func _refresh_widgets() -> void:
	_populate_heroes()

	for it in get_items():
		it.opt.clear()
		for n in it.names:
			it.opt.add_item(n)

		var cur := it.val
		var idx := -1
		for i in it.opt.item_count:
			if StringName(it.opt.get_item_text(i)) == cur:
				idx = i
				break
		if idx >= 0:
			it.opt.select(idx)


func _set_hero_by_id(id: StringName) -> void:
	var h := HeroRegistry.definition(id)
	_set_hero(h)
	_rebuilt = false
	_rebuild()

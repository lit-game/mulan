@tool
@abstract
class_name CharacterShowcase
extends Node3D
## Shared showcase scaffold for heroes and monsters: the active character is
## auto-discovered and selectable via an inspector dropdown and a runtime
## overlay; rig subclasses add form/pose items.

var _character: CharacterDef
var _rebuilt := false
var _rig: Node3D
var _ui: CanvasLayer
var _character_opt: OptionButton

class Item:
	var opt: OptionButton
	var name: StringName
	var show_ui_ge: int
	var utils: CharacterShowcase
	func _init(utils_: CharacterShowcase, name_: StringName, show_ui_ge_ := 0) -> void:
		self.name = name_
		self.show_ui_ge = show_ui_ge_
		self.utils = utils_
	var _val: StringName
	var val: StringName:
		get: return _val
		set(v):
			_val = v
			utils._queue_rebuild()

	var names: Array[StringName]:
		get:
			var meth_name: StringName = name + "_names"
			var _rig := utils._rig
			if _rig != null and _rig.has_method(meth_name):
				return _rig.call(meth_name)
			return []

@abstract
func get_items() -> Array[Item]

@abstract
func _default_character() -> CharacterDef

@abstract
func _characters() -> Array[CharacterDef]


func _init() -> void:
	_character = _default_character()


func _ready() -> void:
	_sync_item_defaults()
	_build_ui()
	_rebuild()


## The selected character id; inspector dropdown and runtime overlay target.
var character: StringName:
	get: return _character.id
	set(v): _set_character_by_id(v)


func _sync_item_defaults() -> void:
	for i in get_items():
		i._val = _character.get("default_" + String(i.name))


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


## Exposes character/form/pose as inspector dropdowns whose items come from the
## registry and the active rig, so they can be changed in the editor without
## running the scene.
func _get_property_list() -> Array[Dictionary]:
	var props: Array[Dictionary] = []
	var character_ids := PackedStringArray()
	for character_def in _characters():
		character_ids.append(String(character_def.id))
	var add_item = func(name_: String, hint: String) -> void:
		props.append({
			"name": name_,
			"type": TYPE_STRING_NAME,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": hint,
			"usage": PROPERTY_USAGE_DEFAULT,
		})

	add_item.call("character", ",".join(character_ids))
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
	if _character is MonsterDef:
		var monster := load(TrainingMonster.MODEL_SCENE).instantiate() as TrainingMonster
		monster.definition = _character
		monster.name = &"Rig"
		add_child(monster)
		_rig = monster
		if ap != null:
			_populate_animations(ap, monster)
			monster._anim_driven = true
			_play_default_animation(ap)
		_refresh_widgets()
		return
	var rig := _character.rig_script.new() as Node3D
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


func _resolve_character(value: Variant) -> CharacterDef:
	if value is CharacterDef:
		return value
	var key := String(value)
	for character_def in _characters():
		if String(character_def.id) == key or character_def.display_name == key:
			return character_def
	assert(false, "unknown character: %s" % key)
	return _default_character()


func _play_default_animation(ap: AnimationPlayer) -> void:
	for i in get_items():
		if i.name != &"pose":
			continue
		var default_pose := i.val
		if default_pose != &"" and ap.has_animation(default_pose):
			ap.play(default_pose)
		elif ap.get_animation_list().size() > 0:
			ap.play(ap.get_animation_list()[0])
		return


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
	_character_opt = _add_row(box, "Character")
	_character_opt.item_selected.connect(_on_character_selected)
	for i in get_items():
		i.opt = _add_row(box, i.name)
		i.opt.item_selected.connect(_on_item_selected.bind(i))


func _on_character_selected(index: int) -> void:
	var characters := _characters()
	if index < 0 or index >= characters.size():
		return
	_set_character_by_id(characters[index].id)


func _on_item_selected(index: int, item: Item) -> void:
	item.val = StringName(item.opt.get_item_text(index))


func _add_row(box: VBoxContainer, label_text: String) -> OptionButton:
	var label := Label.new()
	label.text = label_text
	box.add_child(label)
	var opt := OptionButton.new()
	opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(opt)
	return opt


func _populate_characters() -> void:
	_character_opt.clear()
	var characters := _characters()
	for i in characters.size():
		_character_opt.add_item(characters[i].display_name, i)
	var idx := characters.find(_character)
	if idx >= 0:
		_character_opt.select(idx)


## Repopulates the character/item lists from the registry and built rig.
func _refresh_widgets() -> void:
	_populate_characters()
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


func _set_character_by_id(id: StringName) -> void:
	_character = _resolve_character(id)
	_sync_item_defaults()
	_rebuilt = false
	_rebuild()
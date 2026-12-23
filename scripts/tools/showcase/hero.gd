@tool
class_name HeroPreview
extends CharacterShowcase
## Editable hero rig preview: hero/form/pose are inspector dropdowns (and a
## runtime overlay); the active hero defaults to the registry default and the
## roster is auto-discovered.

var _pose_item_ := Item.new(self, &"pose")

var _items_: Array[Item] = [
	Item.new(self, &"form"),
	_pose_item_,
]

func get_items() -> Array[Item]: return _items_

func _default_character() -> CharacterDef:
	return HeroRegistry.definition(HeroRegistry.default_id)

func _characters() -> Array[CharacterDef]:
	var result: Array[CharacterDef] = []
	result.assign(HeroRegistry.heroes)
	return result
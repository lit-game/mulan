@tool
class_name HeroPreview
extends ShowcaseUtils
## Editable hero rig preview: hero/form/pose are inspector dropdowns (and a
## runtime overlay); the active hero defaults to the registry default and the
## roster is auto-discovered.

var _pose_item_ := Item.new(self, &"pose")
func get_pose_item() -> Item: return _pose_item_

var _items_: Array[Item] = [
	Item.new(self, &"form"),
	_pose_item_,
]

func get_items() -> Array[Item]: return _items_

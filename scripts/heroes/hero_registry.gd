class_name HeroRegistry
extends RefCounted
## Ordered roster of playable hero kits.

const DEFAULT_ID := &"mulan"
const ORDER: Array[StringName] = [&"mulan", &"swordsman"]


static func ids() -> Array[StringName]:
	return ORDER.duplicate()


static func default_id() -> StringName:
	return DEFAULT_ID


static func has(id: StringName) -> bool:
	return ORDER.has(id)


static func index_of(id: StringName) -> int:
	return ORDER.find(id)


static func id_for_index(index: int) -> StringName:
	if index < 0 or index >= ORDER.size():
		return &""
	return ORDER[index]


static func create(id: StringName) -> Hero:
	match id:
		&"mulan":
			return MulanHero.new()
		&"swordsman":
			return SwordsmanHero.new()
	push_error("Unknown hero id: %s" % id)
	return null

@tool
class_name MonsterRegistry
extends RefCounted
## Ordered roster of monster definitions, auto-discovered from resources/monsters.

const default_id: StringName = &"training"

const DIR := "res://resources/monsters"


static func _discover() -> Array[MonsterDef]:
	var result: Array[MonsterDef] = []
	for asset in CharacterDiscover.new(DIR).discover():
		if asset is MonsterDef:
			result.append(asset)
	return result


static var _monsters_val: Array[MonsterDef] = []
static var monsters: Array[MonsterDef]:
	get:
		if _monsters_val.is_empty():
			_monsters_val = _discover()
		return _monsters_val


static func ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for monster in monsters:
		result.append(monster.id)
	return result


static func has(id: StringName) -> bool:
	for monster in monsters:
		if monster.id == id:
			return true
	return false


static func definition(id: StringName) -> MonsterDef:
	for monster in monsters:
		if monster.id == id:
			return monster
	return null
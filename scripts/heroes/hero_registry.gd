@tool
class_name HeroRegistry
extends RefCounted
## Ordered roster of playable hero kits.

const default_id: StringName = &"mulan"

const DIR := "res://resources/heroes"


static func _discover() -> Array[HeroDef]:
	# gdscript lacks list comprehension...
	#  and Array type cast did not works
	var result: Array[HeroDef] = []
	for asset in CharacterDiscover.new(DIR).discover():
		assert(asset is HeroDef)
		result.append(asset)
	return result


static var _heroes_val: Array[HeroDef] = []
static var heroes: Array[HeroDef]:
	get:
		if _heroes_val.is_empty():
			_heroes_val = _discover()
		return _heroes_val


static func ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for hero in heroes:
		result.append(hero.id)
	return result


static func has(id: StringName) -> bool:
	for hero in heroes: if hero.id == id: return true
	return false


static func definition(id: StringName) -> HeroDef:
	for hero in heroes:
		if hero.id == id:
			return hero
	return null

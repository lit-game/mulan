@tool
class_name HeroRegistry
extends RefCounted
## Ordered roster of playable hero kits.

const default_id: StringName = &"mulan"

const DIR := "res://resources/heroes"


class HeroCatalog:
	static func discover() -> Array[HeroDef]:
		var heroes: Array[HeroDef] = []
		for path in RigAnim.list_tres_paths(DIR):
			var asset = load(path)
			assert(asset is HeroDef)
			heroes.append(asset)
		heroes.sort_custom(func(a: HeroDef, b: HeroDef) -> bool: return String(a.id) < String(b.id))
		return heroes


static var _heroes_val := HeroCatalog.discover()
static var heroes: Array[HeroDef]:
	get:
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

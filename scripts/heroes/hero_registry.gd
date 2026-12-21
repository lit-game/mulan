class_name HeroRegistry
extends RefCounted
## Ordered roster of playable hero kits.

const DEFAULT_ID := &"mulan"
const ORDER: Array[StringName] = [&"mulan", &"swordsman"]
const ROSTER_PATH := "res://resources/heroes/hero_roster.tres"

static var _roster: HeroRoster = _load_roster()


static func ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for hero in _heroes():
		result.append(hero.id)
	return result


static func default_id() -> StringName:
	if _roster != null and _roster.default_id != &"":
		return _roster.default_id
	return DEFAULT_ID


static func has(id: StringName) -> bool:
	return ids().has(id)


static func index_of(id: StringName) -> int:
	return ids().find(id)


static func id_for_index(index: int) -> StringName:
	var ids := ids()
	if index < 0 or index >= ids.size():
		return &""
	return ids[index]


static func definition(id: StringName) -> HeroDef:
	for hero in _heroes():
		if hero.id == id:
			return hero
	return null


static func create(id: StringName) -> Hero:
	var hero := definition(id)
	if hero != null and hero.kit_script != null:
		return hero.kit_script.new() as Hero
	match id:
		&"mulan":
			return MulanHero.new()
		&"swordsman":
			return SwordsmanHero.new()
	push_error("Unknown hero id: %s" % id)
	return null


static func _load_roster() -> HeroRoster:
	if not ResourceLoader.exists(ROSTER_PATH):
		return null
	var resource: Variant = load(ROSTER_PATH)
	return resource as HeroRoster


static func _heroes() -> Array[HeroDef]:
	if _roster == null:
		return []
	return _roster.heroes
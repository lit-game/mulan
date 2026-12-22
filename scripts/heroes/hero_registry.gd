class_name HeroRegistry
extends RefCounted
## Ordered roster of playable hero kits.

const ROSTER_PATH := "res://resources/heroes/hero_roster.tres"

static var _roster_val: HeroRoster = _load_roster()
static var _roster: HeroRoster:
	get:
		if Engine.is_editor_hint():
			if _roster_val == null:
				_roster_val = _load_roster()
		return _roster_val

static func ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for hero in _heroes():
		result.append(hero.id)
	return result


static func default_id() -> StringName:
	return _roster.default_id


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


static func _load_roster() -> HeroRoster:
	assert(ResourceLoader.exists(ROSTER_PATH))
	var roster := load(ROSTER_PATH) as HeroRoster
	HeroCatalog.fill(roster)
	return roster


static func _heroes() -> Array[HeroDef]:
	return _roster.heroes
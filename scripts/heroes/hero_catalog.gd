class_name HeroCatalog
extends RefCounted
## Single source of truth for the playable hero roster: discovers every
## HeroDef in resources/heroes/, ordered by id, and fills rosters on demand.

const DIR := "res://resources/heroes"


static func discover() -> Array[HeroDef]:
	var heroes: Array[HeroDef] = []
	for path in RigAnim.list_tres_paths(DIR):
		var asset: Variant = load(path)
		if asset is HeroDef:
			heroes.append(asset)
	heroes.sort_custom(func(a: HeroDef, b: HeroDef) -> bool: return String(a.id) < String(b.id))
	return heroes


static func fill(roster: HeroRoster) -> void:
	if roster != null and roster.heroes.is_empty():
		roster.heroes = discover()
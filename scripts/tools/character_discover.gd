class_name CharacterDiscover
extends RefCounted
## Discovers CharacterDef resources in a directory, ordered by id.

var DIR: String


func _init(d: String) -> void:
	DIR = d


func discover() -> Array[CharacterDef]:
	var result: Array[CharacterDef] = []
	for path in RigAnim.list_tres_paths(DIR):
		var asset: Variant = load(path)
		assert(asset is CharacterDef)
		result.append(asset)
	result.sort_custom(func(a: CharacterDef, b: CharacterDef) -> bool: return String(a.id) < String(b.id))
	return result

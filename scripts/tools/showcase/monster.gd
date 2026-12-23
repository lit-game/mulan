@tool
class_name MonsterPreview
extends CharacterShowcase
## Editable monster preview: monsters are auto-discovered from
## resources/monsters and selectable via the inspector dropdown / runtime
## overlay, mirroring the hero showcase.

func get_items() -> Array[Item]:
	return []

func _default_character() -> CharacterDef:
	return MonsterRegistry.definition(MonsterRegistry.default_id)

func _characters() -> Array[CharacterDef]:
	var result: Array[CharacterDef] = []
	result.assign(MonsterRegistry.monsters)
	return result
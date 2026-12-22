class_name HeroRoster
extends Resource
## Holds the playable hero roster. Heroes are auto-discovered from
## resources/heroes/ by HeroRegistry; this resource only carries the default.

@export var heroes: Array[HeroDef] = []
@export var default_id: StringName = &"mulan"

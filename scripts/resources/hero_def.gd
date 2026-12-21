class_name HeroDef
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export var accent_color: Color = Color.WHITE
@export var kit_script: Script
@export var rig_script: Script
@export var summary: String = ""
@export var moves: Array[MoveDef] = []
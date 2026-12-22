class_name HeroDef
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export var accent_color: Color = Color.WHITE
@export var kit_script: Script
@export var rig_script: Script
@export var summary: String = ""
@export var moves: Array[MoveDef] = []
## Default stance shown when a preview/showcase does not override it.
@export var default_form: StringName = &""
@export var default_pose: StringName = &""

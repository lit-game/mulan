@tool
class_name CharacterRig
extends Node3D
## Common rig base: joint registry, active pose, and the crouch-aware weapon
## visibility shared by every character rig.

var _joints: Dictionary = {}
var _active_pose: StringName = &""


## True while a crouch stance pose is active.
func _is_crouch_pose() -> bool:
	return _active_pose == &"crouch_idle" or _active_pose == &"crouch_run"


## Hides the weapon joints while crouching; they reappear when standing.
func _update_weapon_visibility() -> void:
	if not _joints.has(&"weapon"):
		return
	_joints[&"weapon"].visible = not _is_crouch_pose()
class_name RigAnim
extends Animation
## Shared base for rig pose/motion animations.
##
## Rotation tracks store joint angles in radians under `<joint path>:rotation`;
## the hips offset uses a single `TYPE_POSITION_3D` track. Sampling converts the
## tracks back to the Euler degrees the rigs operate in.

const JOINT_PATHS := {
	&"hips": "Rig/Spin/hips",
	&"chest": "Rig/Spin/hips/chest",
	&"head": "Rig/Spin/hips/chest/head",
	&"arm_l": "Rig/Spin/hips/chest/arm_l",
	&"elbow_l": "Rig/Spin/hips/chest/arm_l/elbow_l",
	&"arm_r": "Rig/Spin/hips/chest/arm_r",
	&"elbow_r": "Rig/Spin/hips/chest/arm_r/elbow_r",
	&"leg_l": "Rig/Spin/hips/leg_l",
	&"knee_l": "Rig/Spin/hips/leg_l/knee_l",
	&"leg_r": "Rig/Spin/hips/leg_r",
	&"knee_r": "Rig/Spin/hips/leg_r/knee_r",
	&"weapon": "Rig/Spin/hips/chest/arm_r/elbow_r/weapon",
	&"weapon_l": "Rig/Spin/hips/chest/arm_l/elbow_l/weapon_l",
	&"heavy_weapon": "Rig/Spin/hips/chest/arm_r/elbow_r/heavy_weapon",
}


func rig_id() -> StringName:
	return StringName(resource_name)


## Lists .tres resource paths in a directory using the resource filesystem, so
## exported remaps resolve to their canonical resource names.
static func list_tres_paths(dir_path: String) -> Array[String]:
	var paths: Array[String] = []
	for file in ResourceLoader.list_directory(dir_path):
		if file.get_extension() == "tres":
			paths.append(dir_path.path_join(file))
	return paths


func sample(time: float) -> Dictionary:
	return sample_tracks(self, time)


## Samples an Animation using only native Animation APIs, so it is safe to call
## during static initialization in the editor before script methods are attached.
static func sample_tracks(anim: Animation, time: float) -> Dictionary:
	var joints: Dictionary = {}
	for joint in JOINT_PATHS:
		var track := _find_rotation_track(anim, joint)
		if track < 0:
			joints[joint] = Vector3.ZERO
			continue
		var rad: Vector3 = anim.value_track_interpolate(track, time)
		joints[joint] = Vector3(rad_to_deg(rad.x), rad_to_deg(rad.y), rad_to_deg(rad.z))
	var pos_track := _find_position_track(anim)
	joints[&"hips_pos"] = anim.position_track_interpolate(pos_track, time) if pos_track >= 0 else Vector3.ZERO
	return joints


static func _find_rotation_track(anim: Animation, joint: StringName) -> int:
	var suffix := "%s:rotation" % JOINT_PATHS[joint]
	for i in anim.get_track_count():
		if String(anim.track_get_path(i)) == suffix:
			return i
	return -1


static func _find_position_track(anim: Animation) -> int:
	for i in anim.get_track_count():
		if anim.track_get_type(i) == Animation.TYPE_POSITION_3D:
			return i
	return -1

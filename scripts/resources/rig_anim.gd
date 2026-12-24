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

## Monster model joints: the cylinder visual plus the floating seal halo.
const MONSTER_JOINTS := {
	&"visual": "Rig/Visual",
	&"halo": "Rig/Visual/Halo",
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
## [param joints] selects the joint set (defaults to the hero rig joints);
## monster motions pass `RigAnim.MONSTER_JOINTS`.
static func sample_tracks(anim: Animation, time: float, joints: Dictionary = JOINT_PATHS) -> Dictionary:
	var sampled: Dictionary = {}
	for joint in joints:
		var track := _find_rotation_track(anim, joint, joints)
		if track < 0:
			sampled[joint] = Vector3.ZERO
			continue
		var rad: Vector3 = anim.value_track_interpolate(track, time)
		sampled[joint] = Vector3(rad_to_deg(rad.x), rad_to_deg(rad.y), rad_to_deg(rad.z))
	var pos_track := _find_position_track(anim)
	sampled[&"hips_pos"] = anim.position_track_interpolate(pos_track, time) if pos_track >= 0 else Vector3.ZERO
	return sampled


static func _find_rotation_track(anim: Animation, joint: StringName, joints: Dictionary = JOINT_PATHS) -> int:
	var suffix := "%s:rotation" % joints[joint]
	for i in anim.get_track_count():
		if String(anim.track_get_path(i)) == suffix:
			return i
	return -1


static func _find_position_track(anim: Animation) -> int:
	for i in anim.get_track_count():
		if anim.track_get_type(i) == Animation.TYPE_POSITION_3D:
			return i
	return -1


## Builds a multi-key motion at runtime from a single-key pose and a move's
## timing, so move motions stay derived from the pose resource (no baked copy).
static func build_move_motion(move_id: StringName, pose: Animation, duration: float, windup: float, joints: Array = []) -> MotionDef:
	var joint_set: Dictionary = JOINT_PATHS
	var motion := MotionDef.new()
	motion.resource_name = String(move_id)
	motion.length = duration
	motion.impact_u = clampf(windup / maxf(duration, 0.001), 0.0, 1.0)
	var sampled: Dictionary = sample_tracks(pose, 0.0, joint_set)
	var times: PackedFloat32Array = PackedFloat32Array([0.0, windup, duration]) if windup > 0.0 and duration > windup else PackedFloat32Array([0.0, duration])
	var joint_names: Array = joints if not joints.is_empty() else JOINT_PATHS.keys()
	for joint in joint_names:
		var track := motion.add_track(Animation.TYPE_VALUE)
		motion.track_set_path(track, NodePath("%s:rotation" % JOINT_PATHS[joint]))
		var deg: Vector3 = sampled.get(joint, Vector3.ZERO)
		var rad := Vector3(deg_to_rad(deg.x), deg_to_rad(deg.y), deg_to_rad(deg.z))
		motion.track_insert_key(track, times[0], Vector3.ZERO)
		motion.track_insert_key(track, times[1], rad)
		if times.size() == 3:
			motion.track_insert_key(track, times[2], rad)
	var pos_track := motion.add_track(Animation.TYPE_POSITION_3D)
	motion.track_set_path(pos_track, NodePath(JOINT_PATHS.hips))
	var hips: Vector3 = sampled.get(&"hips_pos", Vector3.ZERO)
	motion.track_insert_key(pos_track, times[0], Vector3.ZERO)
	motion.track_insert_key(pos_track, times[1], hips)
	if times.size() == 3:
		motion.track_insert_key(pos_track, times[2], hips)
	return motion

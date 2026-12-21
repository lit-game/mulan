extends SceneTree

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

const OUTPUT_DIR := "res://resources/motions/mulan"


func _init() -> void:
	_bake_all()
	quit()


func _bake_all() -> void:
	for motion_id in MulanRig.MOTION_CLIPS:
		var motion_def: MotionDef = MulanRig.MOTION_CLIPS[motion_id]
		var anim := _bake_motion(motion_def)
		ResourceSaver.save(anim, "%s/%s.anim" % [OUTPUT_DIR, String(motion_id)])
		print("baked motion %s" % String(motion_id))
	for pose_name in MulanRig.MULAN_POSES:
		var anim := _bake_pose(pose_name)
		ResourceSaver.save(anim, "%s/pose_%s.anim" % [OUTPUT_DIR, String(pose_name)])
		print("baked pose %s" % String(pose_name))


func _bake_motion(motion_def: MotionDef) -> Animation:
	var anim := Animation.new()
	anim.length = 1.0
	var keys: Array[MotionKey] = motion_def.keys
	if keys.is_empty():
		return anim
	var track_map: Dictionary = {}
	for joint in MulanRig.RIG_JOINTS:
		if not JOINT_PATHS.has(joint):
			continue
		var rot_track := anim.add_track(Animation.TYPE_VALUE)
		anim.track_set_path(rot_track, "%s:rotation" % JOINT_PATHS[joint])
		anim.track_set_interpolation_type(rot_track, Animation.INTERPOLATION_LINEAR)
		track_map[joint] = rot_track
	var pos_track := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(pos_track, "Rig/Spin/hips:position")
	anim.track_set_interpolation_type(pos_track, Animation.INTERPOLATION_LINEAR)
	for key in keys:
		var pose: Dictionary = MulanRig.MULAN_POSES[key.pose]
		for joint in MulanRig.RIG_JOINTS:
			if not track_map.has(joint):
				continue
			var deg: Vector3 = pose.get(joint, Vector3.ZERO)
			var rad := Vector3(deg_to_rad(deg.x), deg_to_rad(deg.y), deg_to_rad(deg.z))
			anim.track_insert_key(track_map[joint], key.time, rad)
		anim.track_insert_key(pos_track, key.time, pose.get(&"hips_pos", Vector3.ZERO))
	return anim


func _bake_pose(pose_name: StringName) -> Animation:
	var anim := Animation.new()
	anim.length = 1.0
	var pose: Dictionary = MulanRig.MULAN_POSES[pose_name]
	var idle: Dictionary = MulanRig.MULAN_POSES.get(&"idle_light", {})
	var track_map: Dictionary = {}
	for joint in MulanRig.RIG_JOINTS:
		if not JOINT_PATHS.has(joint):
			continue
		var rot_track := anim.add_track(Animation.TYPE_VALUE)
		anim.track_set_path(rot_track, "%s:rotation" % JOINT_PATHS[joint])
		anim.track_set_interpolation_type(rot_track, Animation.INTERPOLATION_LINEAR)
		var from_deg: Vector3 = idle.get(joint, Vector3.ZERO)
		var to_deg: Vector3 = pose.get(joint, Vector3.ZERO)
		anim.track_insert_key(rot_track, 0.0, Vector3(deg_to_rad(from_deg.x), deg_to_rad(from_deg.y), deg_to_rad(from_deg.z)))
		anim.track_insert_key(rot_track, 1.0, Vector3(deg_to_rad(to_deg.x), deg_to_rad(to_deg.y), deg_to_rad(to_deg.z)))
		track_map[joint] = rot_track
	var pos_track := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(pos_track, "Rig/Spin/hips:position")
	anim.track_set_interpolation_type(pos_track, Animation.INTERPOLATION_LINEAR)
	var from_pos: Vector3 = idle.get(&"hips_pos", Vector3.ZERO)
	var to_pos: Vector3 = pose.get(&"hips_pos", Vector3.ZERO)
	anim.track_insert_key(pos_track, 0.0, from_pos)
	anim.track_insert_key(pos_track, 1.0, to_pos)
	return anim
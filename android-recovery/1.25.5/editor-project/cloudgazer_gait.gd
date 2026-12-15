extends RefCounted



const CLIPS: = [&"Walk", &"step/ForwardRight", &"step/Right", &"step/BackRight", 
	&"step/Back", &"step/BackLeft", &"step/Left", &"step/ForwardLeft"]
const SAMPLES: = 32
const SETTLE: = &"step/Settle"
const SETTLE_BLEND: = 0.14


static func clip_for(local_velocity: Vector3) -> StringName:
	var octant: = roundi(atan2(local_velocity.x, - local_velocity.z) * 4.0 / PI)
	return CLIPS[posmod(octant, 8)]


static func install(animator: AnimationPlayer, rig: Skeleton3D, source: Animation) -> void :
	if rig == null or animator.has_animation_library(&"step"):
		return
	var tracks: = {}
	for t in source.get_track_count():
		if source.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			tracks[String(source.track_get_path(t).get_subname(0))] = t
	for bone in ["Hips", "Chest", "LeftUpLeg", "LeftLeg", "LeftFoot", "RightUpLeg", "RightLeg", "RightFoot"]:
		if not tracks.has(bone) or rig.find_bone(bone) == -1:
			return
	var lib: = AnimationLibrary.new()
	for i in range(1, 8):
		var angle: = PI * i / 4.0
		var travel: = Vector3( - sin(angle), 0.0, cos(angle))
		lib.add_animation(String(CLIPS[i]).get_slice("/", 1), _make_clip(rig, source, tracks, travel))
	lib.add_animation(&"Settle", _make_settle(rig, source.track_get_path(tracks.Hips)))
	animator.add_animation_library(&"step", lib)


static func _make_settle(rig: Skeleton3D, hip_path: NodePath) -> Animation:


	var clip: = Animation.new()
	clip.length = 0.18
	for i in rig.get_bone_count():
		var rest: = rig.get_bone_rest(i)
		var bone_path: = NodePath(String(hip_path.get_concatenated_names()) + ":" + rig.get_bone_name(i))
		var rotation_track: = clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(rotation_track, bone_path)
		clip.rotation_track_insert_key(rotation_track, 0.0, rest.basis.get_rotation_quaternion())
		var position_track: = clip.add_track(Animation.TYPE_POSITION_3D)
		clip.track_set_path(position_track, bone_path)
		clip.position_track_insert_key(position_track, 0.0, rest.origin)
	return clip


static func _make_clip(rig: Skeleton3D, source: Animation, tracks: Dictionary, travel: Vector3) -> Animation:
	var result: = Animation.new()
	result.length = source.length
	result.loop_mode = Animation.LOOP_LINEAR
	var root_rest: = rig.get_bone_rest(rig.find_bone("Hips")).origin
	var hip_track: = result.add_track(Animation.TYPE_POSITION_3D)
	result.track_set_path(hip_track, source.track_get_path(tracks.Hips))
	var rotations: = {}
	for name: String in tracks:
		var track: = result.add_track(Animation.TYPE_ROTATION_3D)
		result.track_set_path(track, source.track_get_path(tracks[name]))
		rotations[name] = track
	for i in SAMPLES + 1:
		var phase: = float(i) / SAMPLES
		var time: = phase * source.length

		var side: = absf(travel.x)
		var opening: = (1.0 + sin(TAU * phase) * travel.x) * 0.5
		var hips: = Vector3(-0.017 * cos(TAU * phase), -0.025 - 0.026 * side * opening - 0.018 * pow(sin(TAU * phase), 2), 0.0)
		result.position_track_insert_key(hip_track, time, root_rest + hips)
		for name: String in tracks:
			if name.ends_with("Leg") or name.ends_with("Foot"):
				continue
			var sample_time: = fposmod(phase + 0.5, 1.0) * source.length if travel.z < -0.1 else time
			var q: = source.rotation_track_interpolate(tracks[name], sample_time)

			if name == "Hips":
				q = Quaternion.IDENTITY
			elif name == "Chest":
				q = Quaternion(Vector3.BACK, -0.048 * travel.x) * Quaternion.IDENTITY.slerp(q, 0.5)
			elif name == "Head":
				q = Quaternion(Vector3.BACK, 0.036 * travel.x) * q
			elif name.ends_with("UpperArm") or name.ends_with("Forearm"):
				q = Quaternion.IDENTITY.slerp(q, 0.24 + 0.56 * absf(travel.z))
			result.rotation_track_insert_key(rotations[name], time, q)
		_leg(result, rotations, rig, "Left", 1.0, phase, time, travel, hips)
		_leg(result, rotations, rig, "Right", -1.0, phase + 0.5, time, travel, hips)
	return result


static func _leg(clip: Animation, tracks: Dictionary, rig: Skeleton3D, prefix: String, side: float, phase: float, time: float, travel: Vector3, hips: Vector3) -> void :
	var upper: = rig.get_bone_rest(rig.find_bone(prefix + "Leg")).origin
	var lower: = rig.get_bone_rest(rig.find_bone(prefix + "Foot")).origin
	var p: = fposmod(phase + 0.25, 1.0)
	var swing: = p < 0.5
	var step: = (2.0 * smoothstep(0.0, 0.5, p) - 1.0) if swing else (3.0 - 4.0 * p)
	var lift: = pow(sin(TAU * p), 2) if swing else 0.0
	var offset: = Vector3(travel.x * 0.122 * step + side * 0.066 * absf(travel.x), 0.073 * lift, travel.z * 0.202 * step)


	var target: = upper + lower + offset - hips
	var axis: = target.normalized()
	var distance: = minf(target.length(), upper.length() + lower.length() - 0.001)
	var along: = (upper.length_squared() - lower.length_squared() + distance * distance) / (2.0 * distance)
	var bend: = Vector3.BACK.slide(axis).normalized() * sqrt(maxf(0.0, upper.length_squared() - along * along))
	var knee: = axis * along + bend
	var thigh: = Quaternion(upper.normalized(), knee.normalized())
	var shin: = Quaternion(lower.normalized(), (axis * distance - knee).normalized())
	var foot: = Quaternion(Vector3.RIGHT, 0.12 * lift)
	clip.rotation_track_insert_key(tracks[prefix + "UpLeg"], time, thigh)
	clip.rotation_track_insert_key(tracks[prefix + "Leg"], time, thigh.inverse() * shin)
	clip.rotation_track_insert_key(tracks[prefix + "Foot"], time, shin.inverse() * foot)

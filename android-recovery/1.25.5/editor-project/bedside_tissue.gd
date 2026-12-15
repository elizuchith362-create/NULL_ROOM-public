extends Node3D

const CARTON: = preload("res://assets/bedside_story/tissue_carton.glb")
const SLEEVE: = preload("res://assets/bedside_story/cloudgazer_right_reach.glb")
const FOLEY: = preload("res://assets/audio/prologue/tissue_pull_close.wav")
const Face: = preload("res://bed_wake_pose.gd")

var hand: Node3D
var cuff: MeshInstance3D
var paper: Node3D
var remaining: Node3D
var paper_at_rest: Transform3D
var in_hand: = false
var taken: = false


func _ready() -> void :
	var package: = CARTON.instantiate() as Node3D
	package.name = "Package"
	add_child(package)
	paper = package.find_child("PullSheet", true, false) as Node3D
	if paper != null:
		paper_at_rest = paper.transform
		remaining = paper.duplicate() as Node3D
		remaining.name = "NextSheet"
		paper.get_parent().add_child(remaining)
		remaining.transform = paper_at_rest
		remaining.position.y -= 0.026
		remaining.scale.y *= 0.79
		remaining.hide()


func can_reach() -> bool:
	return paper != null and not taken


func _position_sleeve(palm: Vector3, eye: Camera3D, turn: = 0.0) -> void :
	var upper_arm: = eye.to_global(Vector3(0.3, -0.27, 0.095))
	var extend: = palm - upper_arm
	var basis: = Basis.looking_at(extend.normalized(), eye.global_basis.y)
	basis *= Basis(Vector3.FORWARD, deg_to_rad(-14.0 + turn))
	basis = basis.scaled_local(Vector3(0.76, 0.79, clampf(extend.length() / 0.46, 0.8, 1.82)))
	hand.global_transform = Transform3D(basis, palm)


func _reach_to(eye: Camera3D, a: Vector3, b: Vector3, bend: Vector3, duration: float, turn_from: float, turn_to: float) -> void :
	var anim: = create_tween()
	var step: = func(t: float) -> void :
		var pos: = a.lerp(b, t) + bend * (4.0 * t * (1.0 - t))
		_position_sleeve(pos, eye, lerpf(turn_from, turn_to, t))
	anim.tween_method(step, 0.0, 1.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await anim.finished


func take_sheet(eye: Camera3D, lean: Vector3, rest: Transform3D) -> void :
	if not can_reach():
		return
	taken = true
	var grip: = paper.global_position
	var look_at: = grip + Vector3(0.0, 0.025, 0.01)
	var settle: = create_tween()
	settle.tween_property(eye, "global_transform", Face.pose(lean, look_at - lean, -3.0), 0.47).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await settle.finished

	hand = SLEEVE.instantiate() as Node3D
	hand.name = "FirstPersonRightSleeve"
	add_child(hand)
	hand.top_level = true
	cuff = hand.find_children("*", "MeshInstance3D", true, false).front() as MeshInstance3D
	if cuff != null:
		cuff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var entry: = eye.to_global(Vector3(0.48, -0.42, -0.38))
	var pinch: = grip + Vector3(0.002, 0.008, 0.007)
	_position_sleeve(entry, eye, 12.0)
	await _reach_to(eye, entry, pinch, eye.global_basis.x * 0.08 + Vector3.UP * 0.055, 0.48, 12.0, -7.0)
	if cuff != null and cuff.get_blend_shape_count() > 0:
		var close: = create_tween()
		close.tween_method( func(v: float) -> void : cuff.set_blend_shape_value(0, v), 0.0, 1.0, 0.095)
		await close.finished
	paper.reparent(hand, true)
	in_hand = true

	var foley: = AudioStreamPlayer3D.new()
	foley.name = "TissuePullFoley"
	foley.stream = FOLEY
	foley.volume_db = -1.5
	foley.unit_size = 1.5
	foley.max_distance = 3.5
	add_child(foley)
	foley.global_position = grip
	foley.finished.connect(foley.queue_free)
	foley.play()

	var lift: = pinch + Vector3(-0.055, 0.16, 0.027)
	await _reach_to(eye, pinch, lift, Vector3.UP * 0.025, 0.28, -7.0, 14.0)
	if remaining != null:
		remaining.show()
	var near_face: = eye.to_global(Vector3(0.18, -0.11, -0.37))
	await _reach_to(eye, lift, near_face, Vector3.UP * 0.033, 0.39, 14.0, 30.0)
	await get_tree().create_timer(0.21).timeout
	var ret: = create_tween().set_parallel(true)
	ret.tween_property(eye, "global_transform", rest, 0.49).set_trans(Tween.TRANS_SINE)

	var retract: = func(t: float) -> void :
		var p: = eye.to_global(Vector3(lerpf(0.18, 0.45, t), lerpf(-0.11, -0.51, t), -0.37))
		_position_sleeve(p, eye, lerpf(30.0, 6.0, t))
	ret.tween_method(retract, 0.0, 1.0, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await ret.finished
	hand.queue_free()
	hand = null
	paper = null
	in_hand = false

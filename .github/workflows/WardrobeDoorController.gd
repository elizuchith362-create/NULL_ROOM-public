extends Node3D

## Controller for the operable wardrobe package.
## The imported GLB supplies a fixed carcass and two independent hinge pivots.
## Each door mesh remains beneath its hinge; only the hinge's Y rotation changes.

@export_range(0.0, 120.0, 1.0) var open_angle_degrees: float = 82.0
@export_range(0.05, 2.0, 0.05) var transition_time: float = 0.78

var _left_door: Node3D
var _right_door: Node3D
var _left_tween: Tween
var _right_tween: Tween
var _left_open: bool = false
var _right_open: bool = false


func _ready() -> void:
	_left_door = find_child("WardrobeLeftDoorPivot", true, false) as Node3D
	_right_door = find_child("WardrobeRightDoorPivot", true, false) as Node3D
	# Compatibility with a source GLB that has not yet been converted into
	# the plain Node3D hinge wrappers.
	if _left_door == null:
		_left_door = find_child("Door_Left_Pivot", true, false) as Node3D
	if _right_door == null:
		_right_door = find_child("Door_Right_Pivot", true, false) as Node3D
	if _left_door == null:
		push_error("Wardrobe: left door hinge pivot was not found.")
	if _right_door == null:
		push_error("Wardrobe: right door hinge pivot was not found.")


func _stop_tween(tween: Tween) -> void:
	if tween != null and is_instance_valid(tween) and tween.is_running():
		tween.kill()


func set_left_open(open: bool, animate: bool = true) -> Tween:
	_left_open = open
	_stop_tween(_left_tween)
	if _left_door == null or not is_instance_valid(_left_door):
		return null
	# Left leaf is on -X and swings toward the room along local +Z.
	var target_angle := -open_angle_degrees if open else 0.0
	if not animate:
		_left_door.rotation_degrees.y = target_angle
		_left_tween = null
		return null
	_left_tween = create_tween()
	_left_tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_left_tween.tween_property(_left_door, "rotation_degrees:y", target_angle, transition_time)
	_left_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return _left_tween


func set_right_open(open: bool, animate: bool = true) -> Tween:
	_right_open = open
	_stop_tween(_right_tween)
	if _right_door == null or not is_instance_valid(_right_door):
		return null
	# Right leaf is on +X and swings toward the room along local +Z.
	var target_angle := open_angle_degrees if open else 0.0
	if not animate:
		_right_door.rotation_degrees.y = target_angle
		_right_tween = null
		return null
	_right_tween = create_tween()
	_right_tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_right_tween.tween_property(_right_door, "rotation_degrees:y", target_angle, transition_time)
	_right_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return _right_tween


func set_both_open(open: bool, animate: bool = true) -> Tween:
	_left_open = open
	_right_open = open
	_stop_tween(_left_tween)
	if _right_tween != _left_tween:
		_stop_tween(_right_tween)
	if _left_door == null or _right_door == null:
		push_error("Wardrobe: cannot animate both doors without both hinge pivots.")
		return null
	var left_target := -open_angle_degrees if open else 0.0
	var right_target := open_angle_degrees if open else 0.0
	if not animate:
		_left_door.rotation_degrees.y = left_target
		_right_door.rotation_degrees.y = right_target
		_left_tween = null
		_right_tween = null
		return null
	var tween := create_tween()
	# Door pivots are AnimatableBody3D nodes with sync_to_physics enabled.
	# Advance their tweens on physics ticks so rendered leaves and collision
	# panels cannot drift apart between idle and physics frames.
	tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_left_door, "rotation_degrees:y", left_target, transition_time)
	tween.tween_property(_right_door, "rotation_degrees:y", right_target, transition_time)
	_left_tween = tween
	_right_tween = tween
	return tween


func toggle_left() -> Tween:
	return set_left_open(not _left_open)


func toggle_right() -> Tween:
	return set_right_open(not _right_open)


func toggle_both() -> Tween:
	var should_open := not (_left_open and _right_open)
	return set_both_open(should_open)


func close_both() -> Tween:
	return set_both_open(false)

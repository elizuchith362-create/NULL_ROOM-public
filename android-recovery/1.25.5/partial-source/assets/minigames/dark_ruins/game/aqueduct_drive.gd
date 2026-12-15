extends Node3D
## The visible mill is driven by the exact same fixed-tick phase as the lift.
## No independent animation timer: loading a checkpoint, pausing, and changing
## frame rate cannot detach the hoist lines from the physical platform.
const U:=.035
const ROPE_TOP:=-.102521
const ROPE_BOTTOM:=-3.042521
@onready var wheel:MeshInstance3D=$Wheel
@onready var hoist:MeshInstance3D=$Hoist
@onready var home_y:float=hoist.position.y
var controller:Node
var old_tick:=-1

func _ready()->void:
	var node:=get_parent()
	while node!=null:
		if "run" in node and "camx" in node:
			controller=node
			break
		node=node.get_parent()
	if controller==null:set_process(false)

func _process(_delta:float)->void:
	if not is_instance_valid(controller) or not is_visible_in_tree():return
	# Keep decor outside the camera window free of per-frame transform writes.
	if absf(float(controller.camx)-5120.)>420.:return
	var run=controller.run
	if old_tick==run.clock:return
	for platform in run._moving_tiles:
		if not platform.vertical or not is_equal_approx(float(platform.home_x0),5208.):continue
		old_tick=run.clock
		wheel.rotation.z=-TAU*float(run.clock)/float(platform.period)-float(platform.phase)
		# The baked mesh contains only the two rope strands, so stretching it
		# never distorts the gantry or moving deck. Lock both upper pulleys.
		var scale_y:float=1.+(float(platform.y)-float(platform.home_y))*U/(ROPE_TOP-ROPE_BOTTOM)
		hoist.scale.y=scale_y
		hoist.position.y=home_y+ROPE_TOP*(1.-scale_y)
		break

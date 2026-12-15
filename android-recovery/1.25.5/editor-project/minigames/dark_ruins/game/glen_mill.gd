extends Node3D
## Baked, real-height walkable architecture for the first chapter.
## Passive observer only: do not own a physics clock, alter patrols or splice map rows.
@export var floats:Array[ArrayMesh]=[]
var field
var depth:Array=[]
var links:Array=[]
var west:MeshInstance3D
var east:MeshInstance3D
var wheel:MeshInstance3D
var cords:MeshInstance3D
const UNIT:=.035

func _ready()->void:
	set_process(false)
	field=get_parent()
	if not is_instance_valid(field) or not field.has_method("_build_chunk"):return
	if int(field.data.get("aqueduct",0))!=1 or not has_node("SourceGate"):
		hide()
		return
	# Keep the ordinary streaming signs, save lamps and hazards. Generic ground
	# tiles, decorative landmarks and the placeholder portal are not drawn twice.
	for key in field.bins.keys():
		var rows:Array=field.bins[key]
		for i in range(rows.size()-1,-1,-1):
			var row:Array=rows[i]
			if row[0] in ["land","e"] or (row[0]=="p" and row[4] in ["floor","rescue"]):
				rows.remove_at(i)
		if rows.is_empty():field.bins.erase(key)
	for child:Node3D in get_children():
		if child.has_meta("drift"):
			depth.append([child,child.position.x,float(child.get_meta("drift"))])
	if field.movers.size()==2 and floats.size()==2:
		west=field.movers[0][1]
		east=field.movers[1][1]
		west.mesh=floats[0]
		east.mesh=floats[1]
		links=[field.data.platforms[field.movers[0][0]],field.data.platforms[field.movers[1][0]]]
		wheel=get_node("Wheel")
		cords=get_node("Hoist")
	set_process(true)

func _process(_dt:float)->void:
	if not is_visible_in_tree() or field.sky_plane==null:return
	var cx:float=field.sky_plane.position.x
	for band:Array in depth:
		var off:float=cx-band[1]
		if absf(off)<UNIT*720.:
			band[0].position.x=band[1]+off*band[2]
	# The two ferries are one quarter-turn apart. Read their real poses to
	# drive the mechanism; pausing, retries and checkpoints cannot desync it.
	if wheel==null or not west.visible or not east.visible:return
	var drive:float=(west.position.x/UNIT-links[0].home_x0)/links[0].amp
	var lift:float=(-east.position.y/UNIT-links[1].home_y)/links[1].amp
	wheel.rotation.z=-atan2(drive,lift)
	cords.scale.y=1.+lift*float(links[1].amp)/84.


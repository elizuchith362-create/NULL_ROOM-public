extends "res://minigames/dark_ruins/game/storm_art.gd"
## Chapter 5 only: keep the storm forest, weather, hit cues and hamlet lights.
## Integrate the new stream banks and draw decks on their real motion nodes.
const TEXEL:=.035
var mill_wheel:MeshInstance3D
var mill_pin:MeshInstance3D
var lift_key:=-1
var fragile_key:=-1
var fragile_body:MeshInstance3D
var rigged:=false
var treeline:Node3D

func setup(d:Dictionary)->void:
	super.setup(d)
	child_entered_tree.connect(_storm_rig)
	# The old front spray is a screen-relative loop of detached tips. At a
	# ferry, trough or a road cut those tips used to hang in empty space.
	# Real chipped edges, rushes and hanging roots now belong to the banks.
	for silhouette in planes[3].draw:silhouette.layers=0
	treeline=Node3D.new()
	treeline.name="LastPines"
	add_child(treeline)
	for pine:Node3D in planes[2].draw:pine.reparent(treeline,false)
	# Distant houses are lower than the elevated aqueduct. Bring the first
	# silhouettes back into view over its parapet without moving the street.
	for house:Dictionary in hamlet_blocks:
		var lift:=40.*(1.-smoothstep(5320.,5910.,float(house.x)))
		house.shell.position.y+=lift*TEXEL
		house.lit.position.y+=lift*TEXEL

func _storm_rig(w:Node)->void:
	if w.name!=&"Woodland" or not w.has_node(^"MillWheel"):return
	mill_wheel=w.get_node(^"MillWheel")
	mill_pin=w.get_node(^"CrankPin")
	for row:Array in movers:
		var p:Dictionary=data.platforms[row[0]]
		var deck:=w.get_node_or_null(NodePath("Deck_%d"%int(p.x0))) as MeshInstance3D
		if deck==null:continue
		row[1].mesh=deck.mesh
		if p.vertical:lift_key=row[0]
		if p.get("fragile",false):
			fragile_key=row[0]
			fragile_body=row[1]
	# The baked course replaces the legacy cliff and the *visible* mercy
	# floor. Do not touch the invisible pit rescue sensor, the roof matching
	# in trail_surfaces, lamps, hazards, exit markers or input.
	for key in bins.keys():
		var entries:Array=bins[key]
		for j in range(entries.size()-1,-1,-1):
			var e:Array=entries[j]
			if e[0]=="p" and e[4] in ["floor","rescue"]:entries.remove_at(j)
			elif e[0]=="land" and e[1].type in [1,2,3,4,5]:entries.remove_at(j)
		if entries.is_empty():bins.erase(key)
	rigged=true

func paint(cx:float,cy:float,tick:int,platforms:Array,lane:int=0)->void:
	super.paint(cx,cy,tick,platforms,lane)
	if not rigged:return
	if lift_key>=0 and absf(cx-2358.)<330.:
		var lift:Dictionary=platforms[lift_key]
		var angle:float=-TAU*tick/float(lift.period)-float(lift.phase)
		mill_wheel.rotation.z=angle
		mill_pin.position.x=(2358.+cos(angle)*float(lift.amp))*TEXEL
		mill_pin.position.y=(-float(lift.y)-26.-22.*.154166667)*TEXEL
	if fragile_key>=0 and absf(cx-2431.)<330.:
		var plank:Dictionary=platforms[fragile_key]
		var age:=tick-int(plank.get("crack_tick",tick))
		# The physics culler retires crack_tick only when x approaches the
		# plank. Show the restored deck at the same age from either bank.
		fragile_body.visible=age<29 or age>=175
		fragile_body.rotation.z=sin(age*1.14)*.023 if age>0 and age<29 else 0.
	# Sink the near treeline into the valley rather than stretching any
	# individual tree as the player moves into the higher town streets.
	var shift:=-48.*smoothstep(4860.,6450.,cx)*TEXEL
	if not is_equal_approx(treeline.position.y,shift):treeline.position.y=shift
	# The rain disperses into a fine drizzle before the rainless Old Town.
	if is_instance_valid(rain) and rain.multimesh!=null:
		var total:=rain.multimesh.instance_count
		var target:=roundi(total*lerpf(1.,.095,smoothstep(5630.,7090.,cx)))
		if rain.multimesh.visible_instance_count!=target:rain.multimesh.visible_instance_count=target


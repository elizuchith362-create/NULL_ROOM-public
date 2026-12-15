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
	# A broken row gives the village a skyline without a second continuous
	# line of tempting shingle roofs. Preserve the silhouette on the ground;
	# do not lift any house to follow the elevated playable road.
	for i in range(hamlet_blocks.size()-1,-1,-1):
		var house:Dictionary=hamlet_blocks[i]
		if int(house.x) in [5398,5720,6076,6330,6583,6820,7095]:
			house.shell.queue_free()
			house.lit.queue_free()
			hamlet_blocks.remove_at(i)
		else:
			if int(house.x)==7214:
				# Leave a passage visible through the exit arch; the far
				# house stays on the same street and moves behind its frontage.
				house.x=float(house.x)+62.
				_slide_facade(house.shell,62.*TEXEL)
				_slide_facade(house.lit,62.*TEXEL)
			_quiet_mesh(house.shell,.30)
			_quiet_mesh(house.lit,.64)


func _slide_facade(part:MeshInstance3D, dx:float)->void:
	if part==null or part.mesh==null or part.mesh.get_surface_count()!=1:return
	var a:=part.mesh.surface_get_arrays(0)
	var points:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	for i in points.size():points[i].x+=dx
	a[Mesh.ARRAY_VERTEX]=points
	_replace_geometry(part,a)


func _quiet_mesh(part:MeshInstance3D, gain:float)->void:
	if part==null or part.mesh==null or part.mesh.get_surface_count()!=1:return
	var a:=part.mesh.surface_get_arrays(0)
	var columns:PackedColorArray=a[Mesh.ARRAY_COLOR]
	if columns.is_empty():return
	for i in columns.size():
		var c:=columns[i]
		var shade:=lerpf(.79,1.05,c.get_luminance())
		var fog:=Color("48636d")*shade
		fog.a=c.a
		columns[i]=c.lerp(fog,gain)
	a[Mesh.ARRAY_COLOR]=columns
	_replace_geometry(part,a)


func _replace_geometry(part:MeshInstance3D, arrays:Array)->void:
	var src:=part.mesh
	var mat:=src.surface_get_material(0)
	var adjusted:=ArrayMesh.new()
	adjusted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	adjusted.surface_set_material(0,mat)
	part.mesh=adjusted


func _align_channels(w:Node)->void:
	for gap:Dictionary in data.gaps:
		var start:=float(gap.a)+20.
		var end:=start+float(gap.width)
		var water:=w.get_node_or_null(NodePath("RainChannel_%d"%int(start))) as MeshInstance3D
		if water==null or water.mesh==null:continue
		var line:=INF
		for r:Dictionary in data.platforms:
			if r.kind=="rescue" and is_equal_approx(float(r.x0),start-6.) and is_equal_approx(float(r.x1),end+24.):
				line=float(r.y)
				break
		if not is_finite(line):continue
		var a:=water.mesh.surface_get_arrays(0)
		var points:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		var colors:PackedColorArray=a[Mesh.ARRAY_COLOR]
		var source:=INF
		# The front colored crest is the authored water reference. Drop only
		# that basin and its foam to the rescue plane. Rock/stone and deep
		# runoff stay behind it, not part of the collision-bearing water.
		for i in points.size():
			var vertex:=water.transform*points[i]
			if colors[i].to_html(false)=="4b7175" and vertex.z>-.50:
				source=minf(source,-(vertex.y-vertex.z*(1.85/12.))/TEXEL)
		if not is_finite(source):continue
		for i in points.size():
			var vertex:=water.transform*points[i]
			if vertex.z>-.50:
				points[i].y-=(line-source)*TEXEL
		a[Mesh.ARRAY_VERTEX]=points
		_replace_geometry(water,a)


func _dress_course(w:Node)->void:
	# Static grilles belonged to the old encounter coordinates. Keep the
	# mouth, red firing cues and collision all on the active bank.
	var sockets:=[["ArrowNiche_1824",1824.,2020.],["ArrowNiche_5660",5660.,5782.]]
	for desc in sockets:
		var mouth:=w.get_node_or_null(NodePath(desc[0])) as Node3D
		if mouth==null:continue
		# Keep these authored positions in step with map_storm's lateral
		# lanes; the parent renderer intentionally filters those discrete
		# traps out of its generic scenery data.
		var x:=float(desc[2])
		mouth.position.x+=(x-float(desc[1]))*TEXEL
		mouth.name="ArrowNiche_%d"%int(x)
	for name in ["Floodwall_1325","Cataract_1032","Cataract_1167","GreyStones_5795","Wreck_632","Rubble_775"]:
		var piece:=w.get_node_or_null(NodePath(name)) as Node3D
		if piece:
			piece.hide()
			piece.queue_free()
	# Keep working water, runoff and the chapel's identity, but make their
	# cool stone a separate value layer behind ropes and walkable stone.
	for name in ["Floodwall_812","Floodwall_1090","Cataract_895","Cataract_1095","Cataract_1358","SunkenChapel","Runoff_1326"]:
		var piece:=w.get_node_or_null(NodePath(name)) as MeshInstance3D
		if piece:
			piece.position+=Vector3(0.,-1.3*(1.85/12.),-1.3)
			_quiet_mesh(piece,.40)

# The baked course still supplies the visible roof and its edge markers.
# Add one stationary, culled back wall to each open arcade that now has a
# solid collision body. Its front columns, netting and lamps stay visible.
func _back_wall(part:MeshInstance3D,width:float,depth:float,stone:bool)->void:
	var pos:=PackedVector3Array()
	var tint:=PackedColorArray()
	var ids:=PackedInt32Array()
	var cols:=ceili(width/(15. if stone else 8.))
	var rows:=5 if stone else 1
	var pitch:=width/cols
	var course:=depth/rows
	for row in rows:
		var x:=0.
		for col in cols+1:
			var x1:=minf(width,pitch*(col+(0.5 if row%2 else 1.)))
			if x1-x<=.1:break
			var y:=row*course
			var c:=Color("243642") if stone else Color("392e2b")
			var tone:=c.lightened(.012*((col*7+row*3)%5))
			for strip in 2:
				var z:=-46. if strip==0 else -45.6
				var u:=x if strip==0 else x+.49
				var v:=y if strip==0 or not stone else y+.51
				var start:=pos.size()
				for p:Vector2 in [Vector2(u,v),Vector2(x1,v),Vector2(x1,y+course),Vector2(u,y+course)]:
					pos.append(Vector3(p.x,z*.154166667-p.y,z)*TEXEL)
					tint.append(c.darkened(.48) if strip==0 else tone.darkened(.12*p.y/depth))
				for i in [0,1,2,2,3,0]:ids.append(start+i)
			x=x1
	var buffers:=[]
	buffers.resize(Mesh.ARRAY_MAX)
	buffers[Mesh.ARRAY_VERTEX]=pos
	buffers[Mesh.ARRAY_COLOR]=tint
	buffers[Mesh.ARRAY_INDEX]=ids
	var wall:=MeshInstance3D.new()
	wall.name="Backing"
	wall.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,buffers)
	mesh.surface_set_material(0,part.mesh.surface_get_material(0))
	wall.mesh=mesh
	part.add_child(wall)

func _storm_rig(w:Node)->void:
	if w.name!=&"Woodland" or not w.has_node(^"MillWheel"):return
	_align_channels(w)
	_dress_course(w)
	for tile:Dictionary in data.platforms:
		if tile.kind!="floor" or not tile.has("prop") or tile.prop=="Tenement_5494":continue
		var part:=w.get_node_or_null(NodePath(tile.prop)) as MeshInstance3D
		var stone:bool=tile.trail=="stone"
		if part:_back_wall(part,tile.x1-tile.x0,47. if stone else 44.,stone)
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


extends Node3D
const U:=.035
const MAP=preload("res://minigames/dark_ruins/game/map_watcher.gd")
const ARENA_DECOR=preload("res://minigames/dark_ruins/game/watcher_arena_art.gd")
const TOWER_DECOR=preload("res://minigames/dark_ruins/game/watcher_tower_art.gd")
const ASCENT_DECOR=preload("res://minigames/dark_ruins/game/watcher_ascent_art.gd")
const OATH_PUPPET=preload("res://minigames/dark_ruins/game/oath_rig.gd")
var world_env:Environment
var portrait_root
var arena:Node3D
var tower_detail:Node3D
var ascent:Node3D
var surface := preload("res://minigames/dark_ruins/game/watcher_surface.gd").new()
const CELL:=304.
# Only lanterns and gate hardware use this grid. Terrain has its own streamer.
var groups:Dictionary[int,Node3D]={}
var _left_cell:=-100000
var _end_cell:=-100000
var radius:=390.
var mat:Dictionary={}
var box:=BoxMesh.new()
var grates:Array[Dictionary]=[]

func paint_mat(key:String)->StandardMaterial3D:
	if mat.has(key):return mat[key]
	var m:=StandardMaterial3D.new()
	m.albedo_color=Color(key)
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat[key]=m
	return m

func block(into:Node3D,x:float,y:float,z:float,w:float,h:float,d:float,key:String)->MeshInstance3D:
	var n:=MeshInstance3D.new()
	n.mesh=box
	n.material_override=paint_mat(key)
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.position=Vector3(x*U,-y*U,z)
	n.scale=Vector3(w*U,h*U,d)
	into.add_child(n)
	return n

func _station(x:float)->Node3D:
	var i:=floori(x/CELL)
	if not groups.has(i):
		var node:=Node3D.new()
		node.set_meta("cx",(i+.5)*CELL)
		add_child(node)
		groups[i]=node
	return groups[i]

func _show_stations(x:float)->void:
	# abs(center-x)<radius+half_cell is precisely positive intersection
	# of the cell with (x-radius,x+radius). The upper index is exclusive.
	var left:=floori((x-radius)/CELL)
	var end:=ceili((x+radius)/CELL)
	if left==_left_cell and end==_end_cell:return
	_left_cell=left
	_end_cell=end
	for i:int in groups:
		groups[i].visible=i>=left and i<end

func setup(data:Dictionary)->void:
	world_env=Environment.new()
	world_env.background_mode=Environment.BG_COLOR
	world_env.background_color=Color("#2b3444")
	var env:=WorldEnvironment.new()
	env.environment=world_env
	add_child(env)
	arena=ARENA_DECOR.new()
	add_child(arena)
	arena.setup()
	arena.position.x=MAP.LATE_SHIFT*U
	tower_detail=TOWER_DECOR.new()
	add_child(tower_detail)
	var local_tail:Dictionary={"seed":data.seed,"platforms":[],"exit":{"x":float(data.exit.x)-MAP.LATE_SHIFT,"y":float(data.exit.y)}}
	for item:Dictionary in data.platforms:
		if item.x0<MAP.TOWER_START:continue
		var row:Dictionary=item.duplicate()
		row.x0-=MAP.LATE_SHIFT
		row.x1-=MAP.LATE_SHIFT
		local_tail.platforms.append(row)
	tower_detail.setup(local_tail)
	tower_detail.position.x=MAP.LATE_SHIFT*U
	ascent=ASCENT_DECOR.new()
	add_child(ascent)
	ascent.setup(data)
	add_child(surface)
	surface.setup(data)
	for c:Dictionary in data.checks:
		var group:Node3D=_station(c.x)
		block(group,c.x,c.y-11.,-.72,11.,14.,.38,"#565349")
		var gem:=block(group,c.x,c.y-20.,-.66,6.,6.,.27,"#ebbb77")
		gem.rotate_z(PI*.25)
	for route_door:Dictionary in data.doors:
		var gx:float=route_door.x
		var gy:float=route_door.y
		var bucket:Node3D=_station(gx)
		var grate:=Node3D.new()
		bucket.add_child(grate)
		for i in range(4):
			block(grate,gx-4.+float(i)*2.5,gy-35.,-.19,1.15,68.,.31,"#62716b")
		for v in [-58.,-37.,-12.]:
			block(grate,gx,gy+float(v),-.16,12.,2.,.18,"#827960")
		block(bucket,gx,gy-72.,-.38,24.,10.,.45,"#494e48")
		var lx:float=route_door.crank_x
		var lever:=block(_station(lx),lx,gy-23.,-.72,3.18,42.,.28,"#ad885d")
		lever.rotate_z(-.37)
		# Bias the live jewel toward the player from behind the handle.
		# Compensate for the fixed camera pitch to keep its axis centred.
		var pivot_y:=gy-23.-.32*(1.85/12.)/U
		var lamp:=block(_station(lx),lx,pivot_y,-.4,4.8,4.8,.16,"#e3b07b")
		lamp.rotate_z(.7854)
		grates.append({"id":route_door.id,"mesh":grate,"lever":lever,"lamp":lamp,"progress":0.,"drawn":false})
	portrait_root=OATH_PUPPET.new()
	add_child(portrait_root)
	portrait_root.setup()

func paint(x:float,y:float,clock:int,tiles:Array,_lane:int)->void:
	world_env.background_color=Color("#2b3444").lerp(Color("#72666b"),clampf(-y/820.,0.,1.))
	_show_stations(x)
	tower_detail.paint(x-MAP.LATE_SHIFT,y,clock)
	ascent.paint(x,y,clock)
	arena.visible=x>2250.+MAP.LATE_SHIFT and x<3360.+MAP.LATE_SHIFT
	portrait_root.visible=absf(x-MAP.BOSS_X)<540.
	surface.paint(x,tiles,clock)

func paint_boss(b)->void:
	portrait_root.paint(b)
	# The puppet is fully down at 88% of 110 ticks. Use the final
	# thirteen for the lift, with the physical seal held through tick 110.
	var east:=clampf(float(b.frames)/13.,0.,1.) if b.phase=="fallen" else 1.
	var west:=east
	if b.phase=="dormant":west=0.
	elif b.phase=="intro":west=clampf(float(b.age())/16.,0.,1.)
	arena.set_grilles(west,east)

func paint_gates(route)->void:
	for a:Dictionary in grates:
		var opened:bool=route.is_open(a.id)
		var target:=1. if opened else 0.
		# The route can be reset in either direction. Always pose the
		# first frame, then leave settled shutters and jewels untouched.
		if a.drawn and a.progress==target:continue
		a.drawn=true
		a.progress=move_toward(float(a.progress),target,.095)
		a.mesh.position.y=smoothstep(0.,1.,float(a.progress))*72.*U
		a.lever.rotation.z=lerpf(-.37,.78,float(a.progress))
		a.lamp.material_override=paint_mat("#8dba9d" if opened else "#e3b07b")

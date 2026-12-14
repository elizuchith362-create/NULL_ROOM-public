extends SceneTree
const G="res://minigames/dark_ruins/game/"
const MAP=preload("res://minigames/dark_ruins/game/map_storm.gd")
const RUN=preload("res://minigames/dark_ruins/game/run.gd")
var faults:=[]
func test(condition:bool,message:String)->void:
	if not condition:faults.append(message)
func floor_at(map:Dictionary,x:float,y:float,kind:="floor")->bool:
	for p:Dictionary in map.platforms:
		if p.kind==kind and x>=p.x0 and x<=p.x1 and absf(y-p.y)<.01:return true
	return false
func _initialize()->void:call_deferred("begin")
func begin()->void:
	var map:=MAP.new().build()
	var run=RUN.new()
	run.setup(map)
	test(map.id==5 and map.route==7045. and map.sections.size()==6,"route and subtitles")
	test(map.checks.size()==3 and map.checkpoint_heal==1,"lamp count/heal")
	test(map.signs.size()==1 and map.signs[0].s==395,"original one-off lesson")
	test(map.exit.x==7120 and map.decoy.x==3355 and map.ambush.size()==2,"gate and ambush IDs")
	test(map.enemies.size()==10 and map.patrol_ids.size()==3 and map.enemies.filter(func(m):return m.kind in map.patrol_ids).size()==6,"patrol assignment")
	for i in map.checks.size():
		var cp:Dictionary=map.checks[i]
		test(cp.save_id==i and cp.x==[2120,3840,6040][i] and floor_at(map,cp.x,cp.y),"stable lamp "+str(i))
	var flyer_count:=0
	for m:Dictionary in map.enemies:
		if m.kind=="stormflyer":
			flyer_count+=1
			for p:Dictionary in map.platforms:
				if p.x0<m.maxx+14 and p.x1>m.minx-14 and p.kind=="shelf":
					faults.append("bat flight occluded at "+str(p.prop))
		else:
			for x in [m.minx,m.x,m.maxx]:
				test(floor_at(map,x,m.y) or floor_at(map,x,m.y,"shelf"),"unanchored patrol "+str(x))
	test(flyer_count==3,"three bats")
	var kinds:={}
	var props:={}
	var min_pass:=INF
	for p:Dictionary in map.platforms:
		if p.kind=="moving":
			var cls:String="fragile" if p.get("fragile",false) else ("lift" if p.vertical else "ferry")
			kinds[cls]=1+kinds.get(cls,0)
			if cls=="lift":test(p.amp>=12.,"lift motion too small for a decision")
		if p.kind!="shelf":continue
		test(p.has("prop") and not props.has(p.prop),"missing or duplicate prop")
		props[p.prop]=1
		for q:Dictionary in map.platforms:
			if q.kind=="floor" and q.x0<p.x1 and q.x1>p.x0:
				min_pass=minf(min_pass,q.y-p.y)
				test(q.y-p.y>=RUN.HERO_HEIGHT+10.,"clearance at "+p.prop)
	test(kinds=={"ferry":1,"lift":1,"fragile":1},"distinct mechanical devices: "+str(kinds))
	var spans:=0
	for g:Dictionary in map.gaps:
		var x:float=g.a+20.
		test(floor_at(map,x-34.,g.y),"bad rescue position "+str(x))
		for p:Dictionary in map.platforms:
			if p.kind=="shelf" and p.x0>=x and p.x1<=x+g.width:spans+=1
	test(spans>=8,"buildings must carry actual gap crossings")
	test(map.traps.size()<=9,"avoid redundant projectiles and falling weights")
	test(map.traps.filter(func(t):return t.get("requires_door",false)).size()==1,"single gate trigger")
	for h in map.hazards:
		test(floor_at(map,h.x0,h.y) and floor_at(map,h.x1,h.y),"spikes levitating")
	for cp in [-1,0,1,2]:
		run.reset(cp)
		test(run.support>=0 and run.checkpoint_id()==cp and run.state=="play","spawn "+str(cp))
	print("STRUCTURE: ",kinds," ledges=",props.keys()," ground clearance=",min_pass," gap supports=",spans," trap bodies=",map.traps.size())
	if not "geometry_only" in OS.get_cmdline_user_args():visuals(run,map)
	print("FAULTS=",faults)
	quit(0 if faults.is_empty() else 1)
func visuals(r,d:Dictionary):
	var art=load(G+"storm_mill_art.gd").new()
	root.add_child(art)
	r.reset()
	art.setup(d)
	var w=load(G+"woodland_5.scn").instantiate()
	art.add_child(w)
	load(G+"trail_surfaces.gd").install(art,d)
	test(art.rigged,"rig did not register")
	test(art.lift_key>=0 and art.fragile_key>=0,"decks unrigged")
	for key in art.bins.keys():
		for row:Array in art.bins[key]:
			test(row[0]!="p","duplicated terrain "+str(row))
	for p in d.platforms:
		if p.kind=="shelf":
			var node=w.get_node_or_null(NodePath(p.prop))
			test(node!=null,"unknown artwork")
			if node==null:continue
			test(node.get_meta("walk_span").distance_to(Vector3(p.x0,p.x1,p.y))<.02,"unaligned roof "+p.prop)
			test(absf(node.position.x/.035-p.x0)<.02,"offset landing "+p.prop)
			var verts=node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var near_top:=[]
			for v in verts:
				if absf((v.y-.154166667*v.z)/.035)<.39:near_top.append(v.x/.035)
			if not near_top.is_empty():
				test(near_top.min()<2. and near_top.max()>p.x1-p.x0-2.,"physical lip short: "+p.prop)
			else:faults.append("missing physical lip "+p.prop)
	for x in [75.,273.,1060.,2320.,3001.,3435.,5200.,5900.,6400.,6900.,7120.]:
		art.paint(x,-30.,r.clock,r.platforms,0)
		print("RAIN ",x,":",art.rain.multimesh.visible_instance_count,"/",art.rain.multimesh.instance_count)
	for i in 145:
		r.step({})
		art.paint(2360.,-70.,r.clock,r.platforms,0)
		var deck:Dictionary=r.platforms[art.lift_key]
		var pin:Vector3=art.mill_pin.position/.035
		test(absf(pin.y-pin.z*.154166667+26.+deck.y)<.011,"unpaired pin "+str(i))
		test(absf(pin.x-2358.)<14.1,"pin out of slot "+str(i))
		test(absf(Vector2(pin.x-2358.,pin.y-.154166667*pin.z-21.).length()-14.)<.011,"off axle "+str(i))
	var breakable:Dictionary=r.platforms[art.fragile_key]
	# Focused collision/event test: hold on a split plank in an isolated
	# fixture; the full route in pilot.gd is separately input-only.
	r.p.x=(breakable.x0+breakable.x1)*.5
	r.p.y=breakable.y
	r.p.vx=0.
	r.p.vy=0.
	r.p.ground=true
	r.support=art.fragile_key
	var falls:=0
	var start_clock:int=r.clock+1
	for t in range(188):
		r.step({})
		art.paint(2431.,-60.,r.clock,r.platforms,0)
		for evt in r.damage_events:
			if evt.source=="pit":falls+=1
		var age:int=r.clock-start_clock
		if age in [0,28,29,30,102,174,175,180]:
			print("PLANK ",t," mesh=",art.fragile_body.visible," stood=",r.support==art.fragile_key," x=",r.p.x," hp=",r.p.hp," last=",breakable.get("crack_tick",-1))
			test(art.fragile_body.visible==(age<29 or age>=175),"visual/physical crack disagreement at "+str(t))
			test((r.support==art.fragile_key)==(age<29),"missing footing transition at "+str(t))
	test(falls==1 and r.p.hp==4 and absf(r.p.x-2276.)<.1,"expected one point lost then recovery on the bank")
	for t in 148:
		var jump:bool=r.p.ground and ((r.p.x>=2292. and r.p.x<2311.) or (r.p.x>=2366. and r.p.x<2383.))
		r.step({"axis":1.,"jump":jump,"hold":true})
		if r.support==art.fragile_key:break
	test(r.support==art.fragile_key,"could not step onto reformed deck")
	print("RETRY stand=",r.support==art.fragile_key," x=",r.p.x," hp=",r.p.hp)
	art.free()


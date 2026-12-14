extends SceneTree
const GAME="res://minigames/dark_ruins/game/"
var errors=[]
func need(ok,msg):
	if not ok:errors.append(msg)
func _initialize():call_deferred("check")
func check():
	var g=load(GAME+"main.tscn").instantiate()
	g.embedded=true
	root.add_child(g)
	g.fx_snd=false
	g.manual=true
	g.level2_room_ready=true
	g.saved={"level":2,"cleared_through":1,"cp":-1,"complete":false}
	g.command("continue")
	g.set_process(false)
	var sc=g.scenics
	var r=g.run
	var m=g.map
	var spans={}
	var valid=0
	var min_under=500.
	var types={}
	for p in m.platforms:
		if p.kind=="shelf":
			spans[p.prop]=Vector3(p.x0,p.x1,p.y)
			for q in m.platforms:
				if q.kind=="rescue" or p==q:continue
				var low=q.x0
				var high=q.x1
				var height=q.y
				if q.kind=="moving":
					if q.vertical:height-=q.amp
					else:low-=q.amp;high+=q.amp
				if low<p.x1 and high>p.x0:
					need(height-p.y>=45.99,"Under span "+p.prop+" ground "+str(q.x0))
					min_under=minf(min_under,height-p.y)
	for part in sc.get_node("Woodland").get_children():
		if not part.has_meta("walk_span"):continue
		var label=str(part.name)
		need(part.visible==spans.has(label),"Incorrect visibility on "+label)
		if part.visible:
			need(part.get_meta("walk_span").distance_to(spans[label])<.02,"Collision mismatch "+label)
			valid+=1
	for rows in sc.bins.values():
		for row in rows:
			if row[0]=="p":need(not row[4] in ["shelf","rescue"],"Unexpected visible support "+str(row))
	need(valid==spans.size(),"Missing visible shelves")
	need(sc._wheels.size()==2,"Wheel missing")
	need(sc._cables.size()==2,"Cables missing")
	need(sc._slings.size()==2 and sc._barge_index>=0,"Boat suspension missing")
	for part in sc._wheels:
		var middle=part[2]
		var x=(7647. if part[3] else 4356.)*.035
		need(absf(middle.x-x)<.001,"Misplaced wheel "+str(middle))
		for i in [0,17,78,112,157,187]:
			r.clock=i
			r.motion_platforms()
			sc.paint(x/.035,-40.,i,r.platforms,0)
			var mesh_centre=part[0].transform*part[1]
			need(middle.distance_to(mesh_centre)<.001,"Wheel off axle")
	for i in 142:
		r.clock=i
		r.motion_platforms()
		sc.paint(8788.,-40.,i,r.platforms,0)
		var platform=r.platforms[sc._barge_index]
		for k in 2:
			var tether=sc._slings[k]
			var bottom=tether.position
			var expected=platform.x0*.035+.154 if k==0 else platform.x1*.035-.154
			need(absf(bottom.x-expected)<.001 and (tether.transform*Vector3.UP).distance_to(sc.SECOND_HOOK)<.001,"Barrel line disconnected")
	need(sc.water.mesh.get_aabb().position.y < -40.,"Water missing near-edge fold")
	need(g.lessons.candidates.is_empty(),"Repeated lesson")
	for actor in r.mobs:
		var found=false
		for tile in m.platforms:
			if tile.kind in ["shelf","floor"] and tile.x0<=actor.minx and tile.x1>=actor.maxx and absf(tile.y-actor.y)<.005:
				found=true
		need(found,"Unreachable enemy "+str(actor.s))
		types[actor.kind]=int(types.get(actor.kind,0))+1
	need(types=={"unfaced":11,"ruin_archer":3,"ruin_ram":3},"Enemy mix")
	for cp in range(8):
		var id=r.checkpoint_index(cp)
		r.reset(id)
		need(r.support>=0 and r.checkpoint_id()==[-1,1,2,2,4,5,5,5][cp],"Save mapping #"+str(cp))
	for i in 188:
		r.clock=i
		r.motion_platforms()
		sc.paint(7647.,-40.,i,r.platforms,0)
		var left=r.platforms[m.hoist[0]];var right=r.platforms[m.hoist[1]]
		need(absf(left.y+right.y+20.)<.001,"Lift out of phase")
		need(absf(right.x0-left.x1-30.)<.001,"Broken pan spacing")
		for j in 2:
			var pan=r.platforms[m.hoist[j]]
			var line=sc._cables[j]
			need(absf(line.position.x-(pan.x0+pan.x1)*.0175)<.001 and absf(line.position.y+line.scale.y-3.34)<.001 and absf(line.position.y+pan.y*.035-.62)<.001,"Detached suspension "+str(i))
	print("L2: ",valid,"/",spans.size()," playable meshes matched; min underpass ",min_under,"; ",m.hazards.size()," thorns; ",m.gaps.size()," water breaks; ",types,"; no repeated hint; 8 saves; 2 wheel pivots; 188 counterweight and 142 sling phases. Errors ",errors.slice(0,8))
	g.queue_free()
	await process_frame
	quit(1 if not errors.is_empty() else 0)


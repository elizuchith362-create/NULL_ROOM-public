extends SceneTree
const A=preload("res://minigames/dark_ruins/game/ash_trail_art.gd")
const M=preload("res://minigames/dark_ruins/game/map_ash.gd")
const S=preload("res://minigames/dark_ruins/game/trail_surfaces.gd")
const Woodland=preload("res://minigames/dark_ruins/game/woodland_3.scn")

func _initialize()->void:
	var art=A.new()
	var data=M.new().build()
	art.setup(data)
	art.add_child(Woodland.instantiate())
	S.install(art,data)
	var valid:=true
	for band in art.planes:
		print(band.bank.map(func(m):return m.surface_get_array_len(0)))
	var props:=[]
	var clearance:=1000.
	for t:Dictionary in data.platforms:
		if t.kind!="shelf":continue
		if props.has(t.prop):valid=false
		props.push_back(t.prop)
		var part=art.get_node_or_null("Woodland/"+t.prop)
		if not part or not part.mesh or part.get_meta("walk_span",Vector3.INF).distance_to(Vector3(t.x0,t.x1,t.y))>.02:
			print(t.prop," wrong support")
			valid=false
			continue
		var minx:=INF
		var maxx:=-INF
		var vertices:PackedVector3Array=part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for pos in vertices:
			var x:float=pos.x/.035
			var y:float=-(pos.y-pos.z*(1.85/12.))/.035
			if absf(y-t.y)<=1.15 and pos.z > -14.*.035:
				minx=minf(x,minx)
				maxx=maxf(x,maxx)
		if absf(minx-t.x0)>1. or absf(maxx-t.x1)>1.:
			print(t.prop," visual lip ",[minx,maxx]," ≠ collider ",[t.x0,t.x1])
			valid=false
		for q:Dictionary in data.platforms:
			if q.kind=="floor" and q.x0<t.x1 and q.x1>t.x0:clearance=minf(clearance,q.y-t.y)
	print("Supports = ",props.size(),"; minimum headroom = ",clearance)
	if props.size()!=15 or clearance<43.:valid=false
	for rows in art.bins.values():
		for row in rows:
			if row[0]=="p" and row[4]=="shelf":
				print("Extra platform: ",row)
				valid=false
	for x in range(25,13600,120):art.paint(float(x),0.,101,data.platforms)
	art.free()
	if valid:print("L3_ART_CHECK_OK")
	quit(0 if valid else 1)

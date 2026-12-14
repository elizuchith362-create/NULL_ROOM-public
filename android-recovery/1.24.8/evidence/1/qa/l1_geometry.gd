extends SceneTree
func _initialize():
	var m=load("res://minigames/dark_ruins/game/map.gd").new().build()
	var w=load("res://minigames/dark_ruins/game/woodland_1.scn").instantiate()
	for n in w.get_children():
		print(n.name, " ", n.get_meta("walk_span",Vector3.INF)," ", n.position)
	for p in m.platforms:
		if p.kind=="shelf":
			assert(w.has_node(p.prop))
			assert(w.get_node(p.prop).get_meta("walk_span").distance_to(Vector3(p.x0,p.x1,p.y))<0.02)
	w.free()
	quit()

extends SceneTree
func _initialize()->void:
	var prop=preload("res://minigames/dark_ruins/game/woodland_3.scn").instantiate()
	for n in prop.get_children():
		if not n.has_meta("walk_span"):
			var bb=n.transform*n.get_aabb()
			print(n.name," xywhz=",[bb.get_center().x,bb.get_center().y,bb.size.x,bb.size.y,bb.get_center().z].map(func(x):return roundi(x/.035)), " vtx=", n.mesh.surface_get_array_len(0))
	prop.free()
	var d=preload("res://minigames/dark_ruins/game/map_ash.gd").new().build()
	print(d.sections,"\n",d.hazards,"\n",d.traps)
	for m in d.platforms:
		if m.kind!="floor":print(m)
	quit()

extends SceneTree
func _initialize():
	var n=load("res://minigames/dark_ruins/game/woodland_1.scn").instantiate()
	n.set_script(load("res://minigames/dark_ruins/game/aqueduct_drive.gd"))
	var s=PackedScene.new()
	assert(s.pack(n)==OK)
	var target=OS.get_cmdline_user_args()[0]
	var err=ResourceSaver.save(s,target,ResourceSaver.FLAG_COMPRESS)
	print("save ",error_string(err))
	n.free()
	quit(err)

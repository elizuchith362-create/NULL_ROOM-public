extends SceneTree
func _initialize():call_deferred("go")
func go():
	var g=load("res://minigames/dark_ruins/game/main.tscn").instantiate()
	g.embedded=true;root.add_child(g)
	await process_frame
	g.manual=true;g.enter_chapter(1,-1,true)
	var w=g.scenics.get_node("Woodland")
	var rover=g.run
	g.run.p.x=5100.; g.reset_camera(); g.visual(.01667)
	g.camx=5100.
	var top0:float=w.get_node("Hoist").position.y-0.102521
	var bot0:float=w.get_node("Hoist").position.y-3.042521
	var hoist=w.get_node("Hoist")
	var checked:=0
	for t in range(172):
		rover.clock=t
		rover.motion_platforms()
		w._process(0.)
		var pf:Dictionary=rover._moving_tiles[1]
		var top:float=hoist.position.y-.102521*hoist.scale.y
		var bot:float=hoist.position.y-3.042521*hoist.scale.y
		assert(absf(top-top0)<.0001)
		assert(absf(bot-bot0+(pf.y-pf.home_y)*.035)<.0001)
		var orientation:float=-TAU*float(t)/pf.period-float(pf.phase)
		assert(absf(wrapf(w.get_node("Wheel").rotation.z-orientation,-PI,PI))<.0001)
		checked+=1
	print("rig: ",checked," exact phases, fixed pulley tops, deck-following rope ends and fixed-tick waterwheel")
	g.set_game_active(false)
	g.music.close()
	for i in 12:await process_frame
	g.queue_free()
	await process_frame
	OS.delay_msec(350)
	quit()

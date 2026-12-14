extends SceneTree
func _initialize()->void:
	go.call_deferred()

func go()->void:
	var args:=OS.get_cmdline_user_args()
	var out:=args[0]
	var g=load("res://minigames/dark_ruins/game/main.tscn").instantiate()
	g.manual=true
	g.embedded=true
	root.add_child(g)
	g.hud.touch=true
	seed(3104)
	g.auto_start_level(3)
	g.preview_magic(0)
	g.confirm_magic()
	g.seen_section=0
	g.notice=0
	g.section_clock=0
	g.run.clock=101
	g.run.motion_platforms()
	for spot in args.slice(1):
		var vals=spot.split(":")
		var x:=float(vals[0])
		var y:=float(vals[1]) if vals.size()>1 else 0.
		if x>=5190 and x<=5252:y=g.run._moving_tiles[0].y
		g.run.p.x=x
		g.run.p.y=y
		g.run.section_index=0
		for section in g.map.sections:
			if section.x<=x:g.run.section_index=g.map.sections.find(section)
		g.seen_section=g.run.section_index
		g.reset_camera()
		g.visual(0.)
		await process_frame
		await RenderingServer.frame_post_draw
		var img:=root.get_texture().get_image()
		print("Snap ",spot," ",img.get_size()," ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," draw calls.")
		img.save_png(out+"/ash_%05d.png"%int(x))
	# Close audio before teardown; headless fixed-time steps can outrun
	# the worker's audio buffers at the end of a short-lived scene.
	g.music.close()
	g.queue_free()
	for i in 8:
		await process_frame
		OS.delay_msec(16)
	quit()

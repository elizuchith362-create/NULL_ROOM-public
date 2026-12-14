extends SceneTree
const PACK:=preload("res://minigames/dark_ruins/game/main.tscn")
func _initialize()->void:call_deferred(&"capture")
func capture()->void:
	var args:=OS.get_cmdline_user_args()
	var ch:=int(args[0])
	var output:=args[1]
	var points:=args[2].split(",") if args.size()>2 and not args[2].is_empty() else PackedStringArray()
	var game:=PACK.instantiate()
	game.set("embedded",true)
	root.add_child(game)
	await process_frame
	game.manual=true
	game.enter_chapter(ch,-1,true)
	game.run.state="play"
	game.hud.touch=true
	if points.is_empty():
		for p in game.map.checks:points.append(str(p.x))
	for i in points.size():
		var pieces:=points[i].split(":")
		var x:=float(pieces[0])
		var tile:Dictionary={}
		for p:Dictionary in game.map.platforms:
			if p.x0<=x and p.x1>=x and p.kind=="floor":tile=p
		if tile.is_empty():
			for p:Dictionary in game.map.platforms:
				if p.x0<=x and p.x1>=x and p.kind!="rescue":tile=p
		if tile.is_empty() and pieces.size()<2:continue
		game.run.p.x=x
		game.run.p.y=float(pieces[1]) if pieces.size()>=2 else tile.y
		game.run.p.ground=true
		game.reset_camera()
		for step in 3:await process_frame
		await RenderingServer.frame_post_draw
		var path:=output.path_join("ch%d_%02d.png"%[ch,i+1])
		assert(root.get_texture().get_image().save_png(path)==OK)
		print(path)
	game.set_game_active(false)
	game.music.close()
	for i in 8:await process_frame
	game.queue_free()
	await process_frame
	await process_frame
	quit()

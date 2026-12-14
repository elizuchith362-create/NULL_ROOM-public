extends SceneTree
# Compare a clean load and teardown before/after the chapter overlay.
func _initialize():call_deferred("run")
func run():
	var g=load("res://minigames/dark_ruins/game/main.tscn").instantiate()
	g.embedded=true
	root.add_child(g)
	g.fx_snd=false
	g.manual=true
	g.level2_room_ready=true
	g.saved={"level":2,"cleared_through":1,"cp":-1,"complete":false}
	g.command("continue")
	print("cleanup probe ",g.scenics.get_script().resource_path)
	g.set_process(false)
	g.music.close()
	g.queue_free()
	await process_frame
	await process_frame
	await create_timer(.65).timeout
	quit()


extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var screen := preload("res://title_screen.tscn").instantiate()
	root.add_child(screen)
	await process_frame
	screen.set("sound_enabled", true)
	screen.call("_set_master_audio_enabled", true)
	screen.call("_on_menu_pressed", 2)
	var cue := root.get_node_or_null("TitleMenuClick") as AudioStreamPlayer
	if cue == null or cue.stream == null or not cue.playing:
		push_error("Title menu audio: settings did not play a click")
		screen.queue_free()
		quit(1)
		return
	await cue.finished
	await process_frame
	screen.set("sound_enabled", false)
	screen.call("_on_menu_pressed", 2)
	if root.get_node_or_null("TitleMenuClick") != null:
		push_error("Title menu audio: muted press played a click")
		screen.queue_free()
		quit(1)
		return
	screen.queue_free()
	await process_frame
	print("Native title settings click and mute passed.")
	quit(0)

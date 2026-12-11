extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _fail(message: String) -> void:
	push_error("Bedroom Foley: " + message)
	quit(1)

func _run() -> void:
	var scene := load("res://main_world.tscn") as PackedScene
	if scene == null:
		_fail("Bedroom scene missing")
		return
	var world := scene.instantiate()
	root.add_child(world)
	await process_frame
	var players: Dictionary = world.get("room_audio_players")
	var expected := {
		"chair_pull": 0.56, "chair_push": 0.58,
		"curtain_raise": 0.82, "curtain_lower": 0.82
	}
	for cue in expected:
		var sound := players.get(cue) as AudioStreamPlayer
		if sound == null or sound.stream == null:
			_fail("Missing direction-specific cue: " + cue)
			return
		if absf(sound.stream.get_length() - expected[cue]) > 0.02:
			_fail("Cue does not match animation: " + cue)
			return
	for cue in ["ambient", "clock", "wardrobe", "door_lock", "lamp_switch", "drawer", "keyboard", "keyboard_b", "keyboard_c", "mirror"]:
		var sound := players.get(cue) as AudioStreamPlayer
		if sound == null or sound.stream == null or not sound.stream.resource_path.begins_with("res://Audio/BedroomFoley/"):
			_fail("Missing remastered room sound: " + cue)
			return
	var ambient := players["ambient"] as AudioStreamPlayer
	var clock := players["clock"] as AudioStreamPlayer
	if not ambient.playing or not clock.playing:
		_fail("Room and clock beds are not playing")
		return
	world.call("_toggle_window_blind")
	if not (players["curtain_raise"] as AudioStreamPlayer).playing:
		_fail("Curtain raise did not play")
		return
	world.call("_toggle_window_blind")
	if (players["curtain_raise"] as AudioStreamPlayer).playing or not (players["curtain_lower"] as AudioStreamPlayer).playing:
		_fail("Curtain reversal did not replace the active cue")
		return
	world.call("_sit_at_computer_chair")
	if not (players["chair_pull"] as AudioStreamPlayer).playing:
		_fail("Starting chair pull did not play a cue")
		return
	await create_timer(1.6).timeout
	world.call("_stand_from_computer_chair")
	await create_timer(0.08).timeout
	var chair_push := players["chair_push"] as AudioStreamPlayer
	var remaining := 2.0
	while not chair_push.playing and remaining > 0.0:
		await process_frame
		remaining -= maxf(0.001, chair_push.get_process_delta_time())
	if not chair_push.playing:
		_fail("Returning chair after standing did not play a cue")
		return
	if not ambient.playing or not clock.playing:
		_fail("Animation audio interrupted the ambient beds")
		return
	var steps: Array = world.get("real_footstep_clips")
	if steps.size() != 4:
		_fail("Original four wood footfalls were not loaded")
		return
	print("Bedroom Foley: remastered cues, both chair and curtain directions, continuous beds, original wood steps passed.")
	world.queue_free()
	await process_frame
	quit(0)

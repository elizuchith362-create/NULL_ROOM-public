extends SceneTree

var _world: Node3D

func _initialize() -> void:
	call_deferred("_run")

func _fail(message: String) -> void:
	push_error("Footstep audio smoke test failed: " + message)
	if is_instance_valid(_world):
		_world.free()
	quit(1)

func _run() -> void:
	var packed := load("res://main_world.tscn") as PackedScene
	if packed == null:
		_fail("Main bedroom scene could not be loaded")
		return
	_world = packed.instantiate() as Node3D
	if _world == null:
		_fail("Main bedroom root is not Node3D")
		return
	get_root().add_child(_world)
	await process_frame

	var players: Dictionary = _world.get("room_audio_players")
	var footsteps := players.get("footsteps") as AudioStreamPlayer
	if footsteps == null or footsteps.stream == null:
		_fail("Original wooden-floor footsteps stream is missing")
		return
	var constants: Dictionary = _world.get_script().get_script_constant_map()
	var clip_seconds := float(constants.get("FOOTSTEP_CLIP_SECONDS", 0.0))
	var source_step_seconds := float(constants.get("FOOTSTEP_SOURCE_STEP_SECONDS", 0.0))
	if clip_seconds <= 0.0 or source_step_seconds < clip_seconds:
		_fail("Footstep source slices are invalid or overlap")
		return

	_world.set("room_audio_unlocked", true)
	_world.call("_play_footstep")
	if not footsteps.playing:
		_fail("Footstep playback did not start")
		return
	var first_next_position := float(_world.get("footstep_source_position"))
	if first_next_position <= 0.0:
		_fail("Footstep source cursor did not advance to a distinct source window")
		return

	var cutoff_timer := _world.get("footstep_cutoff_timer") as Timer
	if cutoff_timer == null or cutoff_timer.is_stopped():
		_fail("Footstep one-shot cutoff timer did not start")
		return
	# Poll the timer state with a watchdog instead of awaiting the same timeout
	# signal whose callback stops the timer. This keeps the smoke test bounded.
	var cutoff_watchdog := create_timer(maxf(clip_seconds * 4.0, 2.0))
	while not cutoff_timer.is_stopped() and cutoff_watchdog.time_left > 0.0:
		await process_frame
	if not cutoff_timer.is_stopped():
		_fail("Footstep cutoff timer did not expire before the watchdog")
		return
	if footsteps.playing:
		_fail("Footstep clip continued beyond its one-shot cutoff")
		return

	_world.call("_play_footstep")
	if not footsteps.playing:
		_fail("Second discrete footstep did not restart")
		return
	if float(_world.get("footstep_source_position")) <= first_next_position:
		_fail("Second footstep reused the same source slice")
		return

	_world.call("_stop_footstep_clip")
	if footsteps.playing:
		_fail("Stopping movement did not immediately silence the footstep")
		return

	print("Footstep audio smoke test passed: original source, discrete one-shot playback, advancing source windows and immediate stop.")
	_world.queue_free()
	await process_frame
	quit(0)

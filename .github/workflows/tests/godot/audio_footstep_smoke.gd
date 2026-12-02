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
	if footsteps.stream.get_length() < 1.0:
		_fail("Original footstep source is unexpectedly short")
		return

	var constants: Dictionary = _world.get_script().get_script_constant_map()
	var clip_seconds := float(constants.get("FOOTSTEP_CLIP_SECONDS", 0.0))
	var source_step_seconds := float(constants.get("FOOTSTEP_SOURCE_STEP_SECONDS", 0.0))
	var interval_min := float(constants.get("FOOTSTEP_INTERVAL_MIN", 0.0))
	var interval_max := float(constants.get("FOOTSTEP_INTERVAL_MAX", 0.0))
	if clip_seconds < 0.30 or clip_seconds > 0.38:
		_fail("Footstep slice duration is outside the clean transient window: %.3f" % clip_seconds)
		return
	if source_step_seconds < clip_seconds + 0.08:
		_fail("Adjacent source slices overlap")
		return
	if interval_min < 0.40 or interval_max > 0.60 or interval_min >= interval_max:
		_fail("Walking cadence is outside the natural interval range")
		return

	_world.set("room_audio_unlocked", true)
	_world.call("_play_footstep")
	if not footsteps.playing:
		_fail("Footstep playback did not start")
		return
	var first_next_position := float(_world.get("footstep_source_position"))
	if absf(first_next_position - source_step_seconds) > 0.001:
		_fail("Footstep source cursor did not advance by one distinct step")
		return

	await create_timer(clip_seconds + 0.12).timeout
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

	print("Footstep audio smoke test passed: original source, %.2fs slices, %.2f-%.2fs cadence, non-overlapping source windows." % [
		clip_seconds, interval_min, interval_max
	])
	_world.queue_free()
	await process_frame
	quit(0)

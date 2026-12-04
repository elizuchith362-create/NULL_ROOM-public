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
	var step_a := players.get("footsteps_a") as AudioStreamPlayer
	var step_b := players.get("footsteps_b") as AudioStreamPlayer
	if step_a == null or step_a.stream == null or step_b == null or step_b.stream == null:
		_fail("Both supplied short wooden-floor footstep recordings must load")
		return

	_world.set("room_audio_unlocked", true)
	_world.call("_play_footstep")
	var first_variant := int(_world.get("footstep_variant"))
	var first_player := step_a if first_variant == 1 else step_b
	var second_player := step_b if first_variant == 1 else step_a
	if not first_player.playing:
		_fail("First wooden footstep one-shot did not start")
		return

	_world.call("_play_footstep")
	var second_variant := int(_world.get("footstep_variant"))
	if second_variant == first_variant:
		_fail("Consecutive steps did not alternate their source recordings")
		return
	if not second_player.playing or first_player.playing:
		_fail("Alternating footstep playback overlapped or failed to replace the previous step")
		return

	_world.call("_stop_footstep_clip")
	if step_a.playing or step_b.playing:
		_fail("Stopping movement did not immediately silence both footstep players")
		return

	print("Footstep audio smoke test passed: both supplied WAVs load, alternate without overlap, and stop immediately.")
	_world.queue_free()
	await process_frame
	quit(0)

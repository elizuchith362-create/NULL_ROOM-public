extends SceneTree

const ROOM_AUDIO_GAIN_DOUBLING_DB: float = 6.0206
const ORIGINAL_WOOD_FOOTSTEP_PATH: String = "res://Audio/NULL_ROOM_Audio/freesound_community-footsteps-on-wooden-floor-26822 (1).mp3"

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
		_fail("The original wooden-floor MP3 recording must load")
		return
	var original_stream := footsteps.stream as AudioStreamMP3
	if original_stream == null or not original_stream.loop:
		_fail("Footsteps must use the original looping wooden-floor MP3, not short modified WAV clips")
		return
	if original_stream.resource_path != ORIGINAL_WOOD_FOOTSTEP_PATH:
		_fail("Footsteps loaded the wrong source file: " + original_stream.resource_path)
		return
	if not is_equal_approx(footsteps.volume_db, -8.0 + ROOM_AUDIO_GAIN_DOUBLING_DB):
		_fail("Footstep mix must be exactly twice the original linear amplitude")
		return

	var original_volumes := {
		"ambient": -10.0,
		"footsteps": -8.0,
		"wardrobe": -6.0,
		"door_lock": -8.0,
		"lamp_switch": -8.0,
		"clock": -18.0
	}
	for audio_name in original_volumes:
		var audio_player := players.get(audio_name) as AudioStreamPlayer
		var expected_volume_db := float(original_volumes[audio_name]) + ROOM_AUDIO_GAIN_DOUBLING_DB
		if audio_player == null or not is_equal_approx(audio_player.volume_db, expected_volume_db):
			_fail("Unexpected or missing doubled volume for " + audio_name)
			return

	_world.set("room_audio_unlocked", true)
	_world.call("_start_room_ambience")
	var ambience := players.get("ambient") as AudioStreamPlayer
	var clock := players.get("clock") as AudioStreamPlayer
	if ambience == null or not ambience.playing or clock == null or not clock.playing:
		_fail("Original ambience and clock layers must start after audio unlock")
		return

	var clips: Array = _world.get("real_footstep_clips")
	if clips.size() != 4:
		_fail("Expected four short recordings cut from original wooden-floor MP3")
		return
	_world.call("_play_footstep")
	if not footsteps.playing or not (footsteps.stream is AudioStreamWAV):
		_fail("Original wooden-floor one-shot did not start")
		return
	var first_stream := footsteps.stream
	_world.call("_play_footstep")
	if not footsteps.playing or footsteps.stream == first_stream:
		_fail("Recorded footsteps did not alternate")
		return
	_world.call("_stop_footstep_clip")
	if bool(_world.get("footstep_was_moving")):
		_fail("Movement gate did not reset")
		return
	print("Recorded wooden footsteps and doubled room audio passed.")
	_world.queue_free()
	await process_frame
	quit(0)

extends SceneTree

var _world: Node3D

func _initialize() -> void:
	call_deferred("_run")

func _fail(message: String) -> void:
	push_error("Room audio smoke test failed: " + message)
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
	for sound_name in ["ambient", "footstep_01", "footstep_02", "wardrobe", "door_lock", "lamp_switch", "clock"]:
		var player := players.get(sound_name) as AudioStreamPlayer
		if player == null or player.stream == null:
			_fail("Original room audio stream is missing: " + sound_name)
			return

	var constants: Dictionary = _world.get_script().get_script_constant_map()
	var audio_files: Dictionary = constants.get("ROOM_AUDIO_FILES", {})
	for sound_name in ["ambient", "footstep_01", "footstep_02", "wardrobe", "lamp_switch"]:
		var path := str(audio_files.get(sound_name, ""))
		if path.is_empty() or not ResourceLoader.exists(path):
			_fail("Expected restored WAV resource is not importable: " + sound_name + " (" + path + ")")
			return

	_world.set("room_audio_unlocked", true)
	_world.call("_play_footstep")
	var first := players.get("footstep_01") as AudioStreamPlayer
	if first == null or not first.playing:
		_fail("First short wooden-floor footstep did not start")
		return
	_world.call("_stop_room_sound", "footstep_01")
	_world.call("_play_footstep")
	var second := players.get("footstep_02") as AudioStreamPlayer
	if second == null or not second.playing:
		_fail("Alternating second wooden-floor footstep did not start")
		return

	_world.call("_stop_room_sound", "footstep_02")
	_world.call("_start_room_ambience")
	var ambience := players.get("ambient") as AudioStreamPlayer
	if ambience == null or not ambience.playing:
		_fail("Original room ambience did not start after audio unlock")
		return

	print("Room audio smoke test passed: original WAV ambience, alternating short footsteps, wardrobe, lamp, clock and door interaction streams are loaded.")
	_world.queue_free()
	await process_frame
	quit(0)

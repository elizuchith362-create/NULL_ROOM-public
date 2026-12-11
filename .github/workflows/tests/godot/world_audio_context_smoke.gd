extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _fail(message: String) -> void:
	push_error("World audio context: " + message)
	quit(1)

func _run() -> void:
	var world := (load("res://main_world.tscn") as PackedScene).instantiate()
	root.add_child(world)
	await process_frame
	var players: Dictionary = world.get("room_audio_players")
	var ambience := players.get("ambient") as AudioStreamPlayer
	var clock := players.get("clock") as AudioStreamPlayer
	var wardrobe := players.get("wardrobe") as AudioStreamPlayer
	var keyboard := players.get("keyboard") as AudioStreamPlayer
	var master := AudioServer.get_bus_index("Master")
	if not ambience.playing or not clock.playing:
		_fail("bedroom should start with both normal loops")
		return
	world.call("_play_room_sound", "wardrobe")
	world.call("_play_footstep")
	world.call("_open_computer_terminal")
	if ambience.playing or clock.playing or wardrobe.playing or players["footsteps"].playing:
		_fail("bedroom sounds leak into the computer desktop")
		return
	var fan := players.get("computer_idle") as AudioStreamPlayer
	if fan == null or not fan.playing or not (fan.stream is AudioStreamOggVorbis and fan.stream.loop):
		_fail("desktop does not loop an independent computer bed")
		return
	world.call("_play_room_sound", "keyboard")
	world.call("_play_footstep")
	world.call("_start_room_ambience")
	if not fan.playing or keyboard.playing or ambience.playing or players["footsteps"].playing:
		_fail("desktop should allow only its computer bed")
		return
	world.call("_set_minigame_audio_active", true)
	if fan.playing or not AudioServer.is_bus_mute(master):
		_fail("launching game left Godot audio audible")
		return
	for sound in players.values():
		if sound.playing:
			_fail("a previous world sound continued into the minigame")
			return
	world.call("_start_room_ambience")
	world.call("_play_room_sound", "computer_idle")
	if fan.playing or ambience.playing:
		_fail("gameplay allowed a world sound to restart")
		return
	world.call("_set_minigame_audio_active", false)
	if AudioServer.is_bus_mute(master) or not fan.playing or ambience.playing or clock.playing:
		_fail("returning to the open desktop did not restore only the fan")
		return
	world.call("_close_computer_terminal")
	if fan.playing or not ambience.playing or not clock.playing:
		_fail("closing desktop did not restore the room")
		return
	AudioServer.set_bus_mute(master, true)
	world.call("_set_minigame_audio_active", true)
	world.call("_set_minigame_audio_active", false)
	if not AudioServer.is_bus_mute(master):
		_fail("leaving game cleared the prior mute setting")
		return
	AudioServer.set_bus_mute(master, false)
	world.queue_free()
	await process_frame
	print("Bedroom, computer-only, game-only and return audio isolation passed.")
	quit(0)

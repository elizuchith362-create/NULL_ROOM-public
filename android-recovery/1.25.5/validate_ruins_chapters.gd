extends SceneTree

# Independent CI smoke test, not a complete playthrough.
func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> bool:
	if not ok:
		push_error("D_RUINS_TEST: " + message)
		quit(1)
		return false
	print("D_RUINS_TEST_OK: " + message)
	return true

func _run() -> void:
	if not _check(OS.get_user_data_dir().begins_with(OS.get_environment("XDG_DATA_HOME") + "/"), "isolated storage"):
		return
	if not _check(change_scene_to_file("res://minigames/dark_ruins/game/main.tscn") == OK, "load minigame"):
		return
	await scene_changed
	for chapter in range(1, 7):
		var game := current_scene
		if not _check(is_instance_valid(game) and game.has_method("auto_start_level"), "minigame controller"):
			return
		game.call("auto_start_level", chapter)
		for i in range(60):
			await process_frame
		if not _check(int(game.get("level_id")) == chapter and game.get("map") != null, "chapter %d initialized" % chapter):
			return
		game = null
	unload_current_scene()
	for i in range(30):
		await process_frame
	await create_timer(0.25).timeout
	print("D_RUINS_TEST_COMPLETE")
	quit(0)

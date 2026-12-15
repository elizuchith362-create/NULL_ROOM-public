extends SceneTree

# Test-only runner: verify the title actually enters the tree, then release
# it before quitting so forced shutdown is not confused with load failure.
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var result := change_scene_to_file("res://title_screen.tscn")
	if result != OK:
		push_error("D_RECOVERY: title scene load returned %s" % result)
		quit(1)
		return
	await scene_changed
	for i in range(180):
		await process_frame
	if not is_instance_valid(current_scene) or current_scene.scene_file_path != "res://title_screen.tscn":
		push_error("D_RECOVERY: title scene is not active")
		quit(1)
		return
	var buttons: Variant = current_scene.get("menu_buttons")
	if not (buttons is Array) or buttons.size() != 4:
		push_error("D_RECOVERY: expected four title menu buttons")
		quit(1)
		return
	print("D_RECOVERY_TITLE_READY: 4 menu buttons after 180 frames")
	buttons = null
	# Leave the scene through Godot's normal tree lifecycle. Allow audio
	# and deferred node deletion to settle before requesting process exit.
	unload_current_scene()
	for i in range(30):
		await process_frame
	await create_timer(0.25).timeout
	if current_scene != null:
		push_error("D_RECOVERY: title scene not unloaded")
		quit(1)
		return
	print("D_RECOVERY_TITLE_UNLOADED")
	quit(0)

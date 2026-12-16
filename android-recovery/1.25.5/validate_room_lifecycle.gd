extends SceneTree

# CI-only test. Exercise the real title-to-bedroom transition and door
# controllers using an isolated save. Synthetic door positions are not
# a substitute for physical walking, raycast aiming or a rendered test.
const Store = preload("res://native_persistence.gd")
const Hall = preload("res://hallway_runtime.gd")

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, detail: String) -> bool:
	if not ok:
		push_error("D_ROOM_TEST: " + detail)
		quit(1)
		return false
	print("D_ROOM_TEST_OK: " + detail)
	return true

func _wait_for_room() -> bool:
	var deadline := Time.get_ticks_msec() + 90000
	while Time.get_ticks_msec() < deadline:
		if is_instance_valid(current_scene) and current_scene.scene_file_path == "res://main_world.tscn":
			if is_instance_valid(current_scene.get("room_pause")) and root.get_node_or_null("NullRoomLoading") == null:
				return true
		await process_frame
	return false

func _run() -> void:
	if not _check(OS.has_environment("D_RECOVERY_ISOLATED") and OS.get_user_data_dir().begins_with(OS.get_environment("XDG_DATA_HOME") + "/"), "isolated test storage"):
		return
	if not _check(Store.set_room_state(Store.ROOM_PROGRESS, Store.PROLOGUE_COMPLETED, true), "seed isolated continue save"):
		return
	if not _check(change_scene_to_file("res://title_screen.tscn") == OK, "title scene requested"):
		return
	await scene_changed
	await process_frame
	var menu: Array = current_scene.get("menu_buttons")
	if not _check(menu.size() == 4 and not menu[0].disabled, "Continue enabled for seeded save"):
		return
	menu[0].pressed.emit()
	menu = []
	if not _check(await _wait_for_room(), "real Continue transition completes bedroom initialization"):
		return
	var room := current_scene
	var pause_ui: Control = room.get("room_pause")
	if not _check(is_instance_valid(pause_ui) and pause_ui.call("open_menu") and paused, "redesigned pause menu pauses the actual room"):
		return
	await process_frame
	await process_frame
	var shell: PanelContainer = pause_ui.get("_card")
	var safe: Rect2 = pause_ui.call("_safe_bounds")
	if not _check(shell.is_visible_in_tree() and safe.encloses(shell.get_global_rect()), "pause menu fits safe bounds"):
		return
	for key in ["_resume", "_settings", "_return"]:
		var button: Button = pause_ui.get(key)
		if not _check(button.is_visible_in_tree() and button.size.y >= 48.0 and shell.get_global_rect().encloses(button.get_global_rect()), "usable pause action " + key):
			return
	pause_ui.get("_settings").pressed.emit()
	await process_frame
	if not _check(paused and pause_ui.get("settings_overlay").is_visible_in_tree(), "settings opens while paused"):
		return
	pause_ui.call("_back")
	await process_frame
	if not _check(paused and shell.is_visible_in_tree(), "settings returns to pause"):
		return
	pause_ui.get("_return").pressed.emit()
	await process_frame
	if not _check(paused and pause_ui.get("_confirm").is_visible_in_tree(), "return title confirmation opens"):
		return
	pause_ui.get("_cancel_exit").pressed.emit()
	await process_frame
	if not _check(paused and shell.is_visible_in_tree(), "confirmation cancel returns to menu"):
		return
	pause_ui.get("_resume").pressed.emit()
	await process_frame
	if not _check(not paused and not pause_ui.get("opened") and not shell.is_visible_in_tree(), "resume restores game"):
		return
	pause_ui = null
	shell = null
	var hall: RefCounted = room.get("hallway")
	if not _check(hall != null and is_instance_valid(hall.get("root")) and is_instance_valid(hall.get("bathroom")) and is_instance_valid(hall.get("kitchen")), "all three authored spaces installed"):
		return
	var expected := {}
	for key in ["bedroom", "bath", "cook"]:
		var door: RefCounted = hall.get(key)
		if not _check(door != null and is_instance_valid(door.get("button")), "door controller exists: " + key):
			return
		var area: Area3D = door.get("button")
		var hinge: Node3D = door.get("hinge")
		if not _check(area.is_in_group("door_interaction") and area.collision_layer == 2 and is_instance_valid(hinge.get_node_or_null("DoorBody/CollisionShape3D")), "door registered with sensor and solid: " + key):
			return
		var sample := hinge.global_position + hinge.global_basis.z.normalized() * 3.0
		if not _check(hall.call("toggle", area, sample), "open door: " + key):
			return
		for i in range(90):
			hall.call("advance", 1.0 / 60.0, sample)
		var settled: int = door.get("settled")
		if not _check(settled != 0 and not door.call("moving"), "open settles: " + key):
			return
		expected[door.get("id")] = settled
		if not _check(hall.call("toggle", area, sample), "close door: " + key):
			return
		for i in range(90):
			hall.call("advance", 1.0 / 60.0, sample)
		if not _check(door.get("settled") == 0 and not door.call("moving"), "close settles: " + key):
			return
		if not _check(hall.call("toggle", area, sample), "reopen door: " + key):
			return
		for i in range(90):
			hall.call("advance", 1.0 / 60.0, sample)
		expected[door.get("id")] = door.get("settled")
	var saved: Variant = Store.read_room_state().get_value(Store.ROOM_PROGRESS, Hall.SAVE_KEY, {})
	if not _check(saved is Dictionary and saved == expected, "all settled door states persisted"):
		return
	hall = null
	room = null
	unload_current_scene()
	for i in range(30):
		await process_frame
	if not _check(change_scene_to_file("res://main_world.tscn") == OK, "reload bedroom requested"):
		return
	if not _check(await _wait_for_room(), "bedroom reload completes"):
		return
	hall = current_scene.get("hallway")
	for key in ["bedroom", "bath", "cook"]:
		var door: RefCounted = hall.get(key)
		if not _check(door.get("settled") == expected[door.get("id")], "door state restored: " + key):
			return
	hall = null
	unload_current_scene()
	for i in range(30):
		await process_frame
	await create_timer(0.25).timeout
	print("D_ROOM_TEST_COMPLETE")
	quit(0)

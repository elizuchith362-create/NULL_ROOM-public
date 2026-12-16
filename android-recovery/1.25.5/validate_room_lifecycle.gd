extends SceneTree

# CI-only test. Exercise the real title-to-bedroom transition and door
# controllers using an isolated save. Synthetic door positions are not
# a substitute for physical walking, raycast aiming or a rendered test.
const Store = preload("res://native_persistence.gd")
const Hall = preload("res://hallway_runtime.gd")
const Look = preload("res://look_settings.gd")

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
	var pause_audio: AudioStreamPlayer = pause_ui.get("_pause_cue")
	if not _check(is_instance_valid(pause_audio) and pause_audio.stream != null and pause_audio.stream.resource_path.ends_with("/painted/pause_ui.wav") and pause_audio.process_mode == Node.PROCESS_MODE_ALWAYS and pause_audio.get_parent() == pause_ui, "independent scene-owned painted pause audio"):
		return
	var channels: Dictionary = room.get("room_audio_players")
	for cue in ["door_open", "door_close"]:
		var audio: AudioStreamPlayer = channels.get(cue)
		if not _check(is_instance_valid(audio) and audio.stream != null and audio.stream.resource_path.ends_with("/painted/" + cue + ".wav"), "distinct imported door Foley " + cue):
			return
	channels = {}
	pause_audio = null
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
	await process_frame
	var overlay: Control = pause_ui.get("settings_overlay")
	var panel: PanelContainer = pause_ui.get("setting_panel")
	var scroll: ScrollContainer = pause_ui.get("_settings_scroll")
	var paper: TextureRect = pause_ui.get("_settings_paper")
	var back: Button = overlay.find_child("SettingsBackButton", true, false)
	var heading: Control = overlay.find_child("PaintedSettingsHeader", true, false)
	if not _check(is_instance_valid(scroll) and is_instance_valid(back) and is_instance_valid(heading) and is_instance_valid(paper), "painted settings nodes exist"):
		return
	if not _check(paper.is_visible_in_tree() and safe.encloses(panel.get_global_rect()) and safe.encloses(back.get_global_rect()) and not scroll.is_ancestor_of(back) and not scroll.is_ancestor_of(heading), "settings fit safe bounds with fixed heading and return action"):
		return
	var master: HSlider = overlay.find_child("MasterVolumeSlider", true, false)
	var look: HSlider = overlay.find_child("LookSensitivitySlider", true, false)
	var quality: OptionButton = overlay.find_child("GraphicsQualitySelector", true, false)
	var native_ui: CheckButton = overlay.find_child("NativeInterfaceResolution", true, false)
	if not _check(is_instance_valid(master) and is_instance_valid(look) and is_instance_valid(quality) and is_instance_valid(native_ui), "all four original preference controls remain"):
		return
	if not _check(master.get_theme_stylebox("slider") is StyleBoxTexture and look.get_theme_stylebox("slider") is StyleBoxTexture and quality.get_popup().get_theme_stylebox("panel") is StyleBoxTexture and quality.item_count == 3, "painted slider and three-option quality menu"):
		return
	var old_volume := master.value
	var old_look := look.value
	var old_quality := quality.selected
	var old_native := native_ui.button_pressed
	master.value = 73.0
	look.value = 115.0
	quality.select(2)
	quality.item_selected.emit(2)
	native_ui.button_pressed = not old_native
	var cfg := ConfigFile.new()
	if not _check(cfg.load(Look.FILE) == OK and is_equal_approx(float(cfg.get_value("audio", "master_volume_percent", -1)), 73.0) and is_equal_approx(float(cfg.get_value(Look.SECTION, Look.key(bool(room.get("mobile_controls_active"))), -1)), 115.0) and int(cfg.get_value("graphics", "quality", -1)) == 2 and bool(cfg.get_value("graphics", "native_ui", old_native)) == not old_native, "painted settings still write original preference keys"):
		return
	master.value = old_volume
	look.value = old_look
	quality.select(old_quality)
	quality.item_selected.emit(old_quality)
	native_ui.button_pressed = old_native
	pause_ui.call("_back")
	await process_frame
	if not _check(paused and shell.is_visible_in_tree(), "settings returns to pause"):
		return
	pause_ui.get("_return").pressed.emit()
	await process_frame
	if not _check(paused and pause_ui.get("_confirm").is_visible_in_tree() and pause_ui.get("_confirm_paper").is_visible_in_tree() and safe.encloses(pause_ui.get("_confirm").get_global_rect()), "painted return title confirmation opens within safe bounds"):
		return
	pause_ui.get("_cancel_exit").pressed.emit()
	await process_frame
	if not _check(paused and shell.is_visible_in_tree() and not pause_ui.get("_confirm_paper").is_visible_in_tree(), "confirmation cancel restores main paper and menu"):
		return
	pause_ui.get("_resume").pressed.emit()
	await process_frame
	if not _check(not paused and not pause_ui.get("opened") and not shell.is_visible_in_tree(), "resume restores game"):
		return
	if not _check(pause_ui.get("_page_tween") == null, "pause tween released on resume"):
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
		if not _check(not hall.call("is_open", area), "closed door selects opening cue: " + key):
			return
		if not _check(hall.call("toggle", area, sample), "open door: " + key):
			return
		for i in range(90):
			hall.call("advance", 1.0 / 60.0, sample)
		var settled: int = door.get("settled")
		if not _check(settled != 0 and not door.call("moving"), "open settles: " + key):
			return
		expected[door.get("id")] = settled
		if not _check(hall.call("is_open", area), "open door selects closing cue: " + key):
			return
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
	print("D_ROOM_LIFECYCLE_ORPHANS: ", Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	print("D_ROOM_TEST_COMPLETE")
	quit(0)

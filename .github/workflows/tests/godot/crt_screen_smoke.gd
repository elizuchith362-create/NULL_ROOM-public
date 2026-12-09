extends SceneTree

func _initialize() -> void:
	call_deferred("_run_crt_screen_smoke_test")



func _run_crt_screen_smoke_test() -> void:
	var packed_scene := load("res://main_world.tscn") as PackedScene
	if packed_scene == null:
		_fail("Unable to load res://main_world.tscn")
		return

	var world := packed_scene.instantiate() as Node3D
	if world == null:
		_fail("Main world scene root is not a Node3D")
		return
	get_root().add_child(world)
	await process_frame

	var overlay := _find_named_node(world, "ImportedCRTGlassOverlay") as MeshInstance3D
	if overlay == null or not (overlay.mesh is ArrayMesh):
		_fail("CRT glass overlay was not generated from the active uploaded computer GLB")
		return

	var mesh := overlay.mesh as ArrayMesh
	if mesh.get_surface_count() == 0:
		_fail("CRT overlay should contain exactly one mesh surface")
		return
	var arrays: Array = mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	if vertices.is_empty():
		_fail("CRT overlay contains no renderable vertices")
		return
	if normals.size() != vertices.size() or uvs.size() != vertices.size():
		_fail("CRT overlay must preserve a normal and UV for every vertex")
		return
	var glass_bounds := mesh.get_aabb()
	if glass_bounds.size.x < 0.30 or glass_bounds.size.y < 0.23:
		_fail("CRT glass overlay must cover the complete display instead of isolated jagged triangles: %s" % str(glass_bounds.size))
		return

	var imported_computer_profile := world.get_node_or_null("BedroomFurniture/Desk/ImportedVintageComputerSet") as Node3D
	if imported_computer_profile == null:
		_fail("Imported computer root is missing")
		return
	if not bool(imported_computer_profile.get_meta("uses_new_computer_profile", false)):
		_fail("Legacy computer profile must not be used after replacement")
		return
	if glass_bounds.size.x < 0.60 or glass_bounds.size.y < 0.33:
		_fail("Replacement CRT cap does not span the measured full-width glass: %s" % str(glass_bounds.size))
		return
	if str(imported_computer_profile.get_meta("source_model_path", "")) != "res://assets/furniture/vintage_computer_set_20261206.glb":
		_fail("Replacement computer profile did not load the new GLB path")
		return

	var screen_material := overlay.material_override as ShaderMaterial
	if screen_material == null:
		_fail("CRT overlay ShaderMaterial is missing")
		return
	var screen_light := world.get_node_or_null("BedroomFurniture/Desk/ComputerScreenLight") as OmniLight3D
	if screen_light == null:
		_fail("Computer screen light node is missing")
		return

	# Verify that the imported computer and tabletop are present and renderable.
	var imported_computer := world.get_node_or_null("BedroomFurniture/Desk/ImportedVintageComputerSet") as Node3D
	var tabletop := world.get_node_or_null("BedroomFurniture/Desk/Top") as MeshInstance3D
	if imported_computer == null or tabletop == null or tabletop.mesh == null:
		_fail("Imported computer assembly or desk tabletop mesh is missing")
		return
	var computer_meshes := imported_computer.find_children("*", "MeshInstance3D", true, false)
	if computer_meshes.is_empty():
		_fail("Imported computer has no renderable mesh instances")
		return
	var has_visible_computer_mesh := false
	for candidate in computer_meshes:
		var computer_mesh := candidate as MeshInstance3D
		if computer_mesh != null and computer_mesh.visible and computer_mesh.mesh != null and computer_mesh.mesh.get_surface_count() > 0:
			has_visible_computer_mesh = true
			break
	if not has_visible_computer_mesh or tabletop.mesh.get_surface_count() == 0:
		_fail("Imported computer or tabletop has no visible geometry")
		return

	var initial_power := float(screen_material.get_shader_parameter("crt_power"))
	if not is_zero_approx(initial_power) or not is_zero_approx(screen_light.light_energy):
		_fail("CRT should start fully powered off")
		return
	if bool(world.get("computer_screen_is_on")):
		_fail("CRT power state should start off")
		return

	# Confirm the screen starts dark, then exercise the real boot and shutdown tweens.
	world.call("_set_computer_screen_power", true, true)
	var boot_tween := world.get("computer_screen_tween") as Tween
	if boot_tween == null:
		_fail("CRT boot tween was not created")
		return
	world.call("_set_computer_screen_power", true, true)
	var repeated_boot_tween := world.get("computer_screen_tween") as Tween
	if repeated_boot_tween != boot_tween:
		_fail("A repeated power-on request restarted the active boot tween")
		return
	await boot_tween.finished
	var animated_on_value := float(screen_material.get_shader_parameter("crt_power"))
	if not is_equal_approx(animated_on_value, 1.0) or is_zero_approx(screen_light.light_energy):
		_fail("CRT boot animation did not reach the powered-on state")
		return

	world.call("_set_computer_screen_power", false, true)
	var shutdown_tween := world.get("computer_screen_tween") as Tween
	if shutdown_tween == null:
		_fail("CRT shutdown tween was not created")
		return
	await shutdown_tween.finished
	var animated_off_value := float(screen_material.get_shader_parameter("crt_power"))
	if not is_zero_approx(animated_off_value) or not is_zero_approx(screen_light.light_energy):
		_fail("CRT shutdown animation did not reach the powered-off state")
		return

	# Interrupt a second boot halfway through. Shutdown must continue from the current value,
	# rather than resetting the shader to full brightness for one frame.
	world.call("_set_computer_screen_power", true, true)
	var interrupted_boot_tween := world.get("computer_screen_tween") as Tween
	if interrupted_boot_tween == null:
		_fail("Interrupted CRT boot tween was not created")
		return
	while is_equal_approx(float(screen_material.get_shader_parameter("crt_power")), 0.0) and interrupted_boot_tween.is_running():
		await process_frame
	var before_interrupted_shutdown := float(screen_material.get_shader_parameter("crt_power"))
	world.call("_set_computer_screen_power", false, true)
	await process_frame
	var after_interrupted_shutdown := float(screen_material.get_shader_parameter("crt_power"))
	if after_interrupted_shutdown > before_interrupted_shutdown and not is_equal_approx(after_interrupted_shutdown, before_interrupted_shutdown):
		_fail("Interrupting CRT boot caused a brightness jump during shutdown")
		return
	var interrupted_shutdown_tween := world.get("computer_screen_tween") as Tween
	if interrupted_shutdown_tween == null:
		_fail("Interrupted CRT shutdown tween was not created")
		return
	# The shader fade and screen-light fade are separate tweens with different durations.
	# Wait for both to settle; awaiting only the shader tween races the light fade.
	var interrupted_light_tween := world.get("computer_screen_light_tween") as Tween
	var shutdown_watchdog := create_timer(1.0)
	while (interrupted_shutdown_tween.is_running() or (interrupted_light_tween != null and interrupted_light_tween.is_running())) and shutdown_watchdog.time_left > 0.0:
		await process_frame
	if interrupted_shutdown_tween.is_running() or (interrupted_light_tween != null and interrupted_light_tween.is_running()):
		_fail("Interrupted CRT shutdown did not finish before the watchdog")
		return
	if not is_zero_approx(float(screen_material.get_shader_parameter("crt_power"))) or not is_zero_approx(screen_light.light_energy):
		_fail("Interrupted CRT boot did not shut down cleanly")
		return

	# Interrupt shutdown with another power-on. The screen must resume without flashing black.
	world.call("_set_computer_screen_power", true, false)
	world.call("_set_computer_screen_power", false, true)
	var interrupted_shutdown := world.get("computer_screen_tween") as Tween
	if interrupted_shutdown == null:
		_fail("Second CRT shutdown tween was not created")
		return
	while is_equal_approx(float(screen_material.get_shader_parameter("crt_power")), 1.0) and interrupted_shutdown.is_running():
		await process_frame
	var before_interrupted_boot := float(screen_material.get_shader_parameter("crt_power"))
	world.call("_set_computer_screen_power", true, true)
	await process_frame
	var after_interrupted_boot := float(screen_material.get_shader_parameter("crt_power"))
	if after_interrupted_boot < before_interrupted_boot and not is_equal_approx(after_interrupted_boot, before_interrupted_boot):
		_fail("Interrupting CRT shutdown caused a brightness drop during power-on")
		return
	var resumed_boot_tween := world.get("computer_screen_tween") as Tween
	if resumed_boot_tween == null:
		_fail("Resumed CRT boot tween was not created")
		return
	await resumed_boot_tween.finished
	if not is_equal_approx(float(screen_material.get_shader_parameter("crt_power")), 1.0) or is_zero_approx(screen_light.light_energy):
		_fail("Interrupted CRT shutdown did not resume to the powered-on state")
		return

	# Also verify that non-animated synchronization is immediate in both directions.
	world.call("_set_computer_screen_power", true, false)
	var powered_value := float(screen_material.get_shader_parameter("crt_power"))
	if not is_equal_approx(powered_value, 1.0) or is_zero_approx(screen_light.light_energy) or not bool(world.get("computer_screen_is_on")):
		_fail("Immediate CRT power-on did not enable both the shader and screen light")
		return

	world.call("_set_computer_screen_power", false, false)
	var unpowered_value := float(screen_material.get_shader_parameter("crt_power"))
	if not is_zero_approx(unpowered_value) or not is_zero_approx(screen_light.light_energy) or bool(world.get("computer_screen_is_on")):
		_fail("Immediate CRT power-off did not disable both the shader and screen light")
		return

	# Build the mobile interaction controls; pointer separation is covered by the
	# dedicated mobile_multitouch_smoke test to avoid duplicated input simulation.
	world.set("mobile_controls_active", true)
	world.call("_build_mobile_controls")
	await process_frame

	# Test the actual raycast/button path from in front of the desk chair.
	# The smoke test must not bypass _get_look_target() or call the seat function directly.
	var chair := world.get_node_or_null("BedroomFurniture/ComputerChairMotionRoot/DeskChair") as Node3D
	var computer_target := world.get_node_or_null("BedroomFurniture/Desk/ComputerInteraction") as Area3D
	var player_after_joystick := world.get_node("Player") as CharacterBody3D
	var camera_for_touch_test := world.get_node("Player/Head/Camera3D") as Camera3D
	if chair == null or computer_target == null or player_after_joystick == null or camera_for_touch_test == null:
		_fail("Reparented desk chair, player, camera or computer interaction Area3D is missing")
		return
	player_after_joystick.global_position = Vector3(chair.global_position.x, 1.0, chair.global_position.z + 1.35)
	player_after_joystick.velocity = Vector3.ZERO

	camera_for_touch_test.look_at(computer_target.global_position, Vector3.UP)
	var head_for_touch_test := world.get_node("Player/Head") as Node3D
	player_after_joystick.force_update_transform()
	head_for_touch_test.force_update_transform()
	camera_for_touch_test.force_update_transform()
	await physics_frame
	await physics_frame
	if not computer_target.is_in_group("computer_interaction") or not bool(world.call("_is_interaction_target", computer_target)):
		_fail("Computer interaction Area3D was not registered in the runtime interaction group: " + str(computer_target.get_groups()))
		return
	var required_interaction_groups := {
		"DoorInteraction": "door_interaction",
		"ComputerInteraction": "computer_interaction",
		"WardrobeInteraction": "wardrobe_interaction",
		"MirrorInteraction": "mirror_interaction",
		"ClockInteraction": "clock_interaction",
		"BookshelfInteraction": "bookshelf_interaction",
		"WindowInteraction": "window_interaction",
		"NightstandInteraction": "nightstand_interaction",
		"DeskInteraction": "desk_interaction",
		"BedInteraction": "bed_interaction",
		"LampInteraction": "lamp_interaction"
	}
	for area_name in required_interaction_groups:
		var area := world.find_child(area_name, true, false) as Area3D
		if area == null or not area.is_in_group(required_interaction_groups[area_name]):
			_fail("Interaction Area3D %s is missing its runtime group" % area_name)
			return
	var resolved_target := world.get("cached_look_target") as Node3D
	if resolved_target != computer_target:
		_fail("Physics-synchronized center reticle could not resolve the computer interaction target from the chair approach lane")
		return
	await process_frame
	await process_frame
	var mobile_interaction_button := world.get_node_or_null("InteractionUI/InteractionButton") as Button
	if mobile_interaction_button == null or not mobile_interaction_button.visible or mobile_interaction_button.disabled:
		_fail("A valid computer target did not reveal the mobile interaction button")
		return
	mobile_interaction_button.pressed.emit()
	# Button input queues the selected target for the following physics tick.
	# Seating is a two-stage transition: first pull the rigid chair assembly out,
	# then animate the player/camera onto its seat anchor. Await the final state,
	# not the first chair-motion Tween stored in computer_transition_tween.
	await physics_frame
	await physics_frame
	var seating_watchdog := create_timer(3.0)
	while (
		not bool(world.get("player_is_seated_at_computer"))
		and seating_watchdog.time_left > 0.0
	):
		await process_frame
	if (
		not bool(world.get("player_is_seated_at_computer"))
		or bool(world.get("computer_transition_active"))
		or not bool(world.get("computer_chair_is_pulled"))
		or str(world.get("computer_seat_phase")) != "seated"
	):
		_fail("Mobile button did not finish the complete chair-pull + player-seating sequence: seated=%s active=%s chair_pulled=%s phase=%s" % [
			str(world.get("player_is_seated_at_computer")),
			str(world.get("computer_transition_active")),
			str(world.get("computer_chair_is_pulled")),
			str(world.get("computer_seat_phase"))
		])
		return
	var terminal := world.get_node_or_null("InteractionUI/ComputerTerminal") as PanelContainer
	if terminal == null or not terminal.visible:
		_fail("Computer terminal panel did not open")
		return
	if not is_zero_approx(terminal.anchor_left) or not is_zero_approx(terminal.anchor_top) or not is_equal_approx(terminal.anchor_right, 1.0) or not is_equal_approx(terminal.anchor_bottom, 1.0):
		_fail("Computer desktop panel did not occupy the full screen")
		return

	var desktop_pages := _find_named_node(terminal, "ComputerDesktopTabs") as MarginContainer
	if desktop_pages == null:
		_fail("Computer desktop did not create its page host")
		return
	var home_page := _find_named_node(desktop_pages, "HomeTab") as Control
	var library_page := _find_named_node(desktop_pages, "LibraryTab") as Control
	var settings_page := _find_named_node(desktop_pages, "SettingsTab") as Control
	var power_page := _find_named_node(desktop_pages, "PowerTab") as Control
	if home_page == null or library_page == null or settings_page == null or power_page == null:
		_fail("Computer desktop is missing one or more application pages")
		return
	if not home_page.visible:
		_fail("Computer desktop did not open on its home page")
		return

	var library_nav_button := _find_named_node(terminal, "NavLibraryButton") as Button
	var settings_nav_button := _find_named_node(terminal, "NavSettingsButton") as Button
	var power_dock_button := _find_named_node(terminal, "ShutdownDockButton") as Button
	if library_nav_button == null or settings_nav_button == null or power_dock_button == null:
		_fail("Computer desktop is missing one or more taskbar navigation buttons")
		return
	# Windows 95/98 shell: teal desktop, taskbar, Start button and hidden Start menu.
	var desktop_area := _find_named_node(terminal, "ComputerDesktopArea") as PanelContainer
	var desktop_style := desktop_area.get_theme_stylebox("panel") as StyleBoxFlat if desktop_area != null else null
	if desktop_style == null or not desktop_style.bg_color.is_equal_approx(Color(0.0, 0.502, 0.502, 1.0)):
		_fail("Computer desktop is not using the Windows 95/98 teal background")
		return
	if _find_named_node(terminal, "ComputerTaskbar") == null:
		_fail("Computer desktop is missing its Windows-style taskbar")
		return
	var start_button := _find_named_node(terminal, "StartButton") as Button
	var start_menu := _find_named_node(terminal, "StartMenu") as Control
	if start_button == null or start_menu == null:
		_fail("Computer desktop is missing its Start button or Start menu")
		return
	if start_menu.visible:
		_fail("Start menu must be closed when the desktop opens")
		return
	start_button.button_pressed = true
	if not start_menu.visible:
		_fail("Start button did not open the Start menu")
		return
	start_button.button_pressed = false
	if start_menu.visible:
		_fail("Start button did not close the Start menu")
		return
	start_button.button_pressed = true
	library_nav_button.pressed.emit()
	if start_menu.visible or str(world.get("computer_page_name")) != "library":
		_fail("Switching pages did not dismiss the Start menu")
		return
	var library_close_button := _find_named_node(library_page, "CloseWindowButton") as Button
	if library_close_button == null:
		_fail("Library window is missing its title-bar close button")
		return
	library_close_button.pressed.emit()
	if str(world.get("computer_page_name")) != "home" or not home_page.visible:
		_fail("Library close button did not return to the desktop")
		return

	var open_library_button := _find_named_node(home_page, "OpenLibraryButton") as Button
	if open_library_button == null:
		_fail("Computer desktop is missing its Open Library button")
		return
	open_library_button.pressed.emit()
	if str(world.get("computer_page_name")) != "library" or not library_page.visible:
		_fail("Open Library button did not switch to the game library page")
		return

	var launch_button := _find_named_node(library_page, "LaunchDarkRuinsButton") as Button
	if launch_button == null:
		_fail("Computer game library is missing its launch button")
		return
	if not OS.has_feature("web") and not launch_button.disabled:
		_fail("DARK RUINS launch must remain disabled outside the connected Web host")
		return
	settings_nav_button.pressed.emit()
	if str(world.get("computer_page_name")) != "settings" or not settings_page.visible:
		_fail("Settings navigation button did not open the settings page")
		return
	var move_mode_button := _find_named_node(settings_page, "MoveModeButton") as Button
	if move_mode_button == null:
		_fail("Computer settings page is missing its movement-mode control")
		return
	var original_move_mode := str(world.call("_get_game_move_mode"))
	move_mode_button.pressed.emit()
	var toggled_move_mode := str(world.call("_get_game_move_mode"))
	if toggled_move_mode == original_move_mode:
		_fail("Computer settings button did not change the saved game movement mode")
		return
	move_mode_button.pressed.emit()
	if str(world.call("_get_game_move_mode")) != original_move_mode:
		_fail("Computer settings button did not restore the original game movement mode")
		return
	power_dock_button.pressed.emit()
	if str(world.get("computer_page_name")) != "power" or not power_page.visible:
		_fail("Power navigation button did not open the shutdown page")
		return
	var shutdown_button := _find_named_node(power_page, "ShutdownComputerButton") as Button
	if shutdown_button == null:
		_fail("Computer desktop is missing its shutdown-and-stand control")
		return

	shutdown_button.pressed.emit()
	await process_frame
	if terminal.visible or bool(world.get("computer_screen_is_on")):
		_fail("Shutdown button did not close the desktop and switch off the CRT state")
		return
	if not bool(world.get("player_is_seated_at_computer")) or not bool(world.get("computer_transition_active")):
		_fail("Shutdown button did not begin the seated-to-standing transition")
		return
	var stand_tween := world.get("computer_transition_tween") as Tween
	if stand_tween == null:
		_fail("Standing transition tween was not created")
		return
	# Standing is also two-stage: first move the player off the seat, then
	# slide the chair assembly back under the desk. Wait for the final idle pose.
	var standing_watchdog := create_timer(3.0)
	while (
		bool(world.get("player_is_seated_at_computer"))
		or bool(world.get("computer_transition_active"))
		or bool(world.get("computer_chair_is_pulled"))
		or bool(world.get("computer_chair_motion_active"))
	) and standing_watchdog.time_left > 0.0:
		await process_frame
	if (
		bool(world.get("player_is_seated_at_computer"))
		or bool(world.get("computer_transition_active"))
		or bool(world.get("computer_chair_is_pulled"))
		or bool(world.get("computer_chair_motion_active"))
		or str(world.get("computer_seat_phase")) != "idle"
	):
		_fail("Shutdown did not finish stand-up + chair return: seated=%s active=%s chair_pulled=%s chair_motion=%s phase=%s" % [
			str(world.get("player_is_seated_at_computer")),
			str(world.get("computer_transition_active")),
			str(world.get("computer_chair_is_pulled")),
			str(world.get("computer_chair_motion_active")),
			str(world.get("computer_seat_phase"))
		])
		return

	print("Computer desktop smoke test passed: Win95/98 shell, Start menu, page navigation, library, settings toggle, guarded launch and stand-up.")

	print("CRT + computer UI smoke test passed: imported screen geometry, UVs/normals, power lifecycle and desktop interaction verified.")
	quit(0)


func _find_named_node(parent: Node, target_name: String) -> Node:
	if parent.name == target_name:
		return parent
	for child in parent.get_children():
		var result := _find_named_node(child, target_name)
		if result != null:
			return result
	return null


func _fail(message: String) -> void:
	push_error(message)
	quit(1)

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
	# Exercise the exact mobile/Web CRT path in headless CI instead of only
	# validating the desktop triangle-extraction fallback.
	world.set("force_mobile_asset_budget_for_tests", true)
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
	var head_for_touch_test := world.get_node("Player/Head") as Node3D
	var camera_for_touch_test := world.get_node("Player/Head/Camera3D") as Camera3D
	if chair == null or computer_target == null or player_after_joystick == null or head_for_touch_test == null or camera_for_touch_test == null:
		_fail("Desk chair, player, camera or computer interaction Area3D is missing")
		return
	player_after_joystick.global_position = Vector3(chair.global_position.x, 1.0, chair.global_position.z + 1.35)
	player_after_joystick.velocity = Vector3.ZERO

	camera_for_touch_test.look_at(computer_target.global_position, Vector3.UP)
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
		"CurtainInteraction": "curtain_interaction",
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
		_fail("Center reticle could not resolve the computer interaction target from the chair approach lane")
		return
	await process_frame
	await process_frame
	var mobile_interaction_button := world.get_node_or_null("InteractionUI/InteractionButton") as Button
	if mobile_interaction_button == null or not mobile_interaction_button.visible or mobile_interaction_button.disabled:
		_fail("A valid computer target did not reveal the mobile interaction button")
		return
	mobile_interaction_button.pressed.emit()
	# The contextual button queues interaction for the next synchronized physics tick.
	await physics_frame
	await physics_frame
	var pull_tween := world.get("computer_transition_tween") as Tween
	if pull_tween == null:
		_fail("Chair pull-out transition tween was not created")
		return
	if str(world.get("computer_seat_phase")) != "pulling_chair":
		_fail("Interaction did not begin by pulling the chair out from under the desk")
		return
	await pull_tween.finished
	await process_frame
	if str(world.get("computer_seat_phase")) != "sitting":
		_fail("Player/camera transition did not wait until the chair finished pulling out")
		return
	var sit_tween := world.get("computer_transition_tween") as Tween
	if sit_tween == null:
		_fail("Seated player/camera transition tween was not created after chair pull-out")
		return
	await sit_tween.finished
	if not bool(world.get("player_is_seated_at_computer")) or str(world.get("computer_seat_phase")) != "seated":
		_fail("Tapping the contextual mobile button did not complete the second seated transition")
		return
	if world.get("computer_chair_motion_root").global_position.distance_to(world.get("computer_chair_pulled_position")) > 0.01:
		_fail("Chair was not fully pulled out before the player sat down")
		return
	var terminal := world.get_node_or_null("InteractionUI/ComputerTerminal") as PanelContainer
	if terminal == null or not terminal.visible:
		_fail("Computer terminal panel did not open")
		return
	if not is_zero_approx(terminal.anchor_left) or not is_zero_approx(terminal.anchor_top) or not is_equal_approx(terminal.anchor_right, 1.0) or not is_equal_approx(terminal.anchor_bottom, 1.0):
		_fail("Computer desktop panel did not occupy the full screen")
		return

	var tabs := _find_named_node(terminal, "ComputerDesktopTabs") as TabContainer
	if tabs == null or tabs.get_tab_count() == 0:
		_fail("Computer desktop did not create its interactive tabs")
		return
	var tab_titles: Array[String] = []
	for tab_index in range(tabs.get_tab_count()):
		tab_titles.append(tabs.get_tab_title(tab_index))
	for required_title in ["桌面", "游戏库", "设置"]:
		if not tab_titles.has(required_title):
			_fail("Computer desktop is missing the required tab: " + required_title)
			return

	var open_library_button := _find_named_node(tabs, "OpenLibraryButton") as Button
	if open_library_button == null:
		_fail("Computer desktop is missing its Open Library button")
		return
	open_library_button.pressed.emit()
	if tabs.get_tab_title(tabs.current_tab) != "游戏库":
		_fail("Open Library button did not switch to the game library tab")
		return

	var launch_button := _find_named_node(tabs, "LaunchDarkRuinsButton") as Button
	if launch_button == null:
		_fail("Computer game library is missing its launch button")
		return
	if not OS.has_feature("web") and not launch_button.disabled:
		_fail("DARK RUINS launch must remain disabled outside the connected Web host")
		return
	var move_mode_button := _find_named_node(tabs, "MoveModeButton") as Button
	if move_mode_button == null:
		_fail("Computer settings tab is missing its movement-mode control")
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
	var shutdown_button := _find_named_node(terminal, "ShutdownComputerButton") as Button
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
	await stand_tween.finished
	await process_frame
	if bool(world.get("player_is_seated_at_computer")) or str(world.get("computer_seat_phase")) != "stowing_chair":
		_fail("Shutdown did not finish standing before beginning to stow the chair")
		return
	var chair_return_tween := world.get("computer_transition_tween") as Tween
	if chair_return_tween == null:
		_fail("Chair return-under-desk animation tween was not created after standing")
		return
	await chair_return_tween.finished
	await process_frame
	if bool(world.get("computer_transition_active")) or str(world.get("computer_seat_phase")) != "idle":
		_fail("Shutdown did not finish returning the chair under the desk")
		return
	if not bool(world.call("_computer_chair_is_stowed")):
		_fail("Chair did not finish in its default tucked-under-desk position")

	print("Computer desktop smoke test passed: seat transition, 3 tabs, library navigation, settings toggle, guarded launch and stand-up.")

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

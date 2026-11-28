extends SceneTree

const EXPECTED_SCREEN_TRIANGLES := 4583
const EXPECTED_SCREEN_VERTICES := EXPECTED_SCREEN_TRIANGLES * 3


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
		_fail("CRT glass overlay was not generated from computer_set.glb")
		return

	var mesh := overlay.mesh as ArrayMesh
	if mesh.get_surface_count() != 1:
		_fail("CRT overlay should contain exactly one mesh surface")
		return
	var arrays: Array = mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	if vertices.size() != EXPECTED_SCREEN_VERTICES:
		_fail("CRT overlay vertex count mismatch: %d (expected %d)" % [vertices.size(), EXPECTED_SCREEN_VERTICES])
		return
	if normals.size() != vertices.size() or uvs.size() != vertices.size():
		_fail("CRT overlay must preserve a normal and UV for every vertex")
		return

	var screen_material := overlay.material_override as ShaderMaterial
	if screen_material == null:
		_fail("CRT overlay ShaderMaterial is missing")
		return
	var screen_light := world.get_node_or_null("BedroomFurniture/Desk/ComputerScreenLight") as OmniLight3D
	if screen_light == null:
		_fail("Computer screen light node is missing")
		return
	var initial_power := float(screen_material.get_shader_parameter("crt_power"))
	if not is_equal_approx(initial_power, 0.0) or not is_equal_approx(screen_light.light_energy, 0.0):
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
	await create_timer(0.60).timeout
	var animated_on_value := float(screen_material.get_shader_parameter("crt_power"))
	if not is_equal_approx(animated_on_value, 1.0) or not is_equal_approx(screen_light.light_energy, 0.16):
		_fail("CRT boot animation did not reach the powered-on state")
		return

	world.call("_set_computer_screen_power", false, true)
	await create_timer(0.30).timeout
	var animated_off_value := float(screen_material.get_shader_parameter("crt_power"))
	if not is_equal_approx(animated_off_value, 0.0) or not is_equal_approx(screen_light.light_energy, 0.0):
		_fail("CRT shutdown animation did not reach the powered-off state")
		return

	# Interrupt a second boot halfway through. Shutdown must continue from the current value,
	# rather than resetting the shader to full brightness for one frame.
	world.call("_set_computer_screen_power", true, true)
	await create_timer(0.04).timeout
	var before_interrupted_shutdown := float(screen_material.get_shader_parameter("crt_power"))
	world.call("_set_computer_screen_power", false, true)
	await process_frame
	var after_interrupted_shutdown := float(screen_material.get_shader_parameter("crt_power"))
	if after_interrupted_shutdown > before_interrupted_shutdown + 0.03:
		_fail("Interrupting CRT boot caused a brightness jump during shutdown")
		return
	await create_timer(0.30).timeout
	if not is_equal_approx(float(screen_material.get_shader_parameter("crt_power")), 0.0) or not is_equal_approx(screen_light.light_energy, 0.0):
		_fail("Interrupted CRT boot did not shut down cleanly")
		return

	# Interrupt shutdown with another power-on. The screen must resume without flashing black.
	world.call("_set_computer_screen_power", true, false)
	world.call("_set_computer_screen_power", false, true)
	await create_timer(0.08).timeout
	var before_interrupted_boot := float(screen_material.get_shader_parameter("crt_power"))
	world.call("_set_computer_screen_power", true, true)
	await process_frame
	var after_interrupted_boot := float(screen_material.get_shader_parameter("crt_power"))
	if after_interrupted_boot + 0.03 < before_interrupted_boot:
		_fail("Interrupting CRT shutdown caused a brightness drop during power-on")
		return
	await create_timer(0.50).timeout
	if not is_equal_approx(float(screen_material.get_shader_parameter("crt_power")), 1.0) or not is_equal_approx(screen_light.light_energy, 0.16):
		_fail("Interrupted CRT shutdown did not resume to the powered-on state")
		return

	# Also verify that non-animated synchronization is immediate in both directions.
	world.call("_set_computer_screen_power", true, false)
	var powered_value := float(screen_material.get_shader_parameter("crt_power"))
	if not is_equal_approx(powered_value, 1.0) or not is_equal_approx(screen_light.light_energy, 0.16) or not bool(world.get("computer_screen_is_on")):
		_fail("Immediate CRT power-on did not enable both the shader and screen light")
		return

	world.call("_set_computer_screen_power", false, false)
	var unpowered_value := float(screen_material.get_shader_parameter("crt_power"))
	if not is_equal_approx(unpowered_value, 0.0) or not is_equal_approx(screen_light.light_energy, 0.0) or bool(world.get("computer_screen_is_on")):
		_fail("Immediate CRT power-off did not disable both the shader and screen light")
		return

	# Exercise the real chair interaction. The desktop should open only after the
	# seated transition completes, just as it does during normal gameplay.
	world.call("_sit_at_computer_chair")
	await create_timer(0.85).timeout
	if not bool(world.get("player_is_seated_at_computer")):
		_fail("Computer interaction did not complete the seated transition")
		return
	var terminal := world.get_node_or_null("InteractionUI/ComputerTerminal") as PanelContainer
	if terminal == null or not terminal.visible:
		_fail("Computer terminal panel did not open")
		return

	var tabs := _find_named_node(terminal, "ComputerDesktopTabs") as TabContainer
	if tabs == null or tabs.get_tab_count() != 3:
		_fail("Computer desktop should create exactly three interactive tabs")
		return
	if tabs.get_tab_title(0) != "桌面" or tabs.get_tab_title(1) != "游戏库" or tabs.get_tab_title(2) != "设置":
		_fail("Computer desktop tab titles are incorrect")
		return

	var open_library_button := _find_named_node(tabs, "OpenLibraryButton") as Button
	if open_library_button == null:
		_fail("Computer desktop is missing its Open Library button")
		return
	open_library_button.pressed.emit()
	if tabs.current_tab != 1:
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
	await create_timer(0.85).timeout
	if bool(world.get("player_is_seated_at_computer")) or bool(world.get("computer_transition_active")):
		_fail("Shutdown button did not complete the standing transition")
		return

	print("Computer desktop smoke test passed: seat transition, 3 tabs, library navigation, settings toggle, guarded launch and stand-up.")

	print("CRT + computer UI smoke test passed: %d triangles, %d vertices, UVs/normals present, power on/off verified." % [EXPECTED_SCREEN_TRIANGLES, vertices.size()])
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

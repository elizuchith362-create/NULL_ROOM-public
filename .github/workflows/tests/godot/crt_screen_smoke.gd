extends SceneTree

func _initialize() -> void:
	call_deferred("_run_crt_screen_smoke_test")


func _world_mesh_bounds(mesh_instance: MeshInstance3D) -> AABB:
	if mesh_instance == null or mesh_instance.mesh == null:
		return AABB()
	var local_bounds := mesh_instance.get_aabb()
	var first_point := mesh_instance.global_transform * local_bounds.get_endpoint(0)
	var minimum := first_point
	var maximum := first_point
	for corner_index in range(1, 8):
		var point := mesh_instance.global_transform * local_bounds.get_endpoint(corner_index)
		minimum = Vector3(
			minf(minimum.x, point.x),
			minf(minimum.y, point.y),
			minf(minimum.z, point.z)
		)
		maximum = Vector3(
			maxf(maximum.x, point.x),
			maxf(maximum.y, point.y),
			maxf(maximum.z, point.z)
		)
	return AABB(minimum, maximum - minimum)


func _subtree_mesh_world_bounds(root: Node) -> AABB:
	if root == null:
		return AABB()
	var mesh_nodes: Array[Node] = []
	if root is MeshInstance3D:
		mesh_nodes.append(root)
	mesh_nodes.append_array(root.find_children("*", "MeshInstance3D", true, false))
	var has_bounds := false
	var combined_bounds := AABB()
	for candidate in mesh_nodes:
		var mesh_instance := candidate as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		var local_bounds := mesh_instance.get_aabb()
		for corner_index in range(8):
			var point := mesh_instance.global_transform * local_bounds.get_endpoint(corner_index)
			if not has_bounds:
				combined_bounds = AABB(point, Vector3.ZERO)
				has_bounds = true
			else:
				combined_bounds = combined_bounds.expand(point)
	return combined_bounds if has_bounds else AABB()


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

	var screen_material := overlay.material_override as ShaderMaterial
	if screen_material == null:
		_fail("CRT overlay ShaderMaterial is missing")
		return
	var screen_light := world.get_node_or_null("BedroomFurniture/Desk/ComputerScreenLight") as OmniLight3D
	if screen_light == null:
		_fail("Computer screen light node is missing")
		return

	# The complete imported computer assembly must sit on the real tabletop.
	# Measure every child mesh after all parent scales and transforms are applied.
	var imported_computer := world.get_node_or_null("BedroomFurniture/Desk/ImportedVintageComputerSet") as Node3D
	var tabletop := world.get_node_or_null("BedroomFurniture/Desk/Top") as MeshInstance3D
	if imported_computer == null or tabletop == null:
		_fail("Imported computer assembly or desk tabletop mesh is missing")
		return
	var computer_bounds := _subtree_mesh_world_bounds(imported_computer)
	var tabletop_bounds := _world_mesh_bounds(tabletop)
	if computer_bounds.size.is_zero_approx() or tabletop_bounds.size.is_zero_approx():
		_fail("Could not measure imported computer or tabletop world-space bounds")
		return
	var overhang_x := maxf(
		0.0,
		maxf(
			tabletop_bounds.position.x - computer_bounds.position.x,
			computer_bounds.position.x + computer_bounds.size.x - (tabletop_bounds.position.x + tabletop_bounds.size.x)
		)
	)
	var overhang_z := maxf(
		0.0,
		maxf(
			tabletop_bounds.position.z - computer_bounds.position.z,
			computer_bounds.position.z + computer_bounds.size.z - (tabletop_bounds.position.z + tabletop_bounds.size.z)
		)
	)
	var computer_center := computer_bounds.position + computer_bounds.size * 0.5
	var tabletop_center := tabletop_bounds.position + tabletop_bounds.size * 0.5
	var center_error := Vector2(
		absf(computer_center.x - tabletop_center.x),
		absf(computer_center.z - tabletop_center.z)
	)
	var base_gap := absf(computer_bounds.position.y - (tabletop_bounds.position.y + tabletop_bounds.size.y))
	# Allow small imported-mesh bounds noise; only meaningful overhang is a layout failure.
	if overhang_x > 0.015 or overhang_z > 0.015:
		_fail("Imported computer meaningfully overhangs the tabletop: x=%.3f m, z=%.3f m" % [overhang_x, overhang_z])
		return
	# A 2 cm placement tolerance avoids failing on harmless GLB origin/bounds offsets.
	if center_error.x > 0.02 or center_error.y > 0.02:
		_fail("Imported computer is visibly off-centre on the tabletop: x=%.3f m, z=%.3f m" % [center_error.x, center_error.y])
		return
	if base_gap > 0.015:
		_fail("Imported computer does not sit on the tabletop: vertical gap=%.3f m" % base_gap)
		return
	print("Computer/tabletop fit: overhang-x=%.3f m, overhang-z=%.3f m, centre-offset=(%.3f, %.3f) m, base-gap=%.3f m" % [
		overhang_x,
		overhang_z,
		center_error.x,
		center_error.y,
		base_gap
	])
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

	# Simulate a mobile browser where touch input can also produce emulated mouse events.
	# A joystick finger must move the player without changing the camera; a separate
	# right-side finger is the only gesture allowed to rotate the view.
	world.set("mobile_controls_active", true)
	world.call("_build_mobile_controls")
	await process_frame
	var joystick_base := world.get_node_or_null("InteractionUI/VirtualJoystickBase") as Control
	if joystick_base == null:
		_fail("Mobile virtual joystick was not created")
		return
	var viewport_size := get_root().get_viewport().get_visible_rect().size
	var joystick_center := joystick_base.global_position + joystick_base.size * 0.5
	var player_for_touch_test := world.get_node("Player") as CharacterBody3D
	var camera_for_touch_test := world.get_node("Player/Head/Camera3D") as Camera3D
	var start_rotation: Vector3 = player_for_touch_test.global_rotation
	var start_pitch := float(world.get("pitch"))
	var joystick_down := InputEventScreenTouch.new()
	joystick_down.index = 4
	joystick_down.pressed = true
	joystick_down.position = joystick_center
	world.call("_unhandled_input", joystick_down)
	var joystick_drag := InputEventScreenDrag.new()
	joystick_drag.index = 4
	joystick_drag.position = joystick_center + Vector2(45.0, -20.0)
	joystick_drag.relative = Vector2(45.0, -20.0)
	world.call("_unhandled_input", joystick_drag)
	var joystick_move: Vector2 = world.get("touch_move")
	if joystick_move.is_zero_approx():
		_fail("Dragging the virtual joystick did not produce movement input")
		return
	var emulated_mouse_drag := InputEventMouseMotion.new()
	emulated_mouse_drag.relative = Vector2(80.0, -30.0)
	world.call("_unhandled_input", emulated_mouse_drag)
	var player_after_joystick := player_for_touch_test
	if not player_after_joystick.global_rotation.is_equal_approx(start_rotation) or not is_equal_approx(float(world.get("pitch")), start_pitch):
		_fail("Joystick drag or its emulated mouse event rotated the camera")
		return
	var joystick_up := InputEventScreenTouch.new()
	joystick_up.index = 4
	joystick_up.pressed = false
	joystick_up.position = joystick_drag.position
	world.call("_unhandled_input", joystick_up)
	if not Vector2(world.get("touch_move")).is_zero_approx():
		_fail("Releasing the joystick touch did not clear movement input")
		return

	# Regression: keep the joystick and look finger active at the same time.
	# Deliberately give joystick drag events exaggerated relative deltas; camera
	# rotation must be calculated only from the absolute positions of look index 9.
	var concurrent_joystick_down := InputEventScreenTouch.new()
	concurrent_joystick_down.index = 14
	concurrent_joystick_down.pressed = true
	concurrent_joystick_down.position = joystick_center
	world.call("_unhandled_input", concurrent_joystick_down)
	var concurrent_look_down := InputEventScreenTouch.new()
	concurrent_look_down.index = 19
	concurrent_look_down.pressed = true
	concurrent_look_down.position = Vector2(viewport_size.x * 0.82, viewport_size.y * 0.52)
	world.call("_unhandled_input", concurrent_look_down)
	var concurrent_joystick_drag := InputEventScreenDrag.new()
	concurrent_joystick_drag.index = 14
	concurrent_joystick_drag.position = joystick_center + Vector2(24.0, 8.0)
	concurrent_joystick_drag.relative = Vector2(720.0, -480.0)
	world.call("_unhandled_input", concurrent_joystick_drag)
	var concurrent_look_drag := InputEventScreenDrag.new()
	concurrent_look_drag.index = 19
	concurrent_look_drag.position = concurrent_look_down.position + Vector2(24.0, -12.0)
	concurrent_look_drag.relative = Vector2(-900.0, 600.0)
	world.call("_unhandled_input", concurrent_look_drag)
	var expected_concurrent_yaw := start_rotation.y - 24.0 * float(world.get("touch_sensitivity"))
	var expected_concurrent_pitch: float = clampf(start_pitch - (-12.0) * float(world.get("touch_sensitivity")), deg_to_rad(-80.0), deg_to_rad(80.0))
	if not is_equal_approx(player_for_touch_test.global_rotation.y, expected_concurrent_yaw):
		_fail("Concurrent joystick drag contaminated yaw; expected %.4f, got %.4f" % [expected_concurrent_yaw, player_for_touch_test.global_rotation.y])
		return
	if not is_equal_approx(float(world.get("pitch")), expected_concurrent_pitch):
		_fail("Concurrent joystick drag contaminated pitch; expected %.4f, got %.4f" % [expected_concurrent_pitch, float(world.get("pitch"))])
		return
	if Vector2(world.get("touch_move")).is_zero_approx():
		_fail("Concurrent touch input lost joystick movement")
		return
	var concurrent_joystick_up := InputEventScreenTouch.new()
	concurrent_joystick_up.index = 14
	concurrent_joystick_up.pressed = false
	concurrent_joystick_up.position = concurrent_joystick_drag.position
	world.call("_unhandled_input", concurrent_joystick_up)
	if not Vector2(world.get("touch_move")).is_zero_approx() or int(world.get("look_touch_index")) != concurrent_look_down.index:
		_fail("Releasing joystick cancelled the independent look finger or left movement stuck")
		return
	var look_after_joystick_release := InputEventScreenDrag.new()
	look_after_joystick_release.index = 19
	look_after_joystick_release.position = concurrent_look_drag.position + Vector2(10.0, 5.0)
	look_after_joystick_release.relative = Vector2(800.0, 800.0)
	world.call("_unhandled_input", look_after_joystick_release)
	expected_concurrent_yaw -= 10.0 * float(world.get("touch_sensitivity"))
	expected_concurrent_pitch = clampf(expected_concurrent_pitch - 5.0 * float(world.get("touch_sensitivity")), deg_to_rad(-80.0), deg_to_rad(80.0))
	if not is_equal_approx(player_for_touch_test.global_rotation.y, expected_concurrent_yaw) or not is_equal_approx(float(world.get("pitch")), expected_concurrent_pitch):
		_fail("Look tracking jumped after the joystick finger was released")
		return
	var concurrent_look_up := InputEventScreenTouch.new()
	concurrent_look_up.index = 19
	concurrent_look_up.pressed = false
	concurrent_look_up.position = look_after_joystick_release.position
	world.call("_unhandled_input", concurrent_look_up)

	# Restore the initial pose before the independent single-finger checks below.
	# The concurrent regression above intentionally rotates the view, so carrying
	# that pose forward would make the later no-rotation assertions fail falsely.
	player_for_touch_test.global_rotation = start_rotation
	world.set("pitch", start_pitch)
	var head_for_touch_test := world.get_node("Player/Head") as Node3D
	head_for_touch_test.rotation.x = start_pitch
	await process_frame

	# A 390 px portrait viewport used to place the look-zone boundary at 42%,
	# directly over the right side of the 190 px joystick. Reserve the joystick
	# bounds plus a gutter, and prove a nearby left-side drag cannot rotate view.
	var joystick_rect: Rect2 = joystick_base.get_global_rect()
	var portrait_look_start := float(world.call("_get_mobile_look_zone_start_x", 390.0))
	if portrait_look_start < joystick_rect.end.x + 13.9:
		_fail("Portrait look zone overlaps the virtual joystick")
		return
	var left_deadzone_down := InputEventScreenTouch.new()
	left_deadzone_down.index = 5
	left_deadzone_down.pressed = true
	left_deadzone_down.position = Vector2(joystick_rect.end.x + 5.0, joystick_center.y)
	world.call("_unhandled_input", left_deadzone_down)
	if int(world.get("look_touch_index")) != -1:
		_fail("A touch beside the joystick was incorrectly registered as camera look")
		return
	var left_deadzone_drag := InputEventScreenDrag.new()
	left_deadzone_drag.index = 5
	left_deadzone_drag.position = left_deadzone_down.position + Vector2(36.0, 0.0)
	left_deadzone_drag.relative = Vector2(36.0, 0.0)
	world.call("_unhandled_input", left_deadzone_drag)
	if not player_for_touch_test.global_rotation.is_equal_approx(start_rotation) or not is_equal_approx(float(world.get("pitch")), start_pitch):
		_fail("Dragging beside the portrait joystick rotated the camera")
		return
	var left_deadzone_up := InputEventScreenTouch.new()
	left_deadzone_up.index = 5
	left_deadzone_up.pressed = false
	left_deadzone_up.position = left_deadzone_drag.position
	world.call("_unhandled_input", left_deadzone_up)

	var look_down := InputEventScreenTouch.new()
	look_down.index = 9
	look_down.pressed = true
	look_down.position = Vector2(viewport_size.x * 0.82, viewport_size.y * 0.52)
	world.call("_unhandled_input", look_down)
	var look_drag := InputEventScreenDrag.new()
	look_drag.index = 9
	look_drag.position = look_down.position + Vector2(28.0, -14.0)
	look_drag.relative = Vector2(28.0, -14.0)
	world.call("_unhandled_input", look_drag)
	if player_after_joystick.global_rotation.is_equal_approx(start_rotation) or is_equal_approx(float(world.get("pitch")), start_pitch):
		_fail("Right-side look gesture did not rotate the camera")
		return
	var look_up := InputEventScreenTouch.new()
	look_up.index = 9
	look_up.pressed = false
	look_up.position = look_drag.position
	world.call("_unhandled_input", look_up)

	# Test the actual raycast/button path from in front of the desk chair.
	# The smoke test must not bypass _get_look_target() or call the seat function directly.
	var chair := world.get_node_or_null("BedroomFurniture/DeskChair") as Node3D
	var computer_target := world.get_node_or_null("BedroomFurniture/Desk/ComputerInteraction") as Area3D
	if chair == null or computer_target == null:
		_fail("Desk chair or computer interaction Area3D is missing")
		return
	player_after_joystick.global_position = Vector3(chair.global_position.x, 1.0, chair.global_position.z + 1.35)
	player_after_joystick.velocity = Vector3.ZERO

	# Touch users should get a contextual computer target when standing close
	# and facing the desk, without pixel-perfect alignment on the CRT surface.
	var approach_origin: Vector3 = camera_for_touch_test.global_position
	var approach_direction := (computer_target.global_position - approach_origin).normalized()
	var outside_assist_cone := approach_direction.rotated(Vector3.UP, deg_to_rad(52.0))
	camera_for_touch_test.look_at(approach_origin + outside_assist_cone * 3.0, Vector3.UP)
	await physics_frame
	var outside_computer := world.call("_get_mobile_computer_target", approach_origin, -camera_for_touch_test.global_transform.basis.z) as Node3D
	if outside_computer != null:
		_fail("Mobile computer aim assist activated outside its 45-degree facing cone")
		return

	var slightly_off_axis := approach_direction.rotated(Vector3.UP, deg_to_rad(36.0))
	camera_for_touch_test.look_at(approach_origin + slightly_off_axis * 3.0, Vector3.UP)
	await physics_frame
	var assisted_computer := world.call("_get_look_target") as Node3D
	if assisted_computer != computer_target:
		var debug_direction: Vector3 = -camera_for_touch_test.global_transform.basis.z
		var debug_offset: Vector3 = computer_target.global_position - camera_for_touch_test.global_position
		var debug_horizontal_forward := Vector3(debug_direction.x, 0.0, debug_direction.z)
		var debug_horizontal_target := Vector3(debug_offset.x, 0.0, debug_offset.z)
		var debug_alignment := -1.0
		if not debug_horizontal_forward.is_zero_approx() and not debug_horizontal_target.is_zero_approx():
			debug_alignment = debug_horizontal_forward.normalized().dot(debug_horizontal_target.normalized())
		var debug_line_clear := bool(world.call("_has_clear_interaction_line", camera_for_touch_test.global_position, computer_target.global_position, computer_target))
		print("MOBILE_COMPUTER_AIM_DEBUG mobile=", world.get("mobile_controls_active"), " seated=", world.get("player_is_seated_at_computer"), " modal=", world.call("_is_modal_open"), " monitoring=", computer_target.monitoring, " monitorable=", computer_target.monitorable, " distance=", debug_offset.length(), " alignment=", debug_alignment, " line_clear=", debug_line_clear, " origin=", camera_for_touch_test.global_position, " target=", computer_target.global_position, " direction=", debug_direction, " resolved=", assisted_computer.name if assisted_computer != null else "none")
		_fail("Mobile computer proximity aim did not resolve the monitor from a near approach angle")
		return

	camera_for_touch_test.look_at(computer_target.global_position, Vector3.UP)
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
	var resolved_target := world.call("_get_look_target") as Node3D
	if resolved_target != computer_target:
		var camera_origin: Vector3 = camera_for_touch_test.global_position
		var computer_position: Vector3 = computer_target.global_position
		var camera_forward: Vector3 = -camera_for_touch_test.global_transform.basis.z
		var target_direction := (computer_position - camera_origin).normalized()
		var target_collision := computer_target.get_node_or_null("CollisionShape3D") as CollisionShape3D
		var exact_query := PhysicsRayQueryParameters3D.create(camera_origin, computer_position + target_direction * 0.05)
		exact_query.collision_mask = 2
		exact_query.collide_with_areas = true
		exact_query.collide_with_bodies = false
		exact_query.exclude = [player_after_joystick.get_rid()]
		var exact_hit := world.get_world_3d().direct_space_state.intersect_ray(exact_query)
		var hit_name := "none"
		if not exact_hit.is_empty():
			var hit_collider = exact_hit.get("collider")
			hit_name = str(hit_collider.name) if hit_collider is Node else str(hit_collider)
		var clear_line := bool(world.call("_has_clear_interaction_line", camera_origin, computer_position, computer_target))
		print("COMPUTER_AIM_DEBUG origin=", camera_origin, " target=", computer_position, " forward=", camera_forward, " dot=", camera_forward.dot(target_direction), " distance=", camera_origin.distance_to(computer_position), " hit=", hit_name, " clear_line=", clear_line, " layer=", computer_target.collision_layer, " monitoring=", computer_target.monitoring, " monitorable=", computer_target.monitorable, " shape_disabled=", target_collision.disabled if target_collision != null else true, " resolved=", resolved_target.name if resolved_target != null else "none")
		_fail("Center reticle could not resolve the computer interaction target from the chair approach lane")
		return
	world.call("_process", 0.016)
	await process_frame
	var mobile_interaction_button := world.get_node_or_null("InteractionUI/InteractionButton") as Button
	if mobile_interaction_button == null or not mobile_interaction_button.visible or mobile_interaction_button.disabled:
		_fail("A valid computer target did not reveal the mobile interaction button")
		return
	mobile_interaction_button.pressed.emit()
	var seat_tween := world.get("computer_transition_tween") as Tween
	if seat_tween == null:
		_fail("Seating transition tween was not created")
		return
	await seat_tween.finished
	if not bool(world.get("player_is_seated_at_computer")):
		_fail("Tapping the contextual mobile button did not complete the seated transition")
		return
	var terminal := world.get_node_or_null("InteractionUI/ComputerTerminal") as PanelContainer
	if terminal == null or not terminal.visible:
		_fail("Computer terminal panel did not open")
		return
	if not is_zero_approx(terminal.anchor_left) or not is_zero_approx(terminal.anchor_top) or not is_equal_approx(terminal.anchor_right, 1.0) or not is_equal_approx(terminal.anchor_bottom, 1.0):
		_fail("Computer desktop panel did not occupy the full screen")
		return
	# The terminal intentionally keeps an 18 px inset so its border is not clipped.
	if not is_equal_approx(terminal.offset_left, 18.0) or not is_equal_approx(terminal.offset_top, 18.0) or not is_equal_approx(terminal.offset_right, -18.0) or not is_equal_approx(terminal.offset_bottom, -18.0):
		_fail("Computer desktop panel lost its intended full-screen inset")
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
	if bool(world.get("player_is_seated_at_computer")) or bool(world.get("computer_transition_active")):
		_fail("Shutdown button did not complete the standing transition")
		return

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

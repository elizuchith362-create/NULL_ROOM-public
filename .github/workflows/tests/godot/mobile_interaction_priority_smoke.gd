extends SceneTree


var _world: Node3D


func _initialize() -> void:
	call_deferred("_run_mobile_interaction_priority_smoke_test")


func _fail(message: String) -> void:
	push_error("Mobile interaction priority smoke test failed: " + message)
	if is_instance_valid(_world):
		_world.free()
		_world = null
	quit(1)


func _aim_camera_at(camera: Camera3D, origin: Vector3, target: Vector3) -> void:
	camera.global_position = origin
	camera.look_at(target, Vector3.UP)


func _run_mobile_interaction_priority_smoke_test() -> void:
	var packed_scene := load("res://main_world.tscn") as PackedScene
	if packed_scene == null:
		_fail("Unable to load res://main_world.tscn")
		return
	_world = packed_scene.instantiate() as Node3D
	if _world == null:
		_fail("Main world scene root is not a Node3D")
		return
	get_root().add_child(_world)
	await process_frame
	await physics_frame
	await physics_frame

	# Fallback selection must prefer the target nearer the reticle axis,
	# even when an off-centre interaction Area has a slightly nearer front face.
	if not bool(_world.call("_is_better_interaction_candidate", 0.04, 2.2, 0.12, 1.7)):
		_fail("Fallback target ranking still lets a nearer off-centre Area steal the reticle")
		return
	if not bool(_world.call("_is_better_interaction_candidate", 0.10, 1.8, 0.10, 2.1)):
		_fail("Fallback target ranking failed to prefer the nearer target when lateral error is tied")
		return

	_world.set("mobile_controls_active", true)
	# Headless Godot does not advertise a touchscreen, so explicitly create the
	# mobile HUD before asserting the contextual action button behavior.
	if _world.get_node_or_null("InteractionUI/InteractionButton") == null:
		_world.call("_build_mobile_controls")
		await process_frame
	var player := _world.get_node_or_null("Player") as CharacterBody3D
	var head := _world.get_node_or_null("Player/Head") as Node3D
	var camera := _world.get_node_or_null("Player/Head/Camera3D") as Camera3D
	var original_camera_local_position := camera.position if camera != null else Vector3(0.0, 0.5, 0.35)
	var desk := _world.get_node_or_null("BedroomFurniture/DeskInteraction") as Area3D
	var computer := _world.get_node_or_null("BedroomFurniture/Desk/ComputerInteraction") as Area3D
	if player == null or head == null or camera == null or desk == null or computer == null:
		_fail("Player, head, camera, desk target or computer target is missing")
		return

	var desk_collision := desk.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if desk_collision == null or not (desk_collision.shape is BoxShape3D):
		_fail("Desk target does not have its expected BoxShape3D")
		return
	var desk_shape := desk_collision.shape as BoxShape3D
	var nightstand := _world.get_node_or_null("BedroomFurniture/NightstandInteraction") as Area3D
	var lamp := _world.get_node_or_null("BedroomFurniture/LampInteraction") as Area3D
	if nightstand == null or lamp == null:
		_fail("Nightstand or lamp interaction Area3D is missing")
		return
	var nightstand_collision := nightstand.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var lamp_collision := lamp.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if nightstand_collision == null or lamp_collision == null or not (nightstand_collision.shape is BoxShape3D) or not (lamp_collision.shape is BoxShape3D):
		_fail("Nightstand/lamp interaction shapes are not valid boxes")
		return
	var nightstand_shape := nightstand_collision.shape as BoxShape3D
	var lamp_shape := lamp_collision.shape as BoxShape3D
	var nightstand_top := nightstand_collision.global_position.y + nightstand_shape.size.y * nightstand_collision.global_transform.basis.y.length() * 0.5
	var lamp_bottom := lamp_collision.global_position.y - lamp_shape.size.y * lamp_collision.global_transform.basis.y.length() * 0.5
	if lamp_bottom <= nightstand_top + 0.02:
		_fail("Lamp and nightstand interaction targets overlap vertically (lamp bottom %.3f, cabinet top %.3f)" % [lamp_bottom, nightstand_top])
		return
	var computer_collision := computer.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if computer_collision == null or not (computer_collision.shape is BoxShape3D):
		_fail("Computer target does not have its fitted CRT BoxShape3D")
		return
	var computer_shape := computer_collision.shape as BoxShape3D
	# Measure the actual tabletop mesh and extracted CRT glass, not the broad
	# DeskInteraction/ComputerInteraction boxes. Those padded ray-pick volumes
	# intentionally extend beyond the physical surfaces and are not geometry.
	var desk_body := _world.get_node_or_null("BedroomFurniture/Desk") as StaticBody3D
	var desk_top_mesh: MeshInstance3D = null
	if desk_body != null:
		desk_top_mesh = desk_body.get_node_or_null("Top") as MeshInstance3D
	var computer_set := _world.get_node_or_null("BedroomFurniture/Desk/ImportedVintageComputerSet") as Node3D
	var crt_overlay: MeshInstance3D = null
	if computer_set != null:
		crt_overlay = computer_set.find_child("ImportedCRTGlassOverlay", true, false) as MeshInstance3D
	if desk_top_mesh == null or desk_top_mesh.mesh == null or crt_overlay == null or crt_overlay.mesh == null:
		_fail("Physical desk top or extracted CRT glass surface is missing")
		return
	var desk_top_world_bounds: AABB = desk_top_mesh.global_transform * desk_top_mesh.get_aabb()
	var crt_glass_world_bounds: AABB = crt_overlay.global_transform * crt_overlay.get_aabb()
	var desk_top_y := desk_top_world_bounds.end.y
	var crt_bottom_y := crt_glass_world_bounds.position.y
	var clearance := crt_bottom_y - desk_top_y
	if clearance <= 0.05:
		_fail("CRT/tabletop clearance failure: actual_desk_top=%.4f actual_crt_glass_bottom=%.4f clearance=%.4f desk_top_bounds=%s crt_glass_bounds=%s" % [desk_top_y, crt_bottom_y, clearance, str(desk_top_world_bounds), str(crt_glass_world_bounds)])
		return

	# Aim at a clear tabletop point away from the monitor. From this approach
	# angle the legacy horizontal-only assist still considers the computer
	# eligible, but the actual centre ray must select the desk surface.
	var tabletop_point := desk.global_transform * Vector3(-desk_shape.size.x * 0.35, 0.0, 0.0)
	var desk_origin := tabletop_point + Vector3(0.0, 1.10, 2.40)
	_aim_camera_at(camera, desk_origin, tabletop_point)
	await physics_frame
	await physics_frame

	var direction := -camera.global_transform.basis.z
	var assisted_target := _world.call("_get_mobile_computer_target", camera.global_position, direction) as Node3D
	if assisted_target != computer:
		_fail("Regression setup did not reproduce the overlapping mobile computer-assist candidate")
		return

	# Looking above the monitor at the same horizontal heading must not
	# trigger the computer assist; the target must also be inside the 3D aim cone.
	var high_origin := computer.global_position + Vector3(0.0, 2.2, 2.0)
	_aim_camera_at(camera, high_origin, high_origin + Vector3(0.0, 0.0, -1.0))
	await physics_frame
	await physics_frame
	assisted_target = _world.call("_get_mobile_computer_target", camera.global_position, -camera.global_transform.basis.z) as Node3D
	if assisted_target != null:
		_fail("Computer assist accepted a target far below the camera reticle")
		return

	# Restore the tabletop aim before checking exact-ray priority.
	_aim_camera_at(camera, desk_origin, tabletop_point)
	await physics_frame
	await physics_frame

	var ray_query := PhysicsRayQueryParameters3D.create(
		camera.global_position,
		camera.global_position + direction * 4.1
	)
	ray_query.collision_mask = 2
	ray_query.collide_with_areas = true
	ray_query.collide_with_bodies = false
	ray_query.exclude = [player.get_rid()]
	var ray_hit := _world.get_world_3d().direct_space_state.intersect_ray(ray_query)
	if ray_hit.is_empty():
		_fail("Test camera did not hit the desk interaction Area3D")
		return
	var centre_ray_target := _world.call("_find_interaction_target", ray_hit.get("collider")) as Node3D
	if centre_ray_target != desk:
		_fail("Test camera centre ray did not resolve to the tabletop target")
		return

	var selected_target := _world.call("_get_look_target") as Node3D
	if selected_target != desk:
		_fail("Mobile computer assistance overrode an exact desk centre-ray hit")
		return

	# Aiming directly at the computer must still make the computer available.
	var computer_origin := computer.global_position + Vector3(0.0, 0.12, 2.40)
	_aim_camera_at(camera, computer_origin, computer.global_position)
	await physics_frame
	await physics_frame
	selected_target = _world.call("_get_look_target") as Node3D
	if selected_target != computer:
		_fail("A direct centre-ray aim at the computer did not select the computer")
		return

	# Earlier centre-ray priority checks repositioned the Camera3D directly in
	# world space. Restore its original local eye offset before the stationary
	# tests; otherwise the E2E aim helper inherits a detached camera and the
	# measured target range is no longer the player's real interaction distance.
	camera.position = original_camera_local_position
	camera.rotation = Vector3.ZERO
	head.rotation = Vector3.ZERO
	player.rotation = Vector3.ZERO
	player.velocity = Vector3.ZERO
	player.force_update_transform()
	head.force_update_transform()
	camera.force_update_transform()

	# A stationary player must be able to tap the lamp and curtain directly.
	# Place the player at a known reachable distance once, then issue normal
	# InputEventScreenTouch press/release pairs without any CharacterBody motion.
	_world.set("mobile_controls_active", true)
	var lamp_target := _world.get_node_or_null("BedroomFurniture/LampInteraction") as Area3D
	if lamp_target == null or not bool(_world.call("_e2e_aim_at_target", "BedroomFurniture/LampInteraction", Vector3.BACK)):
		_fail("Could not establish a stationary approach to the bedside lamp")
		return
	await physics_frame
	await physics_frame
	var stationary_position := player.global_position
	var lamp_screen_position := camera.unproject_position(lamp_target.global_position)
	var lamp_screen_target := _world.call("_get_screen_interaction_target", lamp_screen_position) as Node3D
	if lamp_screen_target != lamp_target:
		var projected_origin := camera.project_ray_origin(lamp_screen_position)
		var projected_direction := camera.project_ray_normal(lamp_screen_position).normalized()
		var debug_query := PhysicsRayQueryParameters3D.create(
			projected_origin,
			projected_origin + projected_direction * 4.1
		)
		debug_query.collision_mask = 2
		debug_query.collide_with_areas = true
		debug_query.collide_with_bodies = false
		debug_query.exclude = [player.get_rid()]
		var debug_hit := _world.get_world_3d().direct_space_state.intersect_ray(debug_query)
		var debug_collider := debug_hit.get("collider") as Node if not debug_hit.is_empty() else null
		var debug_ray_target := _world.call("_find_interaction_target", debug_collider) as Node3D if debug_collider != null else null
		var debug_corridor_target := _world.call(
			"_get_interaction_target_from_aim_corridor",
			camera.global_position,
			projected_direction,
			4.1
		) as Node3D
		var debug_look_target := _world.call("_get_look_target") as Node3D
		var debug_clear_line := bool(_world.call(
			"_has_clear_interaction_line",
			camera.global_position,
			lamp_target.global_position,
			lamp_target
		))
		_fail(
			"Stationary screen ray did not resolve bedside lamp: screen=%s camera=%s lamp=%s distance=%.3f range=%.2f raw_hit=%s ray_target=%s corridor=%s look=%s clear=%s"
			% [
				str(lamp_screen_position),
				str(camera.global_position),
				str(lamp_target.global_position),
				camera.global_position.distance_to(lamp_target.global_position),
				float(lamp_target.get_meta("max_interaction_distance", 0.0)),
				str(debug_collider.name) if debug_collider != null else "none",
				str(debug_ray_target.name) if debug_ray_target != null else "none",
				str(debug_corridor_target.name) if debug_corridor_target != null else "none",
				str(debug_look_target.name) if debug_look_target != null else "none",
				str(debug_clear_line)
			]
		)
		return
	var lamp_taps_before := int(_world.get("mobile_world_tap_count"))
	var lamp_attempts_before := int(_world.get("mobile_world_tap_attempt_count"))
	var lamp_interactions_before := int(_world.get("interaction_attempt_count"))
	var lamp_state_before := bool(_world.get("bedside_lamp_is_on"))
	var lamp_camera_position_before := camera.global_position
	var lamp_camera_rotation_before := camera.global_rotation
	var lamp_release_position := lamp_screen_position + Vector2(9.0, 6.0)
	var lamp_down := InputEventScreenTouch.new()
	lamp_down.index = 0
	lamp_down.position = lamp_screen_position
	lamp_down.pressed = true
	_world.call("_input", lamp_down)
	var lamp_role_after_press := str((_world.get("mobile_touch_roles") as Dictionary).get(0, ""))
	var lamp_drag := InputEventScreenDrag.new()
	lamp_drag.index = 0
	lamp_drag.position = lamp_release_position
	_world.call("_input", lamp_drag)
	var lamp_up := InputEventScreenTouch.new()
	lamp_up.index = 0
	lamp_up.position = lamp_release_position
	lamp_up.pressed = false
	_world.call("_input", lamp_up)
	# The tap queue flushes on process_frame after physics synchronization.
	await process_frame
	await process_frame
	var lamp_tap_delta := int(_world.get("mobile_world_tap_count")) - lamp_taps_before
	var lamp_attempt_delta := int(_world.get("mobile_world_tap_attempt_count")) - lamp_attempts_before
	var lamp_interaction_delta := int(_world.get("interaction_attempt_count")) - lamp_interactions_before
	var lamp_recorded_position: Vector2 = _world.get("mobile_world_tap_last_screen_position")
	if (
		player.global_position.distance_to(stationary_position) > 0.001
		or lamp_tap_delta != 1
		or bool(_world.get("bedside_lamp_is_on")) == lamp_state_before
		or str(_world.get("mobile_world_tap_last_target_name")) != "LampInteraction"
		or camera.global_position.distance_to(lamp_camera_position_before) > 0.0001
		or camera.global_rotation.distance_to(lamp_camera_rotation_before) > 0.0001
		or lamp_recorded_position.distance_to(lamp_release_position) > 0.1
	):
		_fail(
			"Bedside lamp stationary tap failed: role=%s attempt_delta=%d tap_delta=%d interaction_delta=%d last_target=%s button_taps=%d touch_roles=%s modal=%s player_delta=%.4f"
			% [
				lamp_role_after_press,
				lamp_attempt_delta,
				lamp_tap_delta,
				lamp_interaction_delta,
				str(_world.get("mobile_world_tap_last_target_name")),
				int(_world.get("interaction_button_touch_count")),
				str(_world.get("mobile_touch_roles")),
				str(bool(_world.call("_is_modal_open"))),
				player.global_position.distance_to(stationary_position)
			]
		)
		return

	# The on-screen action button must execute the target that generated its
	# visible prompt, not perform a second centre-ray query on touch release.
	# Rotate away in the same frame to reproduce the input/prompt race.
	var interaction_button := _world.get_node_or_null("InteractionUI/InteractionButton") as Button
	if interaction_button == null:
		_fail("Mobile interaction button is missing")
		return
	_world.set("cached_look_target", lamp_target)
	var yaw_before_button_tap := player.rotation.y
	player.rotation.y += PI * 0.5
	player.force_update_transform()
	camera.force_update_transform()
	var lamp_state_before_button := bool(_world.get("bedside_lamp_is_on"))
	interaction_button.emit_signal("pressed")
	player.rotation.y = yaw_before_button_tap
	player.force_update_transform()
	camera.force_update_transform()
	if bool(_world.get("bedside_lamp_is_on")) == lamp_state_before_button:
		_fail("Interaction button did not execute the target currently shown by its prompt")
		return

	var curtain_target_path := "BedroomFurniture/Curtains/NewRollerBlind/CurtainInteraction"
	var curtain_target := _world.get_node_or_null(curtain_target_path) as Area3D
	if curtain_target == null or not bool(_world.call("_e2e_aim_at_target", curtain_target_path, Vector3.RIGHT)):
		_fail("Could not establish a stationary approach to the curtain")
		return
	await physics_frame
	await physics_frame
	stationary_position = player.global_position
	var curtain_screen_position := camera.unproject_position(curtain_target.global_position)
	var curtain_screen_target := _world.call("_get_screen_interaction_target", curtain_screen_position) as Node3D
	if curtain_screen_target != curtain_target:
		_fail("Stationary screen ray did not resolve the curtain before any player movement")
		return
	var curtain_taps_before := int(_world.get("mobile_world_tap_count"))
	var curtain_toggles_before := int(_world.get("window_blind_toggle_count"))
	var curtain_camera_position_before := camera.global_position
	var curtain_camera_rotation_before := camera.global_rotation
	var curtain_release_position := curtain_screen_position + Vector2(-8.0, 5.0)
	var curtain_down := InputEventScreenTouch.new()
	curtain_down.index = 1
	curtain_down.position = curtain_screen_position
	curtain_down.pressed = true
	_world.call("_input", curtain_down)
	var curtain_drag := InputEventScreenDrag.new()
	curtain_drag.index = 1
	curtain_drag.position = curtain_release_position
	_world.call("_input", curtain_drag)
	var curtain_up := InputEventScreenTouch.new()
	curtain_up.index = 1
	curtain_up.position = curtain_release_position
	curtain_up.pressed = false
	_world.call("_input", curtain_up)
	await process_frame
	await process_frame
	if (
		player.global_position.distance_to(stationary_position) > 0.001
		or int(_world.get("mobile_world_tap_count")) != curtain_taps_before + 1
		or int(_world.get("window_blind_toggle_count")) != curtain_toggles_before + 1
		or not bool(_world.get("window_blind_is_raised"))
		or str(_world.get("mobile_world_tap_last_target_name")) != "CurtainInteraction"
		or camera.global_position.distance_to(curtain_camera_position_before) > 0.0001
		or camera.global_rotation.distance_to(curtain_camera_rotation_before) > 0.0001
		or Vector2(_world.get("mobile_world_tap_last_screen_position")).distance_to(curtain_release_position) > 0.1
	):
		_fail("Curtain did not respond to a stationary touchscreen tap")
		return

	print("Mobile interaction priority smoke test passed: centre-ray priority and stationary jitter-tolerant lamp/curtain taps.")
	_world.queue_free()
	await process_frame
	quit(0)

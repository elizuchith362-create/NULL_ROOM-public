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

	# Aim at the clear right-hand side of the tabletop, away from both the
	# monitor and the bedside lamp/nightstand assembly. This keeps the computer
	# inside the 3D assist cone and tests the desk-vs-computer priority without
	# relying on an intentionally occluded line from the bedside side.
	var tabletop_point := desk.global_transform * Vector3(desk_shape.size.x * 0.35, 0.0, 0.0)
	var desk_origin := tabletop_point + Vector3(0.0, 1.10, 2.40)
	_aim_camera_at(camera, desk_origin, tabletop_point)
	await physics_frame
	await physics_frame

	var direction := -camera.global_transform.basis.z
	var assisted_target := _world.call("_get_mobile_computer_target", camera.global_position, direction) as Node3D
	if assisted_target != computer:
		var computer_offset := computer.global_position - camera.global_position
		var computer_distance := computer_offset.length()
		var computer_aim_dot := direction.normalized().dot(computer_offset.normalized()) if computer_distance > 0.001 else -1.0
		var target_range := float(_world.call("_get_interaction_target_range", computer))
		var clear_line := bool(_world.call("_has_clear_interaction_line", camera.global_position, computer.global_position, computer))
		var blocker_name := "none"
		var blocker_position := Vector3.ZERO
		var exclusions: Array[RID] = [player.get_rid()]
		var desk_assembly := _world.get_node_or_null("BedroomFurniture/Desk")
		var chair_assembly := _world.get_node_or_null("BedroomFurniture/ComputerChairMotionRoot")
		if chair_assembly == null:
			chair_assembly = _world.get_node_or_null("BedroomFurniture/DeskChair")
		if desk_assembly != null:
			_world.call("_append_collision_rids_recursive", desk_assembly, exclusions)
		if chair_assembly != null:
			_world.call("_append_collision_rids_recursive", chair_assembly, exclusions)
		var blocker_query := PhysicsRayQueryParameters3D.create(camera.global_position, computer.global_position)
		blocker_query.collide_with_areas = false
		blocker_query.collide_with_bodies = true
		blocker_query.collision_mask = 1
		blocker_query.exclude = exclusions
		var blocker_hit := _world.get_world_3d().direct_space_state.intersect_ray(blocker_query)
		if not blocker_hit.is_empty():
			var blocker := blocker_hit.get("collider") as Node
			blocker_name = blocker.get_path() if blocker != null else str(blocker_hit.get("collider"))
			blocker_position = blocker_hit.get("position", Vector3.ZERO)
		_fail("Mobile computer assist setup failed: distance=%.3f max=%.3f dot=%.3f line_clear=%s monitoring=%s modal=%s seated=%s blocker=%s blocker_position=%s origin=%s target=%s tabletop=%s" % [
			computer_distance, minf(target_range, 3.6), computer_aim_dot, str(clear_line),
			str(computer.monitoring), str(_world.call("_is_modal_open")),
			str(_world.get("player_is_seated_at_computer")), blocker_name,
			str(blocker_position), str(camera.global_position), str(computer.global_position), str(tabletop_point)
		])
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

	# World-space screen taps are no longer interactions. The player must
	# aim with the reticle and use the contextual action button / interact key.
	_world.set("mobile_controls_active", true)
	var interaction_button := _world.get_node_or_null("InteractionUI/InteractionButton") as Button
	if interaction_button == null:
		_world.call("_build_mobile_controls")
		await process_frame
		interaction_button = _world.get_node_or_null("InteractionUI/InteractionButton") as Button
	if interaction_button == null:
		_fail("Mobile interaction button could not be created")
		return

	var lamp_target := _world.get_node_or_null("BedroomFurniture/LampInteraction") as Area3D
	if lamp_target == null or not bool(_world.call("_e2e_aim_at_target", "BedroomFurniture/LampInteraction", Vector3.BACK)):
		_fail("Could not establish a stationary approach and reticle aim at the bedside lamp")
		return
	await physics_frame
	await physics_frame
	await process_frame
	var stationary_position := player.global_position
	if _world.get("cached_look_target") != lamp_target:
		_fail("Physics-synchronized reticle did not select the bedside lamp while the player was stationary")
		return
	if not interaction_button.visible or interaction_button.disabled:
		_fail("Bedside lamp reticle selection did not enable the contextual interaction button")
		return

	# Tapping the world at the reticle position must not activate the lamp.
	var viewport_size := camera.get_viewport().get_visible_rect().size
	var reticle_screen_position := viewport_size * 0.5
	var lamp_state_before_screen_tap := bool(_world.get("bedside_lamp_is_on"))
	var interactions_before_screen_tap := int(_world.get("interaction_attempt_count"))
	var touch_down := InputEventScreenTouch.new()
	touch_down.index = 41
	touch_down.position = reticle_screen_position
	touch_down.pressed = true
	_world.call("_input", touch_down)
	var touch_up := InputEventScreenTouch.new()
	touch_up.index = 41
	touch_up.position = reticle_screen_position
	touch_up.pressed = false
	_world.call("_input", touch_up)
	await physics_frame
	if (
		bool(_world.get("bedside_lamp_is_on")) != lamp_state_before_screen_tap
		or int(_world.get("interaction_attempt_count")) != interactions_before_screen_tap
		or player.global_position.distance_to(stationary_position) > 0.001
	):
		_fail("A world-space screen tap still activated the bedside lamp")
		return

	# Deliberately poison the cache and keep its normal refresh timer alive.
	# Pressing the interaction button must re-raycast the current reticle target,
	# rather than executing a stale object or depending on player movement.
	var lamp_state_before_button := bool(_world.get("bedside_lamp_is_on"))
	_world.set("cached_look_target", nightstand)
	_world.set("look_target_refresh_timer", 10.0)
	interaction_button.emit_signal("pressed")
	# physics_frame is emitted before node _physics_process callbacks.
	# Await the following tick so the fresh target is queried and consumed.
	await physics_frame
	await physics_frame
	if (
		bool(_world.get("bedside_lamp_is_on")) == lamp_state_before_button
		or str(_world.get("interaction_last_target_name")) != "LampInteraction"
		or player.global_position.distance_to(stationary_position) > 0.001
	):
		_fail("Stationary reticle-selected bedside lamp did not respond to the contextual interaction button")
		return

	# Repeat through the ordinary interact action for the curtain. There is no
	# special finger-to-world shortcut; only the reticle-selected target fires.
	var curtain_target_path := "BedroomFurniture/Curtains/NewRollerBlind/CurtainInteraction"
	var curtain_target := _world.get_node_or_null(curtain_target_path) as Area3D
	if curtain_target == null or not bool(_world.call("_e2e_aim_at_target", curtain_target_path, Vector3.RIGHT)):
		_fail("Could not establish a stationary approach and reticle aim at the curtain")
		return
	await physics_frame
	await physics_frame
	await process_frame
	stationary_position = player.global_position
	if _world.get("cached_look_target") != curtain_target:
		_fail("Physics-synchronized reticle did not select the curtain while the player was stationary")
		return
	if not interaction_button.visible or interaction_button.disabled:
		_fail("Curtain reticle selection did not enable the contextual interaction button")
		return

	var curtain_state_before_screen_tap := bool(_world.get("window_blind_is_raised"))
	interactions_before_screen_tap = int(_world.get("interaction_attempt_count"))
	touch_down.index = 42
	touch_up.index = 42
	_world.call("_input", touch_down)
	_world.call("_input", touch_up)
	await physics_frame
	if (
		bool(_world.get("window_blind_is_raised")) != curtain_state_before_screen_tap
		or int(_world.get("interaction_attempt_count")) != interactions_before_screen_tap
	):
		_fail("A world-space screen tap still activated the curtain")
		return

	var curtain_toggles_before := int(_world.get("window_blind_toggle_count"))
	# Repeat with the lamp deliberately left in the cache to verify that the
	# keyboard/action path also refreshes the curtain target while stationary.
	_world.set("cached_look_target", lamp_target)
	_world.set("look_target_refresh_timer", 10.0)
	_world.call("_interact")
	await physics_frame
	await physics_frame
	if (
		int(_world.get("window_blind_toggle_count")) != curtain_toggles_before + 1
		or bool(_world.get("window_blind_is_raised")) == curtain_state_before_screen_tap
		or str(_world.get("interaction_last_target_name")) != "CurtainInteraction"
		or player.global_position.distance_to(stationary_position) > 0.001
	):
		_fail("Stationary reticle-selected curtain did not respond to the normal interact action")
		return

	print("Mobile interaction priority smoke test passed: world taps disabled; stationary reticle + interaction button/key operate lamp and curtain.")
	_world.queue_free()
	await process_frame
	quit(0)

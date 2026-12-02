extends SceneTree


var _world: Node3D


func _initialize() -> void:
	call_deferred("_run_furniture_interaction_bounds_smoke_test")


func _fail(message: String) -> void:
	push_error("Furniture interaction bounds smoke test failed: " + message)
	if is_instance_valid(_world):
		_world.free()
		_world = null
	quit(1)


func _run_furniture_interaction_bounds_smoke_test() -> void:
	var packed_scene := load("res://main_world.tscn") as PackedScene
	if packed_scene == null:
		_fail("Unable to load main_world.tscn")
		return
	_world = packed_scene.instantiate() as Node3D
	if _world == null:
		_fail("Main world root is not Node3D")
		return
	get_root().add_child(_world)
	await process_frame
	await process_frame

	var targets := [
		{"path": "BedroomFurniture/RearDoor/DoorInteraction", "range": 3.2},
		{"path": "BedroomFurniture/Desk/ComputerInteraction", "range": 3.4},
		{"path": "BedroomFurniture/WardrobeInteraction", "range": 3.0},
		{"path": "BedroomFurniture/MirrorInteraction", "range": 2.8},
		{"path": "BedroomFurniture/ClockInteraction", "range": 2.8},
		{"path": "BedroomFurniture/BookshelfInteraction", "range": 3.0},
		{"path": "BedroomFurniture/WindowInteraction", "range": 3.1},
		{"path": "BedroomFurniture/NightstandInteraction", "range": 2.45},
		{"path": "BedroomFurniture/DeskInteraction", "range": 2.8},
		{"path": "BedroomFurniture/BedInteraction", "range": 2.8},
		{"path": "BedroomFurniture/LampInteraction", "range": 2.35}
	]
	for item in targets:
		var path := str(item["path"])
		var area := _world.get_node_or_null(path) as Area3D
		if area == null:
			_fail("Missing interaction area: " + path)
			return
		var collision := area.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if collision == null or not (collision.shape is BoxShape3D):
			_fail("Interaction area is not a BoxShape3D: " + path)
			return
		if not area.monitoring or not area.input_ray_pickable:
			_fail("Interaction area is not enabled for targeting: " + path)
			return
		var is_window_target := path.ends_with("WindowInteraction")
		if not is_window_target and (not area.has_meta("interaction_visual_bounds_center") or not area.has_meta("interaction_visual_bounds_size") or not area.has_meta("interaction_padding")):
			_fail("Interaction area has no computed visible-mesh bounds: " + path)
			return
		if is_window_target:
			# The window ray target is deliberately positioned on the room side
			# of the wall and fitted from the measured aperture, not from a mesh
			# centre. Validate its actual collider dimensions/placement separately.
			var window_shape := collision.shape as BoxShape3D
			if window_shape.size.x < 1.5 or window_shape.size.y < 1.2 or window_shape.size.z <= 0.0:
				_fail("Window interaction target does not cover the measured aperture: %s" % str(window_shape.size))
				return
			var wall_collision := _world.get_node_or_null("Room/LeftWall/Collision") as CollisionShape3D
			var wall_box := wall_collision.shape as BoxShape3D if wall_collision != null else null
			if wall_box == null:
				_fail("Cannot verify the room-side window target without the left-wall collision")
				return
			var wall_inner_face_x := wall_collision.global_position.x + wall_box.size.x * absf(wall_collision.global_transform.basis.get_scale().x) * 0.5
			if area.global_position.x <= wall_inner_face_x:
				_fail("Window interaction target is not on the room side of the wall: area=%s wall_face_x=%.3f" % [str(area.global_position), wall_inner_face_x])
				return
			continue
		if not area.has_meta("max_interaction_distance"):
			_fail("Interaction area has no object-specific reach limit: " + path)
			return
		var reach := float(area.get_meta("max_interaction_distance"))
		if absf(reach - float(item["range"])) > 0.001:
			_fail("Unexpected reach %.2f m for %s" % [reach, path])
			return
		var expected_center: Vector3 = area.get_meta("interaction_visual_bounds_center")
		var visible_size: Vector3 = area.get_meta("interaction_visual_bounds_size")
		var padding: Vector3 = area.get_meta("interaction_padding")
		var shape := collision.shape as BoxShape3D
		var expected_size := Vector3(
			maxf(0.12, visible_size.x + 2.0 * padding.x),
			maxf(0.12, visible_size.y + 2.0 * padding.y),
			maxf(0.12, visible_size.z + 2.0 * padding.z)
		)
		if area.position.distance_to(expected_center) > 0.01:
			_fail("Target centre does not match visible model centre: " + path)
			return
		if (shape.size - expected_size).length() > 0.015:
			_fail("Target shape does not match visible model bounds plus margin: " + path)
			return
		if minf(shape.size.x, minf(shape.size.y, shape.size.z)) <= 0.0:
			_fail("Interaction shape has a non-positive dimension: " + path)
			return

	var desk := _world.get_node("BedroomFurniture/DeskInteraction") as Area3D
	var desk_shape := (desk.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
	if not desk_shape.size.is_equal_approx(Vector3(2.23, 0.24, 0.86)):
		_fail("Desk area must remain a tabletop-only target, not include the chair")
		return
	var clock := _world.get_node("BedroomFurniture/ClockInteraction") as Area3D
	var clock_shape := (clock.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
	if clock_shape.size.x > 1.5 or clock_shape.size.y > 1.5 or clock_shape.size.z > 0.8:
		_fail("Clock interaction target is wider than its visible wall-clock face")
		return
	if clock_shape.size.x < 0.25 or clock_shape.size.y < 0.25:
		_fail("Clock interaction target is too small to select reliably")
		return

	print("Furniture interaction bounds smoke test passed: 11 separate visual envelopes and 11 reach caps.")
	_world.queue_free()
	await process_frame
	quit(0)

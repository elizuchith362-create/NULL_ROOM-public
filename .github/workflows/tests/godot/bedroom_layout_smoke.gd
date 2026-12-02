extends SceneTree


var _test_world: Node3D


func _initialize() -> void:
	call_deferred("_run_bedroom_layout_smoke_test")


func _fail(message: String) -> void:
	push_error("Bedroom layout smoke test failed: " + message)
	if is_instance_valid(_test_world):
		_test_world.free()
		_test_world = null
	quit(1)


func _box_collision_bounds(node_path: String) -> AABB:
	var collision := _test_world.get_node_or_null(node_path) as CollisionShape3D
	if collision == null or not (collision.shape is BoxShape3D):
		return AABB()
	var box := collision.shape as BoxShape3D
	var half := box.size * 0.5
	var first_point := collision.global_transform * Vector3(-half.x, -half.y, -half.z)
	var minimum := first_point
	var maximum := first_point
	for corner_index in range(1, 8):
		var point := Vector3(
			half.x if (corner_index & 1) != 0 else -half.x,
			half.y if (corner_index & 2) != 0 else -half.y,
			half.z if (corner_index & 4) != 0 else -half.z
		)
		point = collision.global_transform * point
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


func _mesh_world_bounds(node_path: String) -> AABB:
	var mesh_instance := _test_world.get_node_or_null(node_path) as MeshInstance3D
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


func _subtree_mesh_world_bounds(root: Node3D) -> AABB:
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


func _bounds_center(bounds: AABB) -> Vector3:
	return bounds.position + bounds.size * 0.5


func _transformed_box_bounds(box_transform: Transform3D, box_size: Vector3) -> AABB:
	var half := box_size * 0.5
	var first_point := box_transform * Vector3(-half.x, -half.y, -half.z)
	var minimum := first_point
	var maximum := first_point
	for corner_index in range(1, 8):
		var point := Vector3(
			half.x if (corner_index & 1) != 0 else -half.x,
			half.y if (corner_index & 2) != 0 else -half.y,
			half.z if (corner_index & 4) != 0 else -half.z
		)
		point = box_transform * point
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


func _aabbs_overlap(first: AABB, second: AABB, tolerance: float = 0.01) -> bool:
	return (
		minf(first.end.x, second.end.x) - maxf(first.position.x, second.position.x) > tolerance
		and minf(first.end.y, second.end.y) - maxf(first.position.y, second.position.y) > tolerance
		and minf(first.end.z, second.end.z) - maxf(first.position.z, second.position.z) > tolerance
	)


func _run_bedroom_layout_smoke_test() -> void:
	var packed_scene := load("res://main_world.tscn") as PackedScene
	if packed_scene == null:
		_fail("Unable to load res://main_world.tscn")
		return
	var world := packed_scene.instantiate() as Node3D
	if world == null:
		_fail("Main world scene root is not a Node3D")
		return
	_test_world = world
	get_root().add_child(world)
	await process_frame

	# Use collision bounds after the full Room and BedroomFurniture parent
	# transforms have been applied. This checks real gameplay footprints, not
	# the unscaled dimensions written in the scene file.
	var right_wall := _box_collision_bounds("Room/RightWall/Collision")
	var wardrobe := _box_collision_bounds("BedroomFurniture/Wardrobe/CollisionShape3D")
	var bed := _box_collision_bounds("BedroomFurniture/Bed/CollisionShape3D")
	var bedside_table := _box_collision_bounds("BedroomFurniture/BedsideTableCollision/CollisionShape3D")
	var desk := _box_collision_bounds("BedroomFurniture/Desk/CollisionShape3D")
	var chair_seat := _box_collision_bounds("BedroomFurniture/DeskChair/SeatCollision")
	var bookshelf := _box_collision_bounds("BedroomFurniture/Bookshelf/CollisionShape3D")
	var rug := _mesh_world_bounds("BedroomFurniture/Rug")

	for item in [
		{"name": "right wall", "bounds": right_wall},
		{"name": "wardrobe", "bounds": wardrobe},
		{"name": "bed", "bounds": bed},
		{"name": "bedside table", "bounds": bedside_table},
		{"name": "desk", "bounds": desk},
		{"name": "chair seat", "bounds": chair_seat},
		{"name": "bookshelf", "bounds": bookshelf},
		{"name": "rug", "bounds": rug}
	]:
		if item["bounds"].size.length_squared() <= 0.000001:
			_fail("Could not calculate world bounds for " + item["name"])
			return

	# The wardrobe is intentionally close to the right wall, but must not
	# penetrate it or drift far enough away to create an awkward dead gap.
	var wardrobe_wall_gap := right_wall.position.x - (wardrobe.position.x + wardrobe.size.x)
	if wardrobe_wall_gap < 0.015 or wardrobe_wall_gap > 0.10:
		_fail("Wardrobe/right-wall clearance is outside the 1.5-10 cm target: %.3f m" % wardrobe_wall_gap)
		return

	# Keep the bedside cabinet close to the bed without allowing their
	# collision envelopes to overlap.
	var bed_table_gap := bedside_table.position.x - (bed.position.x + bed.size.x)
	if bed_table_gap < 0.15:
		_fail("Bed and bedside table are too close or overlapping: %.3f m" % bed_table_gap)
		return

	# The chair must remain separated from the desk front edge so the player
	# can approach and sit without the two collision bodies blocking each other.
	var desk_chair_gap := chair_seat.position.z - (desk.position.z + desk.size.z)
	if desk_chair_gap < 0.12:
		_fail("Desk/chair approach clearance is too small: %.3f m" % desk_chair_gap)
		return

	# The bookshelf is behind the desk, with a clear gap between their
	# collision envelopes for wall-side access and visual separation.
	var bookshelf_desk_gap := desk.position.z - (bookshelf.position.z + bookshelf.size.z)
	if bookshelf_desk_gap < 0.30:
		_fail("Bookshelf/desk clearance is too small: %.3f m" % bookshelf_desk_gap)
		return

	# The central rug should not intrude into the bed collision footprint.
	var bed_rug_gap := rug.position.x - (bed.position.x + bed.size.x)
	if bed_rug_gap < 0.30:
		_fail("Bed/rug separation is too small: %.3f m" % bed_rug_gap)
		return

	# Imported wardrobe render bounds must stay within the original physics
	# envelope and remain centred on the collider after the full parent rotation.
	var wardrobe_model := _test_world.get_node_or_null("BedroomFurniture/Wardrobe/OptimizedWardrobeModel") as Node3D
	var wardrobe_bounds := _subtree_mesh_world_bounds(wardrobe_model) if wardrobe_model != null else AABB()
	if wardrobe_bounds.size.length_squared() <= 0.000001:
		_fail("Optimized wardrobe has no measurable world-space mesh bounds")
		return
	var wardrobe_center_error := (_bounds_center(wardrobe_bounds) - _bounds_center(wardrobe)).abs()
	if wardrobe_center_error.x > 0.025 or wardrobe_center_error.y > 0.025 or wardrobe_center_error.z > 0.025:
		_fail("Optimized wardrobe visual is not centred on its collision envelope: %s" % str(wardrobe_center_error))
		return
	if wardrobe_bounds.size.x > wardrobe.size.x + 0.02 or wardrobe_bounds.size.y > wardrobe.size.y + 0.02 or wardrobe_bounds.size.z > wardrobe.size.z + 0.02:
		_fail("Optimized wardrobe visual exceeds its original collision envelope")
		return
	if wardrobe_bounds.size.x < wardrobe.size.x * 0.90 or wardrobe_bounds.size.y < wardrobe.size.y * 0.90 or wardrobe_bounds.size.z < wardrobe.size.z * 0.90:
		_fail("Optimized wardrobe visual does not adequately fill its collision envelope: visual=%s, collider=%s" % [
			str(wardrobe_bounds.size),
			str(wardrobe.size)
		])
		return

	# The imported GLB is a complete window-and-curtain assembly, so validate its
	# rendered bounds against the original outer frame rather than the glass alone.
	# The source asset uses a portrait-ish proportion; fit X/Y independently so
	# its wooden frame fills the existing wide opening without constraining width
	# to the much thinner front-to-back depth.
	var window_frame := _mesh_world_bounds("BedroomFurniture/Window/Frame")
	var window_glass := _mesh_world_bounds("BedroomFurniture/Window/Glass")
	var curtains_model := _test_world.get_node_or_null("BedroomFurniture/Curtains/OptimizedWindowCurtainsModel") as Node3D
	var curtains_bounds := _subtree_mesh_world_bounds(curtains_model) if curtains_model != null else AABB()
	if (
		window_frame.size.length_squared() <= 0.000001
		or window_glass.size.length_squared() <= 0.000001
		or curtains_bounds.size.length_squared() <= 0.000001
	):
		_fail("Unable to measure the imported window assembly or original frame/glass bounds")
		return
	var window_center := _bounds_center(window_frame)
	var glass_center := _bounds_center(window_glass)
	var curtains_center := _bounds_center(curtains_bounds)
	var center_error := (curtains_center - window_center).abs()
	# The frame is intentionally offset toward the room to sit on the inner
	# wall face. Its depth-axis centre therefore must not equal the glass plane;
	# vertical and horizontal opening alignment must still remain exact.
	if center_error.y > 0.04 or center_error.z > 0.04:
		_fail("Imported window assembly is not centred vertically/horizontally on the original frame: %s" % str(center_error))
		return
	if center_error.x > 0.16:
		_fail("Imported window assembly depth offset exceeds the room-side mounting allowance: %s" % str(center_error))
		return
	if absf(glass_center.y - window_center.y) > 0.025 or absf(glass_center.z - window_center.z) > 0.025:
		_fail("Original glass and frame centres no longer align")
		return
	if absf(curtains_bounds.size.z - window_frame.size.z) > 0.03:
		_fail("Imported window assembly width differs from the frame envelope: assembly=%.3f m, frame=%.3f m" % [
			curtains_bounds.size.z,
			window_frame.size.z
		])
		return
	if absf(curtains_bounds.size.y - window_frame.size.y) > 0.03:
		_fail("Imported window assembly height differs from the frame envelope: assembly=%.3f m, frame=%.3f m" % [
			curtains_bounds.size.y,
			window_frame.size.y
		])
		return
	if curtains_bounds.size.x > window_frame.size.x + 0.06:
		_fail("Imported window assembly protrudes too far from the wall plane")
		return

	# The outer window frame and curtain rod must remain below the ceiling
	# underside. The opening and its interaction target must share the lowered
	# vertical centre so touch/ray picking still matches the visible window.
	var ceiling_bounds := _mesh_world_bounds("Room/Ceiling")
	var curtain_rod := _mesh_world_bounds("BedroomFurniture/Curtains/CurtainRod")
	if window_frame.size.length_squared() <= 0.000001 or ceiling_bounds.size.length_squared() <= 0.000001:
		_fail("Unable to measure the window frame or room ceiling")
		return
	var ceiling_underside_y := ceiling_bounds.position.y
	var window_frame_top_y := window_frame.position.y + window_frame.size.y
	if window_frame_top_y > ceiling_underside_y + 0.01:
		_fail("Window frame penetrates the ceiling by %.3f m" % (window_frame_top_y - ceiling_underside_y))
		return
	var imported_window_top_y := curtains_bounds.position.y + curtains_bounds.size.y
	if imported_window_top_y > ceiling_underside_y + 0.01:
		_fail("Imported window assembly penetrates the ceiling by %.3f m" % (imported_window_top_y - ceiling_underside_y))
		return
	if curtain_rod.size.length_squared() <= 0.000001 or curtain_rod.position.y + curtain_rod.size.y > ceiling_underside_y + 0.01:
		_fail("Curtain rod is missing or protrudes through the ceiling")
		return
	var window_area := _test_world.get_node_or_null("BedroomFurniture/WindowInteraction") as Area3D
	if window_area == null or absf(window_area.global_position.y - window_center.y) > 0.025:
		_fail("Window interaction target is not vertically centred on the lowered window")
		return

	# The imported rear-door frame must fill the actual gap between the two
	# back-wall segments, with its top tucked under the structural header.
	var door_frame_bounds := _mesh_world_bounds("BedroomFurniture/RearDoor/ImportedRearDoorFrame")
	var back_wall_left_bounds := _box_collision_bounds("Room/BackWallLeft/Collision")
	var back_wall_right_bounds := _box_collision_bounds("Room/BackWallRight/Collision")
	var door_header_bounds := _box_collision_bounds("Room/DoorHeader/Collision")
	if door_frame_bounds.size.length_squared() <= 0.000001:
		_fail("Imported rear door frame has no measurable geometry")
		return
	var opening_left_x := back_wall_left_bounds.position.x + back_wall_left_bounds.size.x
	var opening_right_x := back_wall_right_bounds.position.x
	var frame_left_x := door_frame_bounds.position.x
	var frame_right_x := door_frame_bounds.position.x + door_frame_bounds.size.x
	var frame_top_y := door_frame_bounds.position.y + door_frame_bounds.size.y
	if absf(frame_left_x - opening_left_x) > 0.06 or absf(frame_right_x - opening_right_x) > 0.06:
		_fail("Rear door frame does not match the wall opening: frame=[%.3f, %.3f], gap=[%.3f, %.3f]" % [
			frame_left_x, frame_right_x, opening_left_x, opening_right_x
		])
		return
	if frame_top_y > door_header_bounds.position.y + 0.04 or door_frame_bounds.position.y < -0.02:
		_fail("Rear door frame height does not fit the opening below the header")
		return

	# Sample the hinged door's swept collision footprint from closed to fully
	# open. Its rotation must not push the leaf through the adjacent furniture.
	var hinge := _test_world.get_node_or_null("BedroomFurniture/RearDoor/Hinge") as Node3D
	var door_body := _test_world.get_node_or_null("BedroomFurniture/RearDoor/Hinge/DoorBody") as StaticBody3D
	var door_collision := _test_world.get_node_or_null("BedroomFurniture/RearDoor/Hinge/DoorBody/CollisionShape3D") as CollisionShape3D
	if hinge == null or door_body == null or door_collision == null or not (door_collision.shape is BoxShape3D):
		_fail("Door hinge or fitted door collision is missing for swing-clearance validation")
		return
	var door_box := door_collision.shape as BoxShape3D
	var blockers := [
		{"name": "bed", "bounds": bed},
		{"name": "desk", "bounds": desk},
		{"name": "bookshelf", "bounds": bookshelf},
		{"name": "wardrobe", "bounds": wardrobe}
	]
	for angle_degrees in [0.0, -30.0, -60.0, -92.0]:
		var hinge_rotation := Transform3D(Basis(Vector3.UP, deg_to_rad(angle_degrees)), Vector3.ZERO)
		var collision_transform := hinge.global_transform * hinge_rotation * door_body.transform * door_collision.transform
		var swing_bounds := _transformed_box_bounds(collision_transform, door_box.size)
		for blocker in blockers:
			if _aabbs_overlap(swing_bounds, blocker["bounds"]):
				_fail("Door leaf at %.0f degrees overlaps %s" % [angle_degrees, blocker["name"]])
				return

	print("Bedroom layout clearances: wardrobe-wall=%.3f m, bed-nightstand=%.3f m, desk-chair=%.3f m, bookshelf-desk=%.3f m, bed-rug=%.3f m" % [
		wardrobe_wall_gap,
		bed_table_gap,
		desk_chair_gap,
		bookshelf_desk_gap,
		bed_rug_gap
	])
	world.queue_free()
	await process_frame
	print("Bedroom layout smoke test passed: furniture collision footprints and principal walking/approach clearances.")
	quit(0)

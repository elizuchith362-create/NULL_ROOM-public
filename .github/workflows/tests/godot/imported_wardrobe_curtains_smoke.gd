extends SceneTree


var _test_world: Node3D


func _initialize() -> void:
	call_deferred("_run_imported_wardrobe_curtains_smoke_test")


func _fail(message: String) -> void:
	push_error("Imported wardrobe/curtains smoke test failed: " + message)
	if is_instance_valid(_test_world):
		_test_world.free()
		_test_world = null
	quit(1)


func _mesh_instances(root: Node) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	if root is MeshInstance3D:
		result.append(root as MeshInstance3D)
	for candidate in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := candidate as MeshInstance3D
		if mesh_instance != null:
			result.append(mesh_instance)
	return result


func _has_valid_imported_geometry(root: Node, label: String) -> bool:
	var meshes := _mesh_instances(root)
	if meshes.is_empty():
		push_error(label + " has no MeshInstance3D nodes")
		return false

	var total_triangles := 0
	var total_surfaces := 0
	for mesh_instance in meshes:
		if mesh_instance.mesh == null or mesh_instance.mesh.get_surface_count() == 0:
			push_error(label + " contains a mesh with no surfaces: " + str(mesh_instance.get_path()))
			return false
		for surface_index in range(mesh_instance.mesh.get_surface_count()):
			var arrays: Array = mesh_instance.mesh.surface_get_arrays(surface_index)
			if arrays.size() <= Mesh.ARRAY_TEX_UV or typeof(arrays[Mesh.ARRAY_VERTEX]) != TYPE_PACKED_VECTOR3_ARRAY:
				push_error(label + " surface is missing vertex or UV arrays")
				return false
			if typeof(arrays[Mesh.ARRAY_TEX_UV]) != TYPE_PACKED_VECTOR2_ARRAY:
				push_error(label + " surface UV array has an unexpected type")
				return false
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			if vertices.is_empty() or vertices.size() != uvs.size():
				push_error(label + " surface has empty geometry or mismatched UVs")
				return false
			if mesh_instance.get_active_material(surface_index) == null:
				push_error(label + " surface lost its imported material")
				return false

			if arrays.size() > Mesh.ARRAY_INDEX and typeof(arrays[Mesh.ARRAY_INDEX]) == TYPE_PACKED_INT32_ARRAY:
				var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				total_triangles += int(indices.size() / 3)
			else:
				total_triangles += int(vertices.size() / 3)
			total_surfaces += 1

	if total_triangles <= 0 or total_surfaces <= 0:
		push_error(label + " has no renderable triangles")
		return false
	print("%s imported geometry: %d meshes, %d surfaces, %d triangles" % [
		label,
		meshes.size(),
		total_surfaces,
		total_triangles
	])
	return true


func _legacy_meshes_hidden_except(root: Node, preserved_subtree: Node) -> bool:
	if root == preserved_subtree:
		return true
	if root is MeshInstance3D and (root as MeshInstance3D).visible:
		return false
	for child in root.get_children():
		if not _legacy_meshes_hidden_except(child, preserved_subtree):
			return false
	return true


func _global_root_mesh_bounds(root: Node3D) -> AABB:
	var has_bounds := false
	var combined := AABB()
	for mesh_instance in _mesh_instances(root):
		if mesh_instance.mesh == null:
			continue
		var local_bounds := mesh_instance.get_aabb()
		for corner_index in range(8):
			var point := mesh_instance.global_transform * local_bounds.get_endpoint(corner_index)
			if not has_bounds:
				combined = AABB(point, Vector3.ZERO)
				has_bounds = true
			else:
				combined = combined.expand(point)
	return combined if has_bounds else AABB()


func _run_imported_wardrobe_curtains_smoke_test() -> void:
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

	# Wardrobe: retain the supplied GLB as a source asset, but render a hollow
	# two-leaf cabinet because the merged source has no independently movable doors.
	var wardrobe := world.get_node_or_null("BedroomFurniture/Wardrobe") as StaticBody3D
	var wardrobe_model := world.get_node_or_null("BedroomFurniture/Wardrobe/OptimizedWardrobeModel") as Node3D
	var wardrobe_collision := world.get_node_or_null("BedroomFurniture/Wardrobe/CollisionShape3D") as CollisionShape3D
	var wardrobe_area := world.get_node_or_null("BedroomFurniture/WardrobeInteraction") as Area3D
	var wardrobe_body := world.get_node_or_null("BedroomFurniture/Wardrobe/Body") as MeshInstance3D
	var wardrobe_interior := world.get_node_or_null("BedroomFurniture/Wardrobe/WardrobeAnimatedInterior") as Node3D
	var left_pivot := world.get_node_or_null("BedroomFurniture/Wardrobe/WardrobeLeftDoorPivot") as Node3D
	var right_pivot := world.get_node_or_null("BedroomFurniture/Wardrobe/WardrobeRightDoorPivot") as Node3D
	if wardrobe == null or wardrobe_model == null:
		_fail("Wardrobe source model was not instantiated under the original StaticBody3D")
		return
	if not _has_valid_imported_geometry(wardrobe_model, "Wardrobe"):
		_fail("Wardrobe source GLB geometry/UV/material validation failed")
		return
	if wardrobe_model.visible:
		_fail("Merged closed wardrobe GLB must not cover the animated cabinet")
		return
	if wardrobe_body == null or wardrobe_body.visible or wardrobe_interior == null:
		_fail("Hollow wardrobe carcass/interior was not constructed")
		return
	if left_pivot == null or right_pivot == null:
		_fail("Independent left/right wardrobe hinge pivots are missing")
		return
	if left_pivot.get_node_or_null("WardrobeDoorLeft") == null or right_pivot.get_node_or_null("WardrobeDoorRight") == null:
		_fail("Wardrobe leaves were not attached to their independent hinges")
		return
	if wardrobe_collision == null or wardrobe_collision.shape == null or not (wardrobe_collision.shape is BoxShape3D):
		_fail("Original wardrobe collision shape is missing")
		return
	var wardrobe_box := wardrobe_collision.shape as BoxShape3D
	if absf(wardrobe_box.size.x - 1.7) > 0.001 or absf(wardrobe_box.size.y - 2.7) > 0.001 or absf(wardrobe_box.size.z - 0.78) > 0.001:
		_fail("Wardrobe collider changed while replacing visual geometry")
		return
	if wardrobe_area == null or not wardrobe_area.input_ray_pickable or not wardrobe_area.is_in_group("wardrobe_interaction"):
		_fail("Original WardrobeInteraction ray-pick area or group was lost")
		return
	var wardrobe_area_shape := wardrobe_area.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if wardrobe_area_shape == null or wardrobe_area_shape.shape == null:
		_fail("Original wardrobe interaction collision shape is missing")
		return

	# The interaction must drive actual two-leaf hinge motion, not only update text,
	# and each open/close action must trigger the loaded creak sound.
	var room_audio_players: Dictionary = world.get("room_audio_players")
	var wardrobe_audio := room_audio_players.get("wardrobe") as AudioStreamPlayer
	if wardrobe_audio == null or wardrobe_audio.stream == null:
		_fail("Wardrobe creak audio player or stream is missing")
		return
	world.set("wardrobe_is_open", false)
	world.call("_set_wardrobe_visual_state", false, false)
	world.call("_toggle_wardrobe_interaction")
	if not wardrobe_audio.playing:
		_fail("Opening the wardrobe did not trigger its creak sound")
		return
	if not bool(world.get("wardrobe_is_open")):
		_fail("Wardrobe interaction did not enter its open state")
		return
	await create_timer(1.02).timeout
	if absf(left_pivot.rotation_degrees.y + 118.0) > 1.0 or absf(right_pivot.rotation_degrees.y - 118.0) > 1.0:
		_fail("Wardrobe leaves did not complete their opposing hinge animations")
		return
	var subtitle_panel := world.get("subtitle_panel") as PanelContainer
	var subtitle_body := world.get("subtitle_body") as Label
	if subtitle_panel == null or not subtitle_panel.visible or subtitle_body == null or not subtitle_body.text.contains("柜门打开了"):
		_fail("Wardrobe inspection did not display its bottom subtitle")
		return
	world.call("_toggle_wardrobe_interaction")
	if not wardrobe_audio.playing:
		_fail("Closing the wardrobe did not trigger its creak sound")
		return
	await create_timer(1.02).timeout
	if bool(world.get("wardrobe_is_open")) or absf(left_pivot.rotation_degrees.y) > 1.0 or absf(right_pivot.rotation_degrees.y) > 1.0:
		_fail("Wardrobe did not close both hinged leaves")
		return
	if not subtitle_body.text.contains("柜门"):
		_fail("Wardrobe close feedback did not update the bottom subtitle")
		return

	# The rear door is a fixed architectural barrier, not an openable prop.
	var rear_door := world.get_node_or_null("BedroomFurniture/RearDoor") as Node3D
	var door_hinge := world.get_node_or_null("BedroomFurniture/RearDoor/Hinge") as Node3D
	var door_frame := world.get_node_or_null("BedroomFurniture/RearDoor/ImportedRearDoorFrame") as MeshInstance3D
	if rear_door == null or door_hinge == null or door_frame == null or door_frame.mesh == null:
		_fail("Imported rear door frame or locked hinge is missing")
		return
	world.call("_toggle_door")
	if bool(world.get("door_is_open")) or door_hinge.rotation.length() > 0.001:
		_fail("Rear door must remain locked and must not animate open")
		return

	# The imported GLB contains a complete wooden window and its two curtains.
	# Verify that only the scenery and glass remain from the old window assembly.
	var curtains := world.get_node_or_null("BedroomFurniture/Curtains") as Node3D
	var curtains_model := world.get_node_or_null("BedroomFurniture/Curtains/OptimizedWindowCurtainsModel") as Node3D
	var window_root := world.get_node_or_null("BedroomFurniture/Window") as Node3D
	var window_glass := world.get_node_or_null("BedroomFurniture/Window/Glass") as MeshInstance3D
	var night_view := world.get_node_or_null("BedroomFurniture/Window/DistantNightView") as Node3D
	var window_area := world.get_node_or_null("BedroomFurniture/WindowInteraction") as Area3D
	if curtains == null or curtains_model == null or window_root == null or window_glass == null or night_view == null or window_area == null:
		_fail("Window frame, glass, curtain root, night backdrop or interaction area is missing")
		return
	var moon := night_view.get_node_or_null("Moon") as MeshInstance3D
	if moon != null and moon.visible:
		_fail("The obsolete bright moon sphere must be hidden; the night sky is supplied by the window background")
		return
	print("Window/curtain smoke: wardrobe animation passed and obsolete moon sphere is hidden.")
	if curtains == null or curtains_model == null or window_root == null:
		_fail("Optimized window assembly was not instantiated under the existing window/curtain nodes")
		return
	for wall_part_path in ["Room/LeftWall/Collision", "Room/LeftWallFront/Collision", "Room/LeftWallSill/Collision", "Room/LeftWallHeader/Collision"]:
		var wall_part := world.get_node_or_null(wall_part_path) as CollisionShape3D
		if wall_part == null or not (wall_part.shape is BoxShape3D):
			_fail("Window wall opening is missing a structural wall/collision segment: " + wall_part_path)
			return
	var sill_shape := (world.get_node("Room/LeftWallSill/Collision") as CollisionShape3D).shape as BoxShape3D
	var header_shape := (world.get_node("Room/LeftWallHeader/Collision") as CollisionShape3D).shape as BoxShape3D
	if (
		absf(sill_shape.size.z - 2.52) > 0.01
		or absf(header_shape.size.z - 2.52) > 0.01
		or absf(sill_shape.size.y - 0.69) > 0.01
		or absf(header_shape.size.y - 0.09) > 0.01
	):
		_fail("Window aperture dimensions are not matched by the sill/header wall segments")
		return
	var rear_wall_collision := world.get_node("Room/LeftWall/Collision") as CollisionShape3D
	var front_wall_collision := world.get_node("Room/LeftWallFront/Collision") as CollisionShape3D
	var sill_collision := world.get_node("Room/LeftWallSill/Collision") as CollisionShape3D
	var header_collision := world.get_node("Room/LeftWallHeader/Collision") as CollisionShape3D
	var rear_shape := rear_wall_collision.shape as BoxShape3D
	var front_shape := front_wall_collision.shape as BoxShape3D
	var rear_scale := rear_wall_collision.global_transform.basis.get_scale()
	var front_scale := front_wall_collision.global_transform.basis.get_scale()
	var sill_scale := sill_collision.global_transform.basis.get_scale()
	var header_scale := header_collision.global_transform.basis.get_scale()
	var opening_near_z := rear_wall_collision.global_position.z + rear_shape.size.z * absf(rear_scale.z) * 0.5
	var opening_far_z := front_wall_collision.global_position.z - front_shape.size.z * absf(front_scale.z) * 0.5
	var opening_bottom_y := sill_collision.global_position.y + sill_shape.size.y * absf(sill_scale.y) * 0.5
	var opening_top_y := header_collision.global_position.y - header_shape.size.y * absf(header_scale.y) * 0.5
	var ceiling := world.get_node_or_null("Room/Ceiling") as MeshInstance3D
	if ceiling == null:
		_fail("Room ceiling mesh is missing; cannot verify the window header junction")
		return
	var ceiling_bounds := _global_root_mesh_bounds(ceiling)
	if absf(opening_top_y - ceiling_bounds.position.y) > 0.005:
		_fail("Window opening top does not meet the ceiling underside: opening=%.3f m, ceiling=%.3f m" % [
			opening_top_y,
			ceiling_bounds.position.y
		])
		return
	var expected_center := Vector3(
		rear_wall_collision.global_position.x,
		(opening_bottom_y + opening_top_y) * 0.5,
		(opening_near_z + opening_far_z) * 0.5
	)
	var measured_opening_width := opening_far_z - opening_near_z
	var measured_opening_height := opening_top_y - opening_bottom_y
	if absf(measured_opening_width - 2.066) > 0.01 or absf(measured_opening_height - 1.81) > 0.01:
		_fail("Window wall aperture must measure 2.066 x 1.810 m in world space; measured %.3f x %.3f m" % [
			measured_opening_width,
			measured_opening_height
		])
		return
	var wall_thickness_world := rear_shape.size.x * absf(rear_scale.x)
	var wall_inner_face_x := rear_wall_collision.global_position.x + wall_thickness_world * 0.5
	var glass_offset_world := 0.055 * absf(window_root.global_transform.basis.get_scale().z)
	var expected_glass_root := expected_center
	expected_glass_root.x = wall_inner_face_x - glass_offset_world
	if (window_root.global_position - expected_glass_root).length() > 0.01:
		_fail("Window glass plane is not flush with the room-side wall surface")
		return
	var glass_plane_x := window_glass.global_position.x
	if absf(glass_plane_x - wall_inner_face_x) > 0.01:
		_fail("Window glass is hidden inside the wall instead of sitting at the inner wall face")
		return
	var glass_bounds := window_glass.get_aabb()
	var glass_world_width := glass_bounds.size.x * window_glass.global_transform.basis.x.length()
	var glass_world_height := glass_bounds.size.y * window_glass.global_transform.basis.y.length()
	if glass_world_width < measured_opening_width * 1.005 or glass_world_height < measured_opening_height * 1.005:
		_fail("Window glass does not fully cover the measured wall aperture: %.3f x %.3f m" % [glass_world_width, glass_world_height])
		return
	var night_sky := night_view.get_node_or_null("Sky") as MeshInstance3D
	if night_sky == null or night_sky.mesh == null:
		_fail("Window night-sky backdrop mesh is missing")
		return
	var sky_bounds := night_sky.get_aabb()
	var sky_world_width := sky_bounds.size.x * night_sky.global_transform.basis.x.length()
	var sky_world_height := sky_bounds.size.y * night_sky.global_transform.basis.y.length()
	if sky_world_width < measured_opening_width * 1.005 or sky_world_height < measured_opening_height * 1.005:
		_fail("Night-sky backdrop leaves a gap inside the measured aperture: %.3f x %.3f m" % [sky_world_width, sky_world_height])
		return
	var aperture_depth_world := minf(0.18, maxf(0.10, wall_thickness_world * 0.42))
	var expected_frame_center := expected_center
	expected_frame_center.x = wall_inner_face_x + aperture_depth_world * 0.5 - 0.008
	if (curtains.global_position - expected_frame_center).length() > 0.01:
		_fail("Imported window frame is not positioned on the room side of the wall")
		return
	var window_area_collision := window_area.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var window_area_box := window_area_collision.shape as BoxShape3D if window_area_collision != null else null
	if window_area_box == null:
		_fail("Window interaction hitbox is missing its fitted BoxShape3D")
		return
	var window_area_scale := window_area_collision.global_transform.basis.get_scale()
	if (
		absf(window_area_box.size.x * absf(window_area_scale.x) - measured_opening_width) > 0.01
		or absf(window_area_box.size.y * absf(window_area_scale.y) - measured_opening_height) > 0.01
	):
		_fail("Window interaction hitbox does not match the fitted wall aperture")
		return
	var area_depth_world := window_area_box.size.z * absf(window_area_scale.z)
	var expected_area_center := expected_center
	expected_area_center.x = wall_inner_face_x + area_depth_world * 0.5
	if window_area == null or (window_area.global_position - expected_area_center).length() > 0.01:
		_fail("Window interaction target is not aligned just inside the window frame")
		return
	var imported_window_bounds := _global_root_mesh_bounds(curtains_model)
	if absf(imported_window_bounds.size.z - measured_opening_width) > 0.01 or absf(imported_window_bounds.size.y - measured_opening_height) > 0.01:
		_fail("Imported window frame bounds do not match the fitted wall opening")
		return
	if imported_window_bounds.position.x > wall_inner_face_x + 0.01 or imported_window_bounds.end.x < wall_inner_face_x + 0.08:
		_fail("Imported window frame is buried in the wall or does not protrude into the room")
		return
	if not _has_valid_imported_geometry(curtains_model, "Window and curtains"):
		_fail("Optimized window assembly geometry/UV/material validation failed")
		return
	print("Window/curtain smoke: imported window geometry and UVs passed.")
	for scenery_node in night_view.find_children("*", "MeshInstance3D", true, false):
		var scenery_mesh := scenery_node as MeshInstance3D
		if scenery_mesh != null and (
			str(scenery_mesh.name).begins_with("Building")
			or str(scenery_mesh.name).begins_with("WindowLit")
		) and scenery_mesh.visible:
			_fail("Legacy block-shaped window scenery must not protrude through the imported sill: " + str(scenery_mesh.name))
			return
	for mesh_node in curtains_model.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		for surface_index in range(mesh_instance.mesh.get_surface_count()):
			var material := mesh_instance.get_active_material(surface_index) as BaseMaterial3D
			if material != null and (material.metallic > 0.01 or material.roughness < 0.86 or material.metallic_specular > 0.20):
				_fail("Imported window/curtain material still has a harsh metallic/specular response")
				return
	print("Window/curtain smoke: old skyline hidden and imported materials checked.")
	for legacy_path in [
		"LeftCurtain",
		"RightCurtain",
		"LeftCurtainPleatA",
		"LeftCurtainPleatB",
		"RightCurtainPleatA",
		"RightCurtainPleatB",
		"LeftCurtainHem",
		"RightCurtainHem",
		"CurtainRod",
		"CurtainTieLeft",
		"CurtainTieRight"
	]:
		var legacy_visual := curtains.get_node_or_null(legacy_path) as MeshInstance3D
		if legacy_visual != null and legacy_visual.visible:
			_fail("Legacy curtain/window hardware remains visible: " + legacy_path)
			return
	if window_glass == null or not window_glass.visible or night_view == null or not night_view.visible:
		_fail("Imported window must preserve the original transparent glass and distant night scenery")
		return
	for legacy_path in [
		"Frame",
		"WindowMullionVertical",
		"WindowMullionHorizontal",
		"WindowMullionLeft",
		"WindowMullionCenter",
		"WindowSillDetail",
		"WindowInnerHeaderTrim",
		"WindowInnerLeftTrim",
		"WindowInnerRightTrim"
	]:
		var legacy_window_mesh := window_root.get_node_or_null(legacy_path) as MeshInstance3D
		if legacy_window_mesh != null and legacy_window_mesh.visible:
			_fail("Legacy window frame detail remains visible beside the imported assembly: " + legacy_path)
			return
	if window_area == null or not window_area.input_ray_pickable or not window_area.is_in_group("window_interaction"):
		_fail("Original WindowInteraction ray-pick area or group was lost")
		return
	var window_area_shape := window_area.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if window_area_shape == null or window_area_shape.shape == null:
		_fail("Original window interaction collision shape is missing")
		return

	print("Window/curtain smoke: original interaction and glass checks passed; releasing world.")
	world.queue_free()
	await process_frame
	print("Imported furniture smoke test passed: wardrobe collider/interaction plus complete window-and-curtain GLB, preserved glass/night scenery and original window interaction.")
	quit(0)

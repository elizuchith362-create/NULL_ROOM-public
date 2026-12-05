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

	# Wardrobe: use only the hollow procedural cabinet and its independent
	# hinged leaves. The merged, permanently closed source GLB is intentionally
	# no longer shipped or loaded.
	var wardrobe := world.get_node_or_null("BedroomFurniture/Wardrobe") as StaticBody3D
	var wardrobe_collision := world.get_node_or_null("BedroomFurniture/Wardrobe/CollisionShape3D") as CollisionShape3D
	var wardrobe_area := world.get_node_or_null("BedroomFurniture/WardrobeInteraction") as Area3D
	var wardrobe_body := world.get_node_or_null("BedroomFurniture/Wardrobe/Body") as MeshInstance3D
	var wardrobe_interior := world.get_node_or_null("BedroomFurniture/Wardrobe/WardrobeAnimatedInterior") as Node3D
	var left_pivot := world.get_node_or_null("BedroomFurniture/Wardrobe/WardrobeLeftDoorPivot") as Node3D
	var right_pivot := world.get_node_or_null("BedroomFurniture/Wardrobe/WardrobeRightDoorPivot") as Node3D
	if wardrobe == null:
		_fail("Original wardrobe StaticBody3D is missing")
		return
	if wardrobe_body == null or wardrobe_body.visible or wardrobe_interior == null:
		_fail("Hollow wardrobe carcass/interior was not constructed")
		return
	if left_pivot == null or right_pivot == null:
		_fail("Independent left/right wardrobe hinge pivots are missing")
		return
	var left_door_leaf := left_pivot.get_node_or_null("WardrobeDoorLeft") as MeshInstance3D
	var right_door_leaf := right_pivot.get_node_or_null("WardrobeDoorRight") as MeshInstance3D
	var left_door_rail := left_pivot.get_node_or_null("WardrobePanelRailLeft") as MeshInstance3D
	var right_door_rail := right_pivot.get_node_or_null("WardrobePanelRailRight") as MeshInstance3D
	if left_door_rail == null or right_door_rail == null or not left_door_rail.visible or not right_door_rail.visible:
		_fail("Wardrobe decorative rails must be attached to and visible on the moving leaves")
		return
	if left_door_leaf == null or right_door_leaf == null or left_door_leaf.mesh == null or right_door_leaf.mesh == null:
		_fail("Wardrobe leaves were not attached to their independent hinges with valid meshes")
		return
	if not left_door_leaf.visible or not right_door_leaf.visible:
		_fail("Wardrobe door leaves are hidden, so hinge animation cannot be seen")
		return
	if wardrobe_collision == null or wardrobe_collision.shape == null or not (wardrobe_collision.shape is BoxShape3D):
		_fail("Original wardrobe collision shape is missing")
		return
	var wardrobe_box := wardrobe_collision.shape as BoxShape3D
	if wardrobe_box.size.x <= 0.0 or wardrobe_box.size.y <= 0.0 or wardrobe_box.size.z <= 0.0:
		_fail("Wardrobe collision shape has no usable volume")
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
	var opening_tween := world.get("wardrobe_tween") as Tween
	if opening_tween == null:
		_fail("Wardrobe opening did not create an animation tween")
		return
	await opening_tween.finished
	var opened_left_angle := left_pivot.rotation_degrees.y
	var opened_right_angle := right_pivot.rotation_degrees.y
	if opened_left_angle >= 0.0 or opened_right_angle <= 0.0:
		_fail("Wardrobe leaves did not animate in opposing directions")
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
	var closing_tween := world.get("wardrobe_tween") as Tween
	if closing_tween == null:
		_fail("Wardrobe closing did not create an animation tween")
		return
	await closing_tween.finished
	if bool(world.get("wardrobe_is_open")) or absf(left_pivot.rotation_degrees.y) >= absf(opened_left_angle) or absf(right_pivot.rotation_degrees.y) >= absf(opened_right_angle):
		_fail("Wardrobe did not return both hinged leaves toward their closed positions")
		return
	if not subtitle_body.text.contains("柜门"):
		_fail("Wardrobe close feedback did not update the bottom subtitle")
		return

	# The legacy chapter dialogue uses the silent-feedback path. It must still
	# toggle the 3D door state and run both hinge tweens instead of skipping them.
	world.callv("_toggle_wardrobe_interaction", [false])
	if not bool(world.get("wardrobe_is_open")):
		_fail("Silent/legacy wardrobe interaction changed no 3D open state")
		return
	var silent_open_tween := world.get("wardrobe_tween") as Tween
	if silent_open_tween == null:
		_fail("Silent/legacy wardrobe interaction did not start the hinge animation")
		return
	await silent_open_tween.finished
	if left_pivot.rotation_degrees.y >= 0.0 or right_pivot.rotation_degrees.y <= 0.0:
		_fail("Silent/legacy wardrobe interaction did not open both hinged leaves")
		return
	world.callv("_toggle_wardrobe_interaction", [false])
	var silent_close_tween := world.get("wardrobe_tween") as Tween
	if silent_close_tween == null:
		_fail("Silent/legacy wardrobe close did not start the hinge animation")
		return
	await silent_close_tween.finished
	if bool(world.get("wardrobe_is_open")) or not left_pivot.rotation_degrees.is_zero_approx() or not right_pivot.rotation_degrees.is_zero_approx():
		_fail("Silent/legacy wardrobe close did not return both leaves to zero rotation")
		return

	# The rear door is a fixed architectural barrier, not an openable prop.
	var rear_door := world.get_node_or_null("BedroomFurniture/RearDoor") as Node3D
	var door_hinge := world.get_node_or_null("BedroomFurniture/RearDoor/Hinge") as Node3D
	var door_frame := world.get_node_or_null("BedroomFurniture/RearDoor/ImportedRearDoorFrame") as MeshInstance3D
	if rear_door == null or door_hinge == null or door_frame == null or door_frame.mesh == null:
		_fail("Imported rear door frame or locked hinge is missing")
		return
	world.call("_toggle_door")
	if bool(world.get("door_is_open")) or not door_hinge.rotation.is_zero_approx():
		_fail("Rear door must remain locked and must not animate open")
		return

	# Window: validate the StandardMaterial3D-only glass/cloth stack and preserve
	# the original curtain panels independently from the newly uploaded frame.
	var curtains := world.get_node_or_null("BedroomFurniture/Curtains") as Node3D
	var window_root := world.get_node_or_null("BedroomFurniture/Window") as Node3D
	var window_glass := world.get_node_or_null("BedroomFurniture/Window/Glass") as MeshInstance3D
	var legacy_window_frame := world.get_node_or_null("BedroomFurniture/Window/Frame") as MeshInstance3D
	var night_view := world.get_node_or_null("BedroomFurniture/Window/DistantNightView") as Node3D
	var window_area := world.get_node_or_null("BedroomFurniture/WindowInteraction") as Area3D
	if curtains == null or window_root == null or window_glass == null or legacy_window_frame == null or night_view == null or window_area == null:
		_fail("Window frame, transparent glass, separate curtains, night backdrop or interaction area is missing")
		return
	var glass_material := window_glass.material_override as StandardMaterial3D
	if glass_material == null:
		_fail("Window glass must use StandardMaterial3D, not a shader or ORM material")
		return
	if glass_material.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA:
		_fail("Window glass must use Alpha transparency")
		return
	if not is_equal_approx(glass_material.albedo_color.r, 0.667) or not is_equal_approx(glass_material.albedo_color.g, 0.769) or not is_equal_approx(glass_material.albedo_color.b, 0.847) or not is_equal_approx(glass_material.albedo_color.a, 0.16):
		_fail("Window glass tint/alpha no longer matches the light blue-grey translucent setting")
		return
	if glass_material.roughness > 0.1 or glass_material.metallic != 0.0 or glass_material.metallic_specular < 0.79:
		_fail("Window glass roughness, metallic or specular settings are outside the intended range")
		return
	if window_glass.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		_fail("Window glass must not cast shadows across the night-road lighting")
		return

	var imported_curtains := curtains.get_node_or_null("ImportedCurtainsFit") as Node3D
	var curtain_animation_target := world.get("curtain_animation_target") as Node3D
	if imported_curtains == null or curtain_animation_target != imported_curtains or not ResourceLoader.exists("res://assets/furniture/window_curtains_optimized.glb"):
		_fail("Optimized curtain GLB was not fitted as the independently animated cloth target")
		return
	var imported_curtain_visible := false
	for curtain_node in imported_curtains.find_children("*", "MeshInstance3D", true, false):
		var imported_panel := curtain_node as MeshInstance3D
		if imported_panel != null and imported_panel.visible and imported_panel.mesh != null:
			imported_curtain_visible = true
			break
	if not imported_curtain_visible:
		_fail("Imported curtain GLB has no visible mesh geometry")
		return
	for legacy_panel_name in [
		"LeftCurtain", "RightCurtain",
		"LeftCurtainPleatA", "LeftCurtainPleatB",
		"RightCurtainPleatA", "RightCurtainPleatB",
		"LeftCurtainHem", "RightCurtainHem"
	]:
		var legacy_panel := curtains.get_node_or_null(legacy_panel_name) as MeshInstance3D
		if legacy_panel != null and legacy_panel.visible:
			_fail("Legacy curtain panel remains visible beside the imported model: " + legacy_panel_name)
			return

	var imported_cloth_mesh_count := 0
	for curtain_node in imported_curtains.find_children("*", "MeshInstance3D", true, false):
		var cloth_mesh := curtain_node as MeshInstance3D
		if cloth_mesh == null or cloth_mesh.mesh == null or not cloth_mesh.visible:
			continue
		imported_cloth_mesh_count += 1
		for surface_index in range(cloth_mesh.mesh.get_surface_count()):
			var cloth_material := cloth_mesh.get_active_material(surface_index) as StandardMaterial3D
			if cloth_material == null:
				_fail("Imported curtain surfaces must use StandardMaterial3D")
				return
			if cloth_material.roughness < 0.99 or cloth_material.metallic != 0.0 or cloth_material.metallic_specular != 0.0:
				_fail("Imported curtain cloth must be fully matte and non-metallic")
				return
			if cloth_material.cull_mode != BaseMaterial3D.CULL_DISABLED or not cloth_material.backlight_enabled or cloth_material.backlight.is_equal_approx(Color.BLACK):
				_fail("Imported curtain cloth must render both sides and use subtle backlight")
				return
			if cloth_material.normal_enabled or cloth_material.texture_filter != BaseMaterial3D.TEXTURE_FILTER_NEAREST:
				_fail("Imported curtain cloth must have no normal map and use nearest texture filtering")
				return
	if imported_cloth_mesh_count == 0:
		_fail("No visible imported cloth mesh remains")
		return
	for hardware_name in ["CurtainRod", "CurtainTieLeft", "CurtainTieRight"]:
		var hardware_mesh := curtains.get_node_or_null(hardware_name) as MeshInstance3D
		if hardware_mesh == null or not hardware_mesh.visible:
			_fail("Curtain brass hardware must remain visible: " + hardware_name)
			return
		var hardware_material := hardware_mesh.get_active_material(0) as StandardMaterial3D
		if hardware_material == null or hardware_material.metallic <= 0.0:
			_fail("Curtain brass hardware lost its original metallic material: " + hardware_name)
			return

	var imported_frame := window_root.get_node_or_null("ImportedWindowFrameFit") as Node3D
	var frame_asset_available := ResourceLoader.exists("res://assets/furniture/optimized_window_frame.glb")
	if frame_asset_available and imported_frame == null:
		_fail("The uploaded window-frame GLB exists but was not fitted into the wall opening")
		return
	if frame_asset_available and legacy_window_frame.visible:
		_fail("The old procedural frame must be hidden after the imported frame is installed")
		return
	if not frame_asset_available and not legacy_window_frame.visible:
		_fail("The fallback window frame must remain visible until the new GLB is installed")

	var moon := night_view.get_node_or_null("Moon") as MeshInstance3D
	if moon != null and moon.visible:
		_fail("The obsolete bright moon sphere must remain hidden")
	for wall_part_path in ["Room/LeftWall/Collision", "Room/LeftWallFront/Collision", "Room/LeftWallSill/Collision", "Room/LeftWallHeader/Collision"]:
		var wall_part := world.get_node_or_null(wall_part_path) as CollisionShape3D
		if wall_part == null or not (wall_part.shape is BoxShape3D):
			_fail("Window wall opening is missing a structural wall/collision segment: " + wall_part_path)
			return
	var sill_shape := (world.get_node("Room/LeftWallSill/Collision") as CollisionShape3D).shape as BoxShape3D
	var header_shape := (world.get_node("Room/LeftWallHeader/Collision") as CollisionShape3D).shape as BoxShape3D
	if sill_shape.size.x <= 0.0 or sill_shape.size.y <= 0.0 or sill_shape.size.z <= 0.0 or header_shape.size.x <= 0.0 or header_shape.size.y <= 0.0 or header_shape.size.z <= 0.0:
		_fail("Window sill/header collision segments have no usable volume")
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
	if not is_equal_approx(opening_top_y, ceiling_bounds.position.y):
		_fail("Window opening top does not meet the ceiling underside")
		return
	var expected_center := Vector3(
		rear_wall_collision.global_position.x,
		(opening_bottom_y + opening_top_y) * 0.5,
		(opening_near_z + opening_far_z) * 0.5
	)
	var measured_opening_width := opening_far_z - opening_near_z
	var measured_opening_height := opening_top_y - opening_bottom_y
	var wall_thickness_world := rear_shape.size.x * absf(rear_scale.x)
	var wall_inner_face_x := rear_wall_collision.global_position.x + wall_thickness_world * 0.5
	if not is_equal_approx(window_root.global_position.y, expected_center.y) or not is_equal_approx(window_root.global_position.z, expected_center.z):
		_fail("Window glass is not centred in the wall opening")
		return
	if not is_equal_approx(window_glass.global_position.x, wall_inner_face_x + 0.025):
		_fail("Window glass is not offset into the room from the wall's inner face")
		return
	var glass_bounds := window_glass.get_aabb()
	var glass_world_width := glass_bounds.size.x * window_glass.global_transform.basis.x.length()
	var glass_world_height := glass_bounds.size.y * window_glass.global_transform.basis.y.length()
	if glass_world_width < measured_opening_width or glass_world_height < measured_opening_height:
		_fail("Window glass does not fully cover the measured wall aperture")
		return
	var night_sky := night_view.get_node_or_null("Sky") as MeshInstance3D
	if night_sky == null or night_sky.mesh == null:
		_fail("Window night-sky/night-road backdrop mesh is missing")
		return
	var sky_bounds := night_sky.get_aabb()
	var sky_world_width := sky_bounds.size.x * night_sky.global_transform.basis.x.length()
	var sky_world_height := sky_bounds.size.y * night_sky.global_transform.basis.y.length()
	if sky_world_width < measured_opening_width or sky_world_height < measured_opening_height:
		_fail("Night-road backdrop leaves a gap inside the measured aperture")
		return
	if not curtains.global_position.is_equal_approx(Vector3(curtains.global_position.x, expected_center.y, expected_center.z)):
		_fail("Separate curtains are not centred on the wall opening")
		return
	if curtains.global_position.x < wall_inner_face_x + 0.15:
		_fail("Curtain assembly is still too close to the grey wall and may be occluded")
		return
	var curtain_world_bounds := _global_root_mesh_bounds(imported_curtains)
	if curtain_world_bounds == AABB() or curtain_world_bounds.position.x <= wall_inner_face_x + 0.015:
		_fail("Imported curtain fabric still intersects or hides behind the grey wall")
		return
	var window_area_collision := window_area.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var window_area_box := window_area_collision.shape as BoxShape3D if window_area_collision != null else null
	if window_area_box == null:
		_fail("Window interaction hitbox is missing its fitted BoxShape3D")
		return
	var window_area_scale := window_area_collision.global_transform.basis.get_scale()
	if (
		not is_equal_approx(window_area_box.size.x * absf(window_area_scale.x), measured_opening_width)
		or not is_equal_approx(window_area_box.size.y * absf(window_area_scale.y), measured_opening_height)
	):
		_fail("Window interaction hitbox does not match the fitted wall aperture")
		return
	var area_depth_world := window_area_box.size.z * absf(window_area_scale.z)
	var expected_area_center := expected_center
	expected_area_center.x = wall_inner_face_x + area_depth_world * 0.5
	if not window_area.global_position.is_equal_approx(expected_area_center):
		_fail("Window interaction target is not aligned just inside the window frame")
		return
	if imported_frame != null:
		var imported_bounds := _global_root_mesh_bounds(imported_frame)
		if imported_bounds == AABB() or not is_equal_approx(imported_bounds.size.z, measured_opening_width) or not is_equal_approx(imported_bounds.size.y, measured_opening_height):
			_fail("Imported window frame bounds do not match the measured wall opening")
			return
		if not _has_valid_imported_geometry(imported_frame, "Window frame"):
			_fail("New window-frame GLB geometry/UV/material validation failed")
			return
	for scenery_node in night_view.find_children("*", "MeshInstance3D", true, false):
		var scenery_mesh := scenery_node as MeshInstance3D
		if scenery_mesh != null and (
			str(scenery_mesh.name).begins_with("Building")
			or str(scenery_mesh.name).begins_with("WindowLit")
		) and scenery_mesh.visible:
			_fail("Legacy block-shaped window scenery must stay hidden: " + str(scenery_mesh.name))
			return
	if not window_glass.visible or not night_view.visible:
		_fail("Window glass and distant night scenery must remain visible")
		return
	if window_area == null or not window_area.input_ray_pickable or not window_area.is_in_group("window_interaction"):
		_fail("Original WindowInteraction ray-pick area or group was lost")
		return
	var window_area_shape := window_area.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if window_area_shape == null or window_area_shape.shape == null:
		_fail("Original window interaction collision shape is missing")
		return

	# The curtain interaction must lift the imported cloth above the opening,
	# then lower it back to the original fitted position on the next interaction.
	var closed_curtain_position := curtain_animation_target.position
	var closed_curtain_global_y := curtain_animation_target.global_position.y
	var rod_before_lift := (curtains.get_node("CurtainRod") as Node3D).global_position
	var left_tie_before_lift := (curtains.get_node("CurtainTieLeft") as Node3D).global_position
	var right_tie_before_lift := (curtains.get_node("CurtainTieRight") as Node3D).global_position
	world.call("_toggle_window_curtains")
	if not bool(world.get("curtains_is_raised")):
		_fail("Window interaction did not enter the raised-curtain state")
		return
	var raise_tween := world.get("curtains_tween") as Tween
	if raise_tween == null:
		_fail("Raising the curtains did not create an animation tween")
		return
	await raise_tween.finished
	if curtain_animation_target.global_position.y < closed_curtain_global_y + measured_opening_height:
		_fail("Raised curtains do not fully clear the measured window opening")
		return
	if not (curtains.get_node("CurtainRod") as Node3D).global_position.is_equal_approx(rod_before_lift):
		_fail("Curtain rod moved together with the cloth instead of staying fixed")
		return
	if not (curtains.get_node("CurtainTieLeft") as Node3D).global_position.is_equal_approx(left_tie_before_lift) or not (curtains.get_node("CurtainTieRight") as Node3D).global_position.is_equal_approx(right_tie_before_lift):
		_fail("Curtain tiebacks moved together with the lifted cloth")
		return
	world.call("_toggle_window_curtains")
	if bool(world.get("curtains_is_raised")):
		_fail("Second window interaction did not lower the curtains")
		return
	var lower_tween := world.get("curtains_tween") as Tween
	if lower_tween == null:
		_fail("Lowering the curtains did not create an animation tween")
		return
	await lower_tween.finished
	if not curtain_animation_target.position.is_equal_approx(closed_curtain_position):
		_fail("Curtains did not return to their original closed position")
		return

	print("Window/curtain smoke: original interaction and glass checks passed; releasing world.")
	world.queue_free()
	await process_frame
	print("Imported furniture smoke test passed: wardrobe collider/interaction plus StandardMaterial3D glass, separate matte curtains and preserved night scenery.")
	quit(0)

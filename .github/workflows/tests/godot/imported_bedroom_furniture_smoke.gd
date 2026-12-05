extends SceneTree

var _test_world: Node3D


func _initialize() -> void:
	call_deferred("_run_imported_bedroom_furniture_smoke_test")


func _fail(message: String) -> void:
	push_error("Imported bedroom furniture smoke test failed: " + message)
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


func _validate_imported_geometry(root: Node, label: String) -> bool:
	if root == null:
		push_error(label + " model root is missing")
		return false
	var meshes := _mesh_instances(root)
	if meshes.is_empty():
		push_error(label + " has no MeshInstance3D nodes")
		return false
	var visible_mesh_count := 0
	var surface_count := 0
	var triangle_count := 0
	for mesh_instance in meshes:
		if mesh_instance.mesh == null or mesh_instance.mesh.get_surface_count() == 0:
			push_error(label + " contains a mesh with no surfaces: " + str(mesh_instance.get_path()))
			return false
		if mesh_instance.visible:
			visible_mesh_count += 1
		for surface_index in range(mesh_instance.mesh.get_surface_count()):
			var arrays: Array = mesh_instance.mesh.surface_get_arrays(surface_index)
			if arrays.size() <= Mesh.ARRAY_TEX_UV:
				push_error(label + " surface is missing vertex or UV arrays")
				return false
			if typeof(arrays[Mesh.ARRAY_VERTEX]) != TYPE_PACKED_VECTOR3_ARRAY:
				push_error(label + " vertex array has an unexpected type")
				return false
			if typeof(arrays[Mesh.ARRAY_TEX_UV]) != TYPE_PACKED_VECTOR2_ARRAY:
				push_error(label + " UV array has an unexpected type")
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
				if indices.size() % 3 != 0:
					push_error(label + " surface has an incomplete triangle index buffer")
					return false
				triangle_count += int(indices.size() / 3)
			else:
				if vertices.size() % 3 != 0:
					push_error(label + " non-indexed surface is not a triangle list")
					return false
				triangle_count += int(vertices.size() / 3)
			surface_count += 1
	if visible_mesh_count == 0 or surface_count == 0 or triangle_count == 0:
		push_error(label + " has no visible, renderable imported geometry")
		return false
	print("%s geometry: %d meshes, %d surfaces, %d triangles" % [
		label,
		meshes.size(),
		surface_count,
		triangle_count
	])
	return true


func _subtree_world_bounds(root: Node) -> AABB:
	if root == null:
		return AABB()
	var meshes := _mesh_instances(root)
	var has_bounds := false
	var combined := AABB()
	for mesh_instance in meshes:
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


func _collision_world_bounds(collision: CollisionShape3D) -> AABB:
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


func _bounds_center(bounds: AABB) -> Vector3:
	return bounds.position + bounds.size * 0.5


func _check_horizontal_footprint(label: String, model_root: Node3D, collision: CollisionShape3D) -> bool:
	var visual_bounds := _subtree_world_bounds(model_root)
	var collision_bounds := _collision_world_bounds(collision)
	if visual_bounds == AABB() or collision_bounds == AABB():
		push_error(label + " visual or collider has no measurable world-space bounds")
		return false
	if not visual_bounds.intersects(collision_bounds):
		push_error(label + " visual model does not overlap its collision footprint")
		return false
	return true


func _valid_interaction(path: String, expected_group: String) -> Area3D:
	var area := _test_world.get_node_or_null(path) as Area3D
	if area == null:
		push_error("Interaction area is missing: " + path)
		return null
	if not area.input_ray_pickable or not area.monitoring or not area.is_in_group(expected_group):
		push_error("Interaction area is not active, ray-pickable, or registered: " + path)
		return null
	var collision := area.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if collision == null or collision.shape == null or collision.disabled:
		push_error("Interaction collision shape is missing or disabled: " + path)
		return null
	return area


func _legacy_meshes_hidden(parent: Node, excluded_subtree: Node, label: String) -> bool:
	for child in parent.get_children():
		if child == excluded_subtree:
			continue
		if child is MeshInstance3D and (child as MeshInstance3D).visible:
			push_error(label + " legacy visual remains visible: " + str(child.get_path()))
			return false
	return true


func _run_imported_bedroom_furniture_smoke_test() -> void:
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

	var room_environment := world.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if room_environment == null or room_environment.environment == null:
		_fail("Room environment is missing for lighting validation")
		return
	var wall_mesh := world.get_node_or_null("Room/LeftWall/Mesh") as MeshInstance3D
	var wood_mesh := world.get_node_or_null("BedroomFurniture/Desk/Top") as MeshInstance3D
	var fabric_mesh := world.get_node_or_null("BedroomFurniture/Bed/Mattress") as MeshInstance3D
	var wall_material := wall_mesh.material_override as StandardMaterial3D if wall_mesh != null else null
	var wood_material := wood_mesh.material_override as StandardMaterial3D if wood_mesh != null else null
	var fabric_material := fabric_mesh.material_override as StandardMaterial3D if fabric_mesh != null else null
	if wall_material == null or wood_material == null or fabric_material == null:
		_fail("Bedroom wall, desk and bed materials are missing")
		return
	if world.get_node_or_null("Room/CeilingLightHousing") != null or world.get_node_or_null("Room/CeilingLightDiffuser") != null:
		_fail("Floating ceiling puck visuals must not be present")
		return
	if world.get_node_or_null("BedroomFurniture/WallPicture") != null:
		_fail("Floating wall picture must be removed from the room")
		return
	if world.get_node_or_null("BedroomFurniture/DeskPlantPot") != null or world.get_node_or_null("BedroomFurniture/DeskPlantLeaves") != null:
		_fail("Decorative cactus/plant must be removed from the room")
		return

	# The old moon/sphere prop must actually be removed, not merely logged or hidden.
	for window_path in ["BedroomFurniture/Window", "BedroomFurniture/Curtains"]:
		var window_assembly := world.get_node_or_null(window_path) as Node3D
		if window_assembly == null:
			_fail("Window assembly is missing: " + window_path)
			return
		for candidate in window_assembly.find_children("*", "Node3D", true, false):
			if str(candidate.name).to_lower().contains("moon"):
				_fail("Obsolete moon node remains in " + window_path + ": " + str(candidate.name))
				return
		for candidate in window_assembly.find_children("*", "MeshInstance3D", true, false):
			var mesh_candidate := candidate as MeshInstance3D
			if mesh_candidate != null and mesh_candidate.mesh is SphereMesh:
				_fail("Obsolete sphere visual remains in " + window_path + ": " + str(mesh_candidate.name))
				return

	var window_root := world.get_node_or_null("BedroomFurniture/Window") as Node3D
	var window_glass := world.get_node_or_null("BedroomFurniture/Window/Glass") as MeshInstance3D
	var legacy_window_frame := world.get_node_or_null("BedroomFurniture/Window/Frame") as MeshInstance3D
	var imported_window_frame := world.get_node_or_null("BedroomFurniture/Window/ImportedWindowFrameFit") as Node3D
	if window_root == null or window_glass == null or not window_glass.visible or legacy_window_frame == null:
		_fail("Window pane or legacy frame fallback is missing/hidden")
		return
	if imported_window_frame != null:
		var imported_frame_visible := false
		for frame_mesh in _mesh_instances(imported_window_frame):
			if frame_mesh.visible:
				imported_frame_visible = true
				break
		if not imported_frame_visible or legacy_window_frame.visible:
			_fail("Imported window frame must remain visible while the legacy frame is hidden")
			return
	elif not legacy_window_frame.visible:
		_fail("Legacy window frame must remain visible when imported frame is unavailable")
		return

	# The uploaded curtain GLB must be the active visual, not an unused asset path.
	var curtains_root := world.get_node_or_null("BedroomFurniture/Curtains") as Node3D
	var imported_curtains := world.get_node_or_null("BedroomFurniture/Curtains/ImportedCurtainsFit") as Node3D
	if curtains_root == null or not ResourceLoader.exists("res://assets/furniture/window_curtains_optimized.glb"):
		_fail("Committed optimized curtain GLB or original curtain assembly is missing")
		return
	if imported_curtains == null:
		_fail("Optimized curtain GLB exists but was not instantiated and fitted to the window")
		return
	var imported_curtain_visible := false
	for curtain_mesh in _mesh_instances(imported_curtains):
		if curtain_mesh.visible and curtain_mesh.mesh != null:
			imported_curtain_visible = true
			break
	if not imported_curtain_visible:
		_fail("Imported curtain model has no visible mesh geometry")
		return
	for legacy_panel_name in [
		"LeftCurtain", "RightCurtain",
		"LeftCurtainPleatA", "LeftCurtainPleatB",
		"RightCurtainPleatA", "RightCurtainPleatB",
		"LeftCurtainHem", "RightCurtainHem"
	]:
		var legacy_panel := curtains_root.get_node_or_null(legacy_panel_name) as MeshInstance3D
		if legacy_panel != null and legacy_panel.visible:
			_fail("Legacy curtain panel remains visible beside the imported model: " + legacy_panel_name)
			return

	# The window interaction volume must stay on the room side of the wall
	# and remain centred on the measured opening after the imported frame fit.
	var window_area := _valid_interaction("BedroomFurniture/WindowInteraction", "window_interaction")
	var rear_wall_collision := world.get_node_or_null("Room/LeftWall/Collision") as CollisionShape3D
	var front_wall_collision := world.get_node_or_null("Room/LeftWallFront/Collision") as CollisionShape3D
	var sill_collision := world.get_node_or_null("Room/LeftWallSill/Collision") as CollisionShape3D
	var header_collision := world.get_node_or_null("Room/LeftWallHeader/Collision") as CollisionShape3D
	if window_area == null or rear_wall_collision == null or front_wall_collision == null or sill_collision == null or header_collision == null:
		_fail("Window interaction or one of the four aperture collision solids is missing")
		return
	var rear_shape := rear_wall_collision.shape as BoxShape3D
	var front_shape := front_wall_collision.shape as BoxShape3D
	var sill_shape := sill_collision.shape as BoxShape3D
	var header_shape := header_collision.shape as BoxShape3D
	if rear_shape == null or front_shape == null or sill_shape == null or header_shape == null:
		_fail("Window aperture collision solids must remain box shapes")
		return
	var opening_near_z := rear_wall_collision.global_position.z + rear_shape.size.z * absf(rear_wall_collision.global_transform.basis.get_scale().z) * 0.5
	var opening_far_z := front_wall_collision.global_position.z - front_shape.size.z * absf(front_wall_collision.global_transform.basis.get_scale().z) * 0.5
	var opening_bottom_y := sill_collision.global_position.y + sill_shape.size.y * absf(sill_collision.global_transform.basis.get_scale().y) * 0.5
	var opening_top_y := header_collision.global_position.y - header_shape.size.y * absf(header_collision.global_transform.basis.get_scale().y) * 0.5
	var wall_inner_face_x := rear_wall_collision.global_position.x + rear_shape.size.x * absf(rear_wall_collision.global_transform.basis.get_scale().x) * 0.5
	if (
		window_area.global_position.x <= wall_inner_face_x
		or absf(window_area.global_position.y - (opening_bottom_y + opening_top_y) * 0.5) > 0.02
		or absf(window_area.global_position.z - (opening_near_z + opening_far_z) * 0.5) > 0.02
	):
		_fail("Window interaction volume is buried in the wall or misaligned with the aperture")
		return
	var curtain_world_bounds := _subtree_world_bounds(imported_curtains)
	if curtain_world_bounds == AABB() or curtain_world_bounds.position.x <= wall_inner_face_x + 0.015:
		_fail("Imported curtain fabric still intersects or hides behind the grey wall")
		return

	var curtain_animation_root := world.get("curtain_animation_target") as Node3D
	if curtain_animation_root == null:
		_fail("Curtain cloth animation target was not initialized")
		return
	var curtain_closed_y := curtain_animation_root.position.y
	world.call("_toggle_window_curtains")
	await create_timer(1.05).timeout
	if curtain_animation_root.position.y <= curtain_closed_y + 0.5:
		_fail("Curtain raise interaction did not move the cloth above the window")
		return
	world.call("_toggle_window_curtains")
	await create_timer(1.05).timeout
	if absf(curtain_animation_root.position.y - curtain_closed_y) > 0.01:
		_fail("Curtain lower interaction did not restore its closed position")
		return

	for detail_name in ["WindowSillDetail", "WindowInnerHeaderTrim", "WindowInnerLeftTrim", "WindowInnerRightTrim"]:
		var aperture_detail := window_root.get_node_or_null(detail_name) as MeshInstance3D
		if aperture_detail != null and not aperture_detail.visible:
			_fail("Window aperture finishing detail was hidden: " + detail_name)
			return

	# Bed: imported linen/wood visuals replace the old meshes, never the player collider.
	var bed := world.get_node_or_null("BedroomFurniture/Bed") as StaticBody3D
	var bed_model := world.get_node_or_null("BedroomFurniture/Bed/OptimizedBedModel") as Node3D
	var bed_collision := world.get_node_or_null("BedroomFurniture/Bed/CollisionShape3D") as CollisionShape3D
	if bed == null or bed_model == null or bed_collision == null or not (bed_collision.shape is BoxShape3D):
		_fail("Imported bed, original StaticBody3D, or BoxShape3D collider is missing")
		return
	if not _validate_imported_geometry(bed_model, "Bed"):
		_fail("Imported bed geometry/UV/material validation failed")
		return
	if not _legacy_meshes_hidden(bed, bed_model, "Bed"):
		_fail("Procedural bed meshes were not fully hidden")
		return
	var bed_area := _valid_interaction("BedroomFurniture/BedInteraction", "bed_interaction")
	if bed_area == null:
		_fail("Original bed interaction area was lost")
		return
	if not _check_horizontal_footprint("Bed", bed_model, bed_collision):
		_fail("Imported bed no longer aligns with the original collision footprint")
		return

	# Nightstand: the imported cabinet must remain centred on the adjusted solid collider.
	var nightstand := world.get_node_or_null("BedroomFurniture/OptimizedNightstandModel") as Node3D
	var nightstand_body := world.get_node_or_null("BedroomFurniture/BedsideTableCollision") as StaticBody3D
	var nightstand_collision := world.get_node_or_null("BedroomFurniture/BedsideTableCollision/CollisionShape3D") as CollisionShape3D
	if nightstand == null or nightstand_body == null or nightstand_collision == null:
		_fail("Imported bedside cabinet or its original collision body is missing")
		return
	if not _validate_imported_geometry(nightstand, "Nightstand"):
		_fail("Imported bedside cabinet geometry/UV/material validation failed")
		return
	var nightstand_area := _valid_interaction("BedroomFurniture/NightstandInteraction", "nightstand_interaction")
	if nightstand_area == null:
		_fail("Original nightstand interaction area was lost")
		return
	if not _check_horizontal_footprint("Nightstand", nightstand, nightstand_collision):
		_fail("Imported nightstand no longer aligns with the original collision footprint")
		return
	for legacy_name in ["BedsideTable", "BedsideTableTopDetail"]:
		var legacy_visual := world.get_node_or_null("BedroomFurniture/" + legacy_name) as MeshInstance3D
		if legacy_visual != null and legacy_visual.visible:
			_fail("Legacy bedside table visual remains visible: " + legacy_name)
			return

	# Desk/chair: verify the combined model is attached to the original desk while
	# the independent chair seat/back/leg collision shapes remain available.
	var desk := world.get_node_or_null("BedroomFurniture/Desk") as StaticBody3D
	var desk_model := world.get_node_or_null("BedroomFurniture/Desk/ImportedDeskChairSet") as Node3D
	var desk_collision := world.get_node_or_null("BedroomFurniture/Desk/CollisionShape3D") as CollisionShape3D
	var chair := world.get_node_or_null("BedroomFurniture/DeskChair") as StaticBody3D
	if desk == null or desk_model == null or desk_collision == null or desk_collision.shape == null or desk_collision.disabled or chair == null:
		_fail("Imported desk/chair model or original desk/chair physics nodes are missing or disabled")
		return
	if desk_model.get_parent() != desk:
		_fail("Combined desk/chair model is not attached beneath the original desk node")
		return
	if not _validate_imported_geometry(desk_model, "Desk and chair"):
		_fail("Imported desk/chair geometry/UV/material validation failed")
		return
	for collision_path in [
		"SeatCollision",
		"BackCollision",
		"LegFrontLeftCollision",
		"LegFrontRightCollision",
		"LegRearLeftCollision",
		"LegRearRightCollision"
	]:
		var chair_collision := chair.get_node_or_null(collision_path) as CollisionShape3D
		if chair_collision == null or chair_collision.shape == null or chair_collision.disabled:
			_fail("Original chair collision is missing or disabled: " + collision_path)
			return
	var seat_collision := chair.get_node_or_null("SeatCollision") as CollisionShape3D
	if seat_collision == null or seat_collision.shape == null or seat_collision.disabled:
		_fail("Chair seat collision is missing or disabled")
		return
	var seat_marker := chair.get_node_or_null("Seat") as MeshInstance3D
	if seat_marker != null and seat_marker.visible:
		_fail("Legacy chair seat marker must remain hidden beside the imported cushion")
		return
	if not _legacy_meshes_hidden(desk, desk_model, "Desk") or not _legacy_meshes_hidden(chair, desk_model, "Chair"):
		_fail("One or more legacy desk/chair meshes remain visible")
		return
	if _valid_interaction("BedroomFurniture/DeskInteraction", "desk_interaction") == null:
		_fail("Original desk interaction area was lost")
		return
	if _valid_interaction("BedroomFurniture/Desk/ComputerInteraction", "computer_interaction") == null:
		_fail("Original computer interaction area was lost")
		return
	var imported_computer := world.get_node_or_null("BedroomFurniture/Desk/ImportedVintageComputerSet") as Node3D
	if imported_computer == null or not imported_computer.scale.is_equal_approx(Vector3(1.30, 1.30, 1.30)):
		_fail("Optimized CRT computer must load at the larger proportional 1.30 scale")
		return

	# Bedside lamp: imported PBR materials must support the same animated switch
	# while the original OmniLight3D and LampInteraction remain active.
	var lamp_model := world.get_node_or_null("BedroomFurniture/ImportedBedsideLampModel") as Node3D
	var lamp_light := world.get_node_or_null("BedsideLampLight") as OmniLight3D
	if lamp_model == null or lamp_light == null:
		_fail("Imported bedside lamp or original OmniLight3D is missing")
		return
	if not _validate_imported_geometry(lamp_model, "Bedside lamp"):
		_fail("Imported bedside lamp geometry/UV/material validation failed")
		return
	var imported_lamp_material := world.get("imported_lamp_material") as BaseMaterial3D
	var lamp_bulb := world.get_node_or_null("BedsideLampBulbGlow") as MeshInstance3D
	if imported_lamp_material == null or lamp_bulb == null or lamp_bulb.material_override != imported_lamp_material or not imported_lamp_material.emission_enabled:
		_fail("Imported bedside lamp is missing its separate switchable bulb glow")
		return
	for lamp_mesh_node in lamp_model.find_children("*", "MeshInstance3D", true, false):
		var lamp_mesh := lamp_mesh_node as MeshInstance3D
		if lamp_mesh == null or lamp_mesh.mesh == null:
			continue
		for surface_index in range(lamp_mesh.mesh.get_surface_count()):
			var material := lamp_mesh.get_active_material(surface_index) as BaseMaterial3D
			if material != null and material.emission_enabled:
				_fail("Imported lamp casing or shade must not glow across its entire surface")
				return
	for legacy_name in ["LampBase", "LampStem", "LampShade"]:
		var legacy_lamp_part := world.get_node_or_null("BedroomFurniture/" + legacy_name) as MeshInstance3D
		if legacy_lamp_part != null and legacy_lamp_part.visible:
			_fail("Legacy bedside lamp mesh remains visible: " + legacy_name)
			return
	if _valid_interaction("BedroomFurniture/LampInteraction", "lamp_interaction") == null:
		_fail("Original lamp interaction area was lost")
		return
	if not bool(world.get("bedside_lamp_is_on")) or lamp_light.light_energy <= 0.0 or imported_lamp_material.emission_energy_multiplier <= 0.0:
		_fail("Bedside lamp did not start in its powered-on state")
		return

	world.call("_toggle_bedside_lamp")
	var lamp_off_tween := world.get("lamp_tween") as Tween
	if lamp_off_tween == null:
		_fail("Bedside lamp switch-off did not create an animation tween")
		return
	await lamp_off_tween.finished
	if bool(world.get("bedside_lamp_is_on")) or lamp_light.light_energy > 0.0 or imported_lamp_material.emission_energy_multiplier > 0.0:
		_fail("Imported bedside lamp did not switch fully off with its OmniLight3D")
		return
	world.call("_toggle_bedside_lamp")
	var lamp_on_tween := world.get("lamp_tween") as Tween
	if lamp_on_tween == null:
		_fail("Bedside lamp switch-on did not create an animation tween")
		return
	await lamp_on_tween.finished
	if not bool(world.get("bedside_lamp_is_on")) or lamp_light.light_energy <= 0.0 or imported_lamp_material.emission_energy_multiplier <= 0.0:
		_fail("Imported bedside lamp did not restore its warm emission and light energy")
		return

	# Every legacy procedural book must stay hidden; the optimized book GLB is committed.
	var bookshelf_body := world.get_node_or_null("BedroomFurniture/Bookshelf") as StaticBody3D
	if bookshelf_body == null:
		_fail("Original bookshelf body is missing")
		return
	for legacy_book_node in bookshelf_body.find_children("*", "MeshInstance3D", true, false):
		var legacy_book := legacy_book_node as MeshInstance3D
		if legacy_book != null:
			var legacy_name := str(legacy_book.name)
			if (legacy_name.begins_with("Book") or legacy_name.begins_with("LowerBook") or legacy_name.begins_with("UpperBook")) and legacy_book.visible:
				_fail("Procedural book placeholder remains visible instead of the supplied book GLB: " + legacy_name)
				return
	var standalone_decor_book := world.get_node_or_null("BedroomFurniture/BookshelfDecorBook") as MeshInstance3D
	if standalone_decor_book != null and standalone_decor_book.visible:
		_fail("Standalone procedural bookshelf decor book must be hidden")
		return
	if not ResourceLoader.exists("res://assets/furniture/bookshelf_optimized_mobile.glb"):
		_fail("Committed optimized bookshelf GLB is missing from the private project")
		return
	var imported_shelf := bookshelf_body.get_node_or_null("OptimizedBookshelfModel") as Node3D
	if imported_shelf == null:
		_fail("Bookshelf GLB exists but was not instantiated under the original StaticBody3D")
		return
	if not _validate_imported_geometry(imported_shelf, "Bookshelf"):
		_fail("Optimized bookshelf geometry/UV/material validation failed")
		return
	var shelf_collision := bookshelf_body.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shelf_collision == null or not (shelf_collision.shape is BoxShape3D):
		_fail("Optimized bookshelf replaced or lost the original collision body")
		return
	var fitted_shelf_size := (shelf_collision.shape as BoxShape3D).size
	if fitted_shelf_size.x <= 0.0 or fitted_shelf_size.y <= 0.0 or fitted_shelf_size.z <= 0.0:
		_fail("Optimized bookshelf collider has no usable volume")
		return
	for legacy_name in ["Carcass", "Shelf1", "Shelf2", "Shelf3", "Books"]:
		var legacy_visual := bookshelf_body.get_node_or_null(legacy_name)
		if legacy_visual is MeshInstance3D and (legacy_visual as MeshInstance3D).visible:
			_fail("Procedural bookshelf visual remains visible beside the imported model: " + legacy_name)
			return
	print("Optimized bookshelf smoke passed: imported geometry and original collision retained.")

	if not ResourceLoader.exists("res://assets/furniture/antique_book_stack_mobile_optimized.glb"):
		_fail("Committed optimized four-book GLB is missing")
		return
	if ResourceLoader.exists("res://assets/furniture/antique_book_stack_mobile_optimized.glb"):
		var book_stack := world.get_node_or_null("BedroomFurniture/Bookshelf/ImportedBookStack") as Node3D
		var bookshelf := world.get_node_or_null("BedroomFurniture/Bookshelf") as StaticBody3D
		if book_stack == null or bookshelf == null or book_stack.get_parent() != bookshelf:
			_fail("Imported antique book stack was not fitted to the original bookshelf")
			return
		if not _validate_imported_geometry(book_stack, "Antique book stack"):
			_fail("Imported antique book stack geometry/UV/material validation failed")
			return
		for hidden_name in ["LowerBookA", "LowerBookB", "LowerBookC"]:
			var old_book := bookshelf.get_node_or_null(hidden_name) as MeshInstance3D
			if old_book != null and old_book.visible:
				_fail("Procedural lower-row placeholder remains visible beside the imported book stack")
				return
	else:
		_fail("Committed optimized book stack failed to instantiate")
		return

	# Audio playback and source slicing are covered once by imported_furniture_smoke and audio_footstep_smoke.

	# Interaction targeting is exercised through player-facing gameplay tests, not implementation-specific collider measurements.
	var wardrobe := world.get_node_or_null("BedroomFurniture/Wardrobe") as StaticBody3D
	var left_pivot := world.get_node_or_null("BedroomFurniture/Wardrobe/WardrobeLeftDoorPivot") as Node3D
	var right_pivot := world.get_node_or_null("BedroomFurniture/Wardrobe/WardrobeRightDoorPivot") as Node3D
	var left_door := world.get_node_or_null("BedroomFurniture/Wardrobe/WardrobeLeftDoorPivot/WardrobeDoorLeft") as MeshInstance3D
	var right_door := world.get_node_or_null("BedroomFurniture/Wardrobe/WardrobeRightDoorPivot/WardrobeDoorRight") as MeshInstance3D
	var left_rail := world.get_node_or_null("BedroomFurniture/Wardrobe/WardrobeLeftDoorPivot/WardrobePanelRailLeft") as MeshInstance3D
	var right_rail := world.get_node_or_null("BedroomFurniture/Wardrobe/WardrobeRightDoorPivot/WardrobePanelRailRight") as MeshInstance3D
	if wardrobe == null or left_pivot == null or right_pivot == null or left_door == null or right_door == null:
		_fail("Wardrobe independent door pivots or door leaves are missing")
		return
	if left_rail == null or right_rail == null:
		_fail("Wardrobe decorative door rails are not attached to their moving leaves")
		return
	world.call("_set_wardrobe_visual_state", false, false)
	world.set("wardrobe_is_open", false)
	world.call("_toggle_wardrobe_interaction", false)
	await create_timer(1.05).timeout
	if absf(left_pivot.rotation_degrees.y + 118.0) > 1.0 or absf(right_pivot.rotation_degrees.y - 118.0) > 1.0:
		_fail("Wardrobe open interaction did not animate both door pivots")
		return
	world.call("_toggle_wardrobe_interaction", false)
	await create_timer(1.05).timeout
	if absf(left_pivot.rotation_degrees.y) > 0.5 or absf(right_pivot.rotation_degrees.y) > 0.5:
		_fail("Wardrobe close interaction did not return both door pivots to closed")
		return
	print("Imported bedroom furniture smoke test passed: bed, nightstand, desk/chair, lamp, bookshelf and book-stack models, materials, collisions and interactions.")
	world.queue_free()
	await process_frame
	# Run a second startup with the mobile budget forced on. The supplied combined
	# desk/chair GLB is intentionally admitted under its dedicated 420k ceiling,
	# while the optimized mirror remains under its separate 200k ceiling.
	var mobile_world := packed_scene.instantiate() as Node3D
	if mobile_world == null:
		_fail("Unable to instantiate the mobile-budget validation world")
		return
	mobile_world.set("force_mobile_asset_budget_for_tests", true)
	_test_world = mobile_world
	get_root().add_child(mobile_world)
	await process_frame

	var mobile_desk := mobile_world.get_node_or_null("BedroomFurniture/Desk") as StaticBody3D
	var mobile_desk_top := mobile_world.get_node_or_null("BedroomFurniture/Desk/Top") as MeshInstance3D
	var mobile_chair := mobile_world.get_node_or_null("BedroomFurniture/DeskChair") as StaticBody3D
	var mobile_chair_seat := mobile_world.get_node_or_null("BedroomFurniture/DeskChair/Seat") as MeshInstance3D
	var mobile_imported_desk := mobile_world.get_node_or_null("BedroomFurniture/Desk/ImportedDeskChairSet") as Node3D
	if mobile_desk == null or mobile_desk_top == null or mobile_desk_top.visible or mobile_imported_desk == null:
		_fail("Mobile budget did not load the supplied optimized desk/chair GLB or hide the old tabletop")
		return
	if not _validate_imported_geometry(mobile_imported_desk, "Mobile optimized desk/chair"):
		_fail("Mobile optimized desk/chair geometry/UV/material validation failed")
		return
	if mobile_chair == null or mobile_chair_seat == null or mobile_chair_seat.visible:
		_fail("Mobile optimized desk/chair did not hide the old chair seat marker")
		return
	var mobile_desk_collision := mobile_desk.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if mobile_desk_collision == null or mobile_desk_collision.shape == null or mobile_desk_collision.disabled:
		_fail("Mobile optimized desk lost its original tabletop collision")
		return
	for collision_path in ["SeatCollision", "BackCollision", "LegFrontLeftCollision", "LegFrontRightCollision", "LegRearLeftCollision", "LegRearRightCollision"]:
		var mobile_chair_collision := mobile_chair.get_node_or_null(collision_path) as CollisionShape3D
		if mobile_chair_collision == null or mobile_chair_collision.shape == null or mobile_chair_collision.disabled:
			_fail("Mobile optimized chair lost an original collision: " + collision_path)
			return
	if _valid_interaction_from_world(mobile_world, "BedroomFurniture/DeskInteraction", "desk_interaction") == null:
		_fail("Mobile optimized desk lost its original interaction area")
		return
	var mobile_mirror_root := mobile_world.get_node_or_null("BedroomFurniture/FullLengthMirror") as Node3D
	var mobile_mirror_fit := mobile_world.get_node_or_null("BedroomFurniture/FullLengthMirror/OptimizedMirrorFit") as Node3D
	var mobile_legacy_mirror_frame := mobile_world.get_node_or_null("BedroomFurniture/FullLengthMirror/Frame") as MeshInstance3D
	var mobile_legacy_mirror_glass := mobile_world.get_node_or_null("BedroomFurniture/FullLengthMirror/Glass") as MeshInstance3D
	if mobile_mirror_root == null or mobile_mirror_fit == null:
		_fail("Mobile budget did not load the optimized ornate mirror GLB within its dedicated 200k triangle budget")
		return
	var mobile_imported_mirror := mobile_mirror_fit.find_child("OptimizedFullLengthMirrorModel", true, false) as Node3D
	var mobile_mirror_frame := mobile_imported_mirror.find_child("OrnateFrame", true, false) as MeshInstance3D if mobile_imported_mirror != null else null
	var mobile_mirror_glass := mobile_imported_mirror.find_child("MirrorGlassSurface", true, false) as MeshInstance3D if mobile_imported_mirror != null else null
	if mobile_mirror_glass == null or mobile_mirror_glass.mesh == null:
		mobile_mirror_glass = mobile_imported_mirror.find_child("GeneratedMirrorGlassSurface", true, false) as MeshInstance3D if mobile_imported_mirror != null else null
	if mobile_imported_mirror == null or mobile_mirror_frame == null or mobile_mirror_frame.mesh == null or not mobile_mirror_frame.visible:
		_fail("Mobile optimized mirror frame is missing or not renderable")
		return
	if mobile_mirror_glass == null or mobile_mirror_glass.mesh == null or not mobile_mirror_glass.visible:
		_fail("Mobile optimized mirror has no separate imported or generated glass pane")
		return
	if not _validate_imported_geometry(mobile_mirror_frame, "Mobile optimized mirror frame"):
		_fail("Mobile optimized mirror frame geometry/UV/material validation failed")
		return
	var mobile_mirror_material := mobile_mirror_glass.material_override as StandardMaterial3D
	if mobile_mirror_material == null or mobile_mirror_material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or mobile_mirror_glass.layers != 2 or mobile_mirror_glass.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		_fail("Mobile optimized mirror pane lost its opaque reflective material or reflection-probe layer")
		return
	if (mobile_legacy_mirror_frame != null and mobile_legacy_mirror_frame.visible) or (mobile_legacy_mirror_glass != null and mobile_legacy_mirror_glass.visible):
		_fail("Legacy procedural mirror frame/glass remains visible behind the optimized mobile mirror")
		return
	if _valid_interaction_from_world(mobile_world, "BedroomFurniture/MirrorInteraction", "mirror_interaction") == null:
		_fail("Mobile optimized mirror lost its original interaction area")
		return

	print("Mobile furniture smoke passed: optimized mobile desk/chair and optimized ornate mirror with reflective pane.")
	mobile_world.queue_free()
	await process_frame
	quit(0)


func _valid_interaction_from_world(world: Node3D, path: String, expected_group: String) -> Area3D:
	var area := world.get_node_or_null(path) as Area3D
	if area == null:
		push_error("Mobile fallback interaction area is missing: " + path)
		return null
	if not area.input_ray_pickable or not area.monitoring or not area.is_in_group(expected_group):
		push_error("Mobile fallback interaction area is inactive or unregistered: " + path)
		return null
	var collision := area.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if collision == null or collision.shape == null or collision.disabled:
		push_error("Mobile fallback interaction collision is missing or disabled: " + path)
		return null
	return area

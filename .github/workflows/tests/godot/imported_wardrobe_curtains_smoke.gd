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

	# Wardrobe: the imported visual must replace only the old meshes.
	var wardrobe := world.get_node_or_null("BedroomFurniture/Wardrobe") as StaticBody3D
	var wardrobe_model := world.get_node_or_null("BedroomFurniture/Wardrobe/OptimizedWardrobeModel") as Node3D
	var wardrobe_collision := world.get_node_or_null("BedroomFurniture/Wardrobe/CollisionShape3D") as CollisionShape3D
	var wardrobe_area := world.get_node_or_null("BedroomFurniture/WardrobeInteraction") as Area3D
	if wardrobe == null or wardrobe_model == null:
		_fail("Optimized wardrobe was not instantiated under the original StaticBody3D")
		return
	if not _has_valid_imported_geometry(wardrobe_model, "Wardrobe"):
		_fail("Optimized wardrobe geometry/UV/material validation failed")
		return
	if not _legacy_meshes_hidden_except(wardrobe, wardrobe_model):
		_fail("One or more old procedural wardrobe meshes remain visible beside the imported model")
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

	# Inspect the merged GLB geometry before splitting its moving front panels.
	var wardrobe_mesh_node: MeshInstance3D = null
	var wardrobe_mesh_candidates := wardrobe_model.find_children("*", "MeshInstance3D", true, false)
	if not wardrobe_mesh_candidates.is_empty():
		wardrobe_mesh_node = wardrobe_mesh_candidates[0] as MeshInstance3D
	if wardrobe_mesh_node != null and wardrobe_mesh_node.mesh is ArrayMesh:
		var source_mesh := wardrobe_mesh_node.mesh as ArrayMesh
		var source_arrays: Array = source_mesh.surface_get_arrays(0)
		var source_vertices: PackedVector3Array = source_arrays[Mesh.ARRAY_VERTEX]
		var source_normals: PackedVector3Array = source_arrays[Mesh.ARRAY_NORMAL]
		var source_indices: PackedInt32Array = source_arrays[Mesh.ARRAY_INDEX]
		var source_bounds := source_mesh.get_aabb()
		var z_bin_counts := PackedInt32Array()
		z_bin_counts.resize(12)
		var front_y_bin_stats: Array[Dictionary] = []
		for bin_index in range(12):
			front_y_bin_stats.append({
				"triangles": 0,
				"x_min": INF,
				"x_max": -INF,
				"z_min": INF,
				"z_max": -INF
			})
		var front_face_count := 0
		var front_x_min := INF
		var front_x_max := -INF
		var front_y_min := INF
		var front_y_max := -INF
		for index_offset in range(0, source_indices.size(), 3):
			var i0 := source_indices[index_offset]
			var i1 := source_indices[index_offset + 1]
			var i2 := source_indices[index_offset + 2]
			var centre := (source_vertices[i0] + source_vertices[i1] + source_vertices[i2]) / 3.0
			var z_bin := clampi(int(floor(inverse_lerp(source_bounds.position.z, source_bounds.end.z, centre.z) * 12.0)), 0, 11)
			z_bin_counts[z_bin] += 1
			var average_normal := (source_normals[i0] + source_normals[i1] + source_normals[i2]).normalized()
			if average_normal.z > 0.60:
				front_face_count += 1
				front_x_min = minf(front_x_min, centre.x)
				front_x_max = maxf(front_x_max, centre.x)
				front_y_min = minf(front_y_min, centre.y)
				front_y_max = maxf(front_y_max, centre.y)
				var y_bin := clampi(int(floor(inverse_lerp(source_bounds.position.y, source_bounds.end.y, centre.y) * 12.0)), 0, 11)
				var y_stats: Dictionary = front_y_bin_stats[y_bin]
				y_stats["triangles"] = int(y_stats["triangles"]) + 1
				y_stats["x_min"] = minf(float(y_stats["x_min"]), centre.x)
				y_stats["x_max"] = maxf(float(y_stats["x_max"]), centre.x)
				y_stats["z_min"] = minf(float(y_stats["z_min"]), centre.z)
				y_stats["z_max"] = maxf(float(y_stats["z_max"]), centre.z)
				front_y_bin_stats[y_bin] = y_stats
		print("WARDROBE_DIAG bounds=", source_bounds, " vertices=", source_vertices.size(), " triangles=", source_indices.size() / 3)
		print("WARDROBE_DIAG front_faces=", front_face_count, " front_xy_bounds=", Vector4(front_x_min, front_x_max, front_y_min, front_y_max), " z_bins=", z_bin_counts)
		for y_bin in range(front_y_bin_stats.size()):
			print("WARDROBE_DIAG_Y bin=", y_bin, " stats=", front_y_bin_stats[y_bin])

	# Exercise the existing inspection toggle to ensure the model replacement did
	# not break the current wardrobe interaction flow.
	world.set("wardrobe_is_open", false)
	world.call("_toggle_wardrobe_interaction")
	if not bool(world.get("wardrobe_is_open")):
		_fail("Wardrobe interaction did not enter its open state")
		return
	var subtitle_panel := world.get("subtitle_panel") as PanelContainer
	var subtitle_body := world.get("subtitle_body") as Label
	if subtitle_panel == null or not subtitle_panel.visible or subtitle_body == null or not subtitle_body.text.contains("柜门打开了"):
		_fail("Wardrobe inspection did not display its bottom subtitle")
		return
	world.call("_toggle_wardrobe_interaction")
	if bool(world.get("wardrobe_is_open")):
		_fail("Wardrobe interaction did not return to its closed state")
		return
	if not subtitle_body.text.contains("柜门"):
		_fail("Wardrobe close feedback did not update the bottom subtitle")
		return

	# The imported GLB contains a complete wooden window and its two curtains.
	# Verify that only the scenery and glass remain from the old window assembly.
	var curtains := world.get_node_or_null("BedroomFurniture/Curtains") as Node3D
	var curtains_model := world.get_node_or_null("BedroomFurniture/Curtains/OptimizedWindowCurtainsModel") as Node3D
	var window_root := world.get_node_or_null("BedroomFurniture/Window") as Node3D
	var window_glass := world.get_node_or_null("BedroomFurniture/Window/Glass") as MeshInstance3D
	var night_view := world.get_node_or_null("BedroomFurniture/Window/DistantNightView") as Node3D
	var window_area := world.get_node_or_null("BedroomFurniture/WindowInteraction") as Area3D
	if night_view == null:
		_fail("Original distant night view is missing")
		return
	var moon := night_view.get_node_or_null("Moon") as MeshInstance3D
	if moon != null:
		_fail("The moon-like white sphere must be removed from the distant night view")
		return
	print("Window/curtain smoke: wardrobe checks completed; moon sphere removed and night scenery retained.")
	if curtains == null or curtains_model == null or window_root == null:
		_fail("Optimized window assembly was not instantiated under the existing window/curtain nodes")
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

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


func _contains_moon_like_geometry(root: Node) -> bool:
	if root == null:
		return false
	for candidate in root.find_children("*", "Node3D", true, false):
		var candidate_name := str(candidate.name).to_lower()
		if candidate_name.contains("moon") or candidate_name.contains("sphere"):
			return true
	for mesh_node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance != null and mesh_instance.mesh is SphereMesh:
			return true
	if not root.find_children("*", "CSGSphere3D", true, false).is_empty():
		return true
	return false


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

	# Diagnostic only: map the combined GLB triangle distribution before
	# attempting any procedural door separation. This avoids guessing which
	# side/depth range contains the door leaves.
	for mesh_node in _mesh_instances(wardrobe_model):
		if mesh_node.mesh == null:
			continue
		for surface_index in range(mesh_node.mesh.get_surface_count()):
			var arrays: Array = mesh_node.mesh.surface_get_arrays(surface_index)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays.size() > Mesh.ARRAY_INDEX and typeof(arrays[Mesh.ARRAY_INDEX]) == TYPE_PACKED_INT32_ARRAY else PackedInt32Array()
			var bounds := mesh_node.mesh.get_aabb()
			print("WARDROBE_GEOMETRY_DIAGNOSTIC bounds=", bounds, " vertices=", vertices.size(), " indexed_triangles=", int(indices.size() / 3))
			for axis_name in ["x", "y", "z"]:
				var minimum := bounds.position.x if axis_name == "x" else bounds.position.y if axis_name == "y" else bounds.position.z
				var extent := bounds.size.x if axis_name == "x" else bounds.size.y if axis_name == "y" else bounds.size.z
				var histogram := PackedInt32Array()
				histogram.resize(12)
				histogram.fill(0)
				var triangle_count := int(indices.size() / 3) if not indices.is_empty() else int(vertices.size() / 3)
				for triangle_index in range(triangle_count):
					var a_index := indices[triangle_index * 3] if not indices.is_empty() else triangle_index * 3
					var b_index := indices[triangle_index * 3 + 1] if not indices.is_empty() else triangle_index * 3 + 1
					var c_index := indices[triangle_index * 3 + 2] if not indices.is_empty() else triangle_index * 3 + 2
					var centre := (vertices[a_index] + vertices[b_index] + vertices[c_index]) / 3.0
					var value := centre.x if axis_name == "x" else centre.y if axis_name == "y" else centre.z
					var bin_index := clampi(int(floor((value - minimum) / maxf(extent, 0.0001) * 12.0)), 0, 11)
					histogram[bin_index] += 1
				print("WARDROBE_GEOMETRY_DIAGNOSTIC axis=", axis_name, " triangle_histogram=", histogram)

			# Determine whether the GLB's one primitive still contains disconnected
			# geometric islands. Some exporters merge objects into one surface but
			# preserve separate vertex/index islands, which can still be split safely.
			var component_parent := PackedInt32Array()
			component_parent.resize(vertices.size())
			for component_vertex_index in range(vertices.size()):
				component_parent[component_vertex_index] = component_vertex_index
			for component_triangle_index in range(triangle_count):
				var union_a := indices[component_triangle_index * 3] if not indices.is_empty() else component_triangle_index * 3
				var union_b := indices[component_triangle_index * 3 + 1] if not indices.is_empty() else component_triangle_index * 3 + 1
				var union_c := indices[component_triangle_index * 3 + 2] if not indices.is_empty() else component_triangle_index * 3 + 2
				var union_root_a := union_a
				while component_parent[union_root_a] != union_root_a:
					union_root_a = component_parent[union_root_a]
				var union_root_b := union_b
				while component_parent[union_root_b] != union_root_b:
					union_root_b = component_parent[union_root_b]
				if union_root_a != union_root_b:
					component_parent[union_root_b] = union_root_a
				var union_root_c := union_c
				while component_parent[union_root_c] != union_root_c:
					union_root_c = component_parent[union_root_c]
				union_root_a = union_a
				while component_parent[union_root_a] != union_root_a:
					union_root_a = component_parent[union_root_a]
				if union_root_a != union_root_c:
					component_parent[union_root_c] = union_root_a
			var component_counts: Dictionary = {}
			for count_triangle_index in range(triangle_count):
				var count_vertex_index := indices[count_triangle_index * 3] if not indices.is_empty() else count_triangle_index * 3
				var count_root := count_vertex_index
				while component_parent[count_root] != count_root:
					count_root = component_parent[count_root]
				component_counts[count_root] = int(component_counts.get(count_root, 0)) + 1
			var component_bounds: Dictionary = {}
			for bounds_vertex_index in range(vertices.size()):
				var bounds_root := bounds_vertex_index
				while component_parent[bounds_root] != bounds_root:
					bounds_root = component_parent[bounds_root]
				if component_bounds.has(bounds_root):
					var current_component_box: AABB = component_bounds[bounds_root]
					component_bounds[bounds_root] = current_component_box.expand(vertices[bounds_vertex_index])
				else:
					component_bounds[bounds_root] = AABB(vertices[bounds_vertex_index], Vector3.ZERO)
			var ranked_components: Array = component_counts.keys()
			ranked_components.sort_custom(func(a, b): return int(component_counts[a]) > int(component_counts[b]))
			print("WARDROBE_COMPONENT_DIAGNOSTIC component_count=", component_counts.size(), " largest_components=", mini(20, ranked_components.size()))
			for component_index in range(mini(20, ranked_components.size())):
				var ranked_root: int = ranked_components[component_index]
				print("WARDROBE_COMPONENT_DIAGNOSTIC root=", ranked_root, " triangles=", component_counts[ranked_root], " bounds=", component_bounds.get(ranked_root, AABB()))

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

	# Exercise the existing inspection toggle to ensure the model replacement did
	# not break the current wardrobe interaction flow.
	world.set("wardrobe_is_open", false)
	world.call("_interact_with_target", wardrobe_area)
	var room_audio_players: Dictionary = world.get("room_audio_players")
	var wardrobe_sound := room_audio_players.get("wardrobe") as AudioStreamPlayer
	if wardrobe_sound == null or not wardrobe_sound.playing:
		_fail("Opening the wardrobe did not play its dedicated wood creak")
		return
	await create_timer(0.50).timeout
	if not bool(world.get("wardrobe_is_open")):
		_fail("Wardrobe interaction did not enter its open state")
		return
	# The current optimized wardrobe GLB is a single combined mesh. Until
	# separately movable door leaves are supplied, opening must preserve the exact
	# imported appearance rather than swapping to the visibly different placeholder.
	var left_hinge := wardrobe.get_node_or_null("WardrobeLeftHingeRuntime") as Node3D
	var right_hinge := wardrobe.get_node_or_null("WardrobeRightHingeRuntime") as Node3D
	var wardrobe_inside := wardrobe.get_node_or_null("WardrobeInteriorRuntime") as Node3D
	if wardrobe_model == null or not wardrobe_model.visible:
		_fail("Wardrobe open state must keep the optimized GLB visible until its door leaves are separable")
		return
	if left_hinge != null and left_hinge.visible:
		_fail("Legacy procedural left door must not appear beside the optimized GLB")
		return
	if right_hinge != null and right_hinge.visible:
		_fail("Legacy procedural right door must not appear beside the optimized GLB")
		return
	if wardrobe_inside != null and wardrobe_inside.visible:
		_fail("Legacy procedural wardrobe interior must not appear through the closed optimized GLB")
		return
	var subtitle_panel := world.get("subtitle_panel") as PanelContainer
	var subtitle_body := world.get("subtitle_body") as Label
	if subtitle_panel == null or not subtitle_panel.visible or subtitle_body == null:
		_fail("Wardrobe interaction did not display its bottom subtitle")
		return
	world.call("_interact_with_target", wardrobe_area)
	await create_timer(0.50).timeout
	if bool(world.get("wardrobe_is_open")):
		_fail("Wardrobe interaction did not return to its closed state")
		return
	if not wardrobe_model.visible:
		_fail("Wardrobe closed state unexpectedly hid the optimized GLB")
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
	if _contains_moon_like_geometry(window_root) or _contains_moon_like_geometry(curtains_model):
		_fail("The glowing white moon-like sphere must be removed from the window and imported scenery")
		return
	print("Window/curtain smoke: wardrobe hinges and interior passed; no moon/sphere mesh remains in the window assembly.")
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

	# The left-wall aperture must match the imported window frame. The old
	# uninterrupted wall collider is disabled and replaced by four solid sections.
	var left_wall := world.get_node_or_null("Room/LeftWall") as StaticBody3D
	var old_wall_mesh := world.get_node_or_null("Room/LeftWall/Mesh") as MeshInstance3D
	var old_wall_collision := world.get_node_or_null("Room/LeftWall/Collision") as CollisionShape3D
	if left_wall == null or old_wall_mesh == null or old_wall_collision == null:
		_fail("Left wall aperture setup lost the original wall nodes")
		return
	if old_wall_mesh.visible or not old_wall_collision.disabled:
		_fail("Original solid left wall is still covering the imported window opening")
		return
	for segment_name in ["WindowWallLeft", "WindowWallRight", "WindowWallBelow", "WindowWallAbove"]:
		var segment := world.get_node_or_null("Room/" + segment_name) as StaticBody3D
		var segment_mesh := segment.get_node_or_null("Mesh") as MeshInstance3D if segment != null else null
		var segment_collision := segment.get_node_or_null("Collision") as CollisionShape3D if segment != null else null
		if segment == null or segment_mesh == null or segment_mesh.mesh == null or segment_collision == null or segment_collision.shape == null:
			_fail("Window wall aperture segment is missing mesh/collision: " + segment_name)
			return
	print("Window aperture smoke: four wall sections and matching collision bodies passed.")

	print("Window/curtain smoke: original interaction and glass checks passed; releasing world.")
	world.queue_free()
	await process_frame
	print("Imported furniture smoke test passed: wardrobe collider/interaction plus complete window-and-curtain GLB, preserved glass/night scenery and original window interaction.")
	quit(0)

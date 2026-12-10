extends SceneTree

var _test_world: Node3D


func _initialize() -> void:
	call_deferred("_run_imported_bedroom_furniture_smoke_test")



func _room_environment_source() -> String:
	var scene_source := FileAccess.get_file_as_string("res://main_world.tscn")
	var marker := "[sub_resource type=\"Environment\" id=\"RoomEnvironment\"]"
	var start := scene_source.find(marker)
	if start < 0:
		return ""
	var end := scene_source.find("\n[sub_resource", start + marker.length())
	if end < 0:
		end = scene_source.length()
	return scene_source.substr(start, end - start)

func _node_source_block(scene_source: String, node_name: String) -> String:
	var marker := '[node name="' + node_name + '"'
	var start := scene_source.find(marker)
	if start < 0:
		return ""
	var end := scene_source.find("\n[node ", start + marker.length())
	if end < 0:
		end = scene_source.length()
	return scene_source.substr(start, end - start)


func _serialized_shadow_light_count(scene_source: String) -> int:
	var shadow_light_count := 0
	var sections := scene_source.split("\n[node ")
	for section_index in range(1, sections.size()):
		var block := "[node " + sections[section_index]
		var end := block.find("\n[")
		if end >= 0:
			block = block.substr(0, end)
		var header_end := block.find("\n")
		var header := block.substr(0, header_end) if header_end >= 0 else block
		if header.contains("Light3D") and block.contains("shadow_enabled = true"):
			shadow_light_count += 1
	return shadow_light_count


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
		# Splitting the merged desk/chair GLB intentionally leaves some original
		# node slots empty on each side. Empty slots are not missing assets; the
		# combined desktop root and AnimatedChairVisualRoot are validated together.
		if mesh_instance.mesh == null or mesh_instance.mesh.get_surface_count() == 0:
			continue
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


func _multimesh_buffer_origin(buffer: PackedFloat32Array, instance_index: int) -> Vector3:
	var offset := instance_index * 12
	return Vector3(
		buffer[offset + 9],
		buffer[offset + 10],
		buffer[offset + 11]
	)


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
	# Validate saved scene configuration rather than rendering-server getters:
	# this smoke suite runs with --headless, where Godot disables rendering.
	var environment_source := _room_environment_source()
	for required_setting in [
		"glow_enabled = true",
		"glow_bloom = 0.035",
		"glow_hdr_threshold = 0.90",
		"glow_intensity = 1.10",
		"ambient_light_color = Color(0.30, 0.34, 0.43, 1)",
		"ambient_light_energy = 0.19"
	]:
		if not environment_source.contains(required_setting):
			_fail("Bedroom serialized lighting is missing expected setting: " + required_setting)
			return
	var scene_source := FileAccess.get_file_as_string("res://main_world.tscn")
	var main_world_script := FileAccess.get_file_as_string("res://main_world.gd")
	# --headless uses the dummy renderer. Light3D shadow getters may report dummy
	# values, so assert the serialized scene configuration rather than the server.
	var bedside_light := world.get_node_or_null("BedsideLampLight") as OmniLight3D
	var bedside_light_source := _node_source_block(scene_source, "BedsideLampLight")
	if bedside_light == null or bedside_light_source.is_empty():
		_fail("Bedside lamp node or serialized configuration is missing")
		return
	for required_setting in [
		"light_color = Color(1, 0.72, 0.52, 1)",
		"light_energy = 7.6",
		"omni_range = 7.0",
		"shadow_enabled = true",
		"omni_shadow_mode = 0"
	]:
		if not bedside_light_source.contains(required_setting):
			_fail("Bedside lamp must keep its warm, bright dual-paraboloid shadow configuration: " + required_setting)
			return
	var moonlight := world.get_node_or_null("BedroomFurniture/Window/WindowMoonlightFill") as OmniLight3D
	var moonlight_source := _node_source_block(scene_source, "WindowMoonlightFill")
	if moonlight == null or moonlight_source.is_empty():
		_fail("Window moonlight fill node is missing")
		return
	for required_setting in [
		"light_color = Color(0.50, 0.64, 0.90, 1)",
		"light_energy = 0.78",
		"shadow_enabled = false"
	]:
		if not moonlight_source.contains(required_setting):
			_fail("Window must provide a subtle cool non-shadowing moonlight fill: " + required_setting)
			return
	var static_shadow_lights := _serialized_shadow_light_count(scene_source)
	if static_shadow_lights != 1 or main_world_script.contains("shadow_enabled = true"):
		_fail("The room must keep exactly one static shadow caster and no dynamic shadow casters for mobile performance")
		return
	if not main_world_script.contains("computer_screen_light.shadow_enabled = false"):
		_fail("Dynamic computer screen light must not cast shadows")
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

	# Bed: imported linen/wood visuals replace the old meshes, never the player collider.
	if not ResourceLoader.exists("res://assets/bed/20261203170524_b269ac59.glb"):
		_fail("Uploaded bed GLB is missing at its original filename")
		return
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
	var chair := world.get_node_or_null("BedroomFurniture/ComputerChairMotionRoot/DeskChair") as StaticBody3D
	var chair_motion_root := world.get_node_or_null("BedroomFurniture/ComputerChairMotionRoot") as Node3D
	if desk == null or desk_model == null or desk_collision == null or desk_collision.shape == null or desk_collision.disabled or chair == null or chair_motion_root == null:
		_fail("Imported desk/chair model or unified chair motion assembly is missing or disabled")
		return
	if desk_model.get_parent() != desk:
		_fail("Desk-only imported GLB is not attached beneath the original desk node")
		return
	var animated_chair_visual := chair_motion_root.get_node_or_null("AnimatedChairVisualRoot") as Node3D
	if animated_chair_visual == null or chair.get_parent() != chair_motion_root or animated_chair_visual.get_parent() != chair_motion_root:
		_fail("Chair collision body and isolated mesh must share one rigid motion root")
		return
	var chair_region_center_source: Vector3 = desk_model.get_meta("chair_region_center_source", Vector3.ZERO)
	var chair_visual_center_world := animated_chair_visual.to_global(chair_region_center_source)
	var chair_visual_horizontal_error := Vector2(
		chair_visual_center_world.x - chair.global_position.x,
		chair_visual_center_world.z - chair.global_position.z
	).length()
	if chair_visual_horizontal_error > 0.025:
		_fail("Isolated chair visual centre is not aligned with its collision body: %s m" % str(chair_visual_horizontal_error))
		return
	if chair.visible:
		_fail("The original static chair root must be hidden; only the animated imported chair may render")
		return
	var legacy_chair_visuals := chair.find_children("*", "VisualInstance3D", true, false)
	if not legacy_chair_visuals.is_empty():
		_fail("Legacy chair purge left renderable nodes beneath the hidden collision body")
		return
	var chair_seat_anchor := chair.get_node_or_null("Seat") as Marker3D
	if chair_seat_anchor == null or not bool(chair_seat_anchor.get_meta("non_visual_seat_anchor", false)):
		_fail("Chair seat position must be retained as a non-rendering Marker3D, not an old static cushion mesh")
		return
	if int(chair.get_meta("legacy_visual_meshes_removed", 0)) < 10 or int(chair.get_meta("legacy_visual_instances_remaining", -1)) != 0:
		_fail("All original procedural chair parts must be removed before the animated GLB is shown")
		return
	for legacy_chair_mesh in _mesh_instances(chair):
		if legacy_chair_mesh.visible:
			_fail("An original static chair mesh remains visible: " + str(legacy_chair_mesh.name))
			return
	if desk_model.get_node_or_null("AnimatedChairVisualRoot") != null:
		_fail("A second static chair visual remains attached to the fixed desk model")
		return
	var animated_chair_meshes := animated_chair_visual.find_children("*", "MeshInstance3D", true, false)
	var visible_chair_mesh_count := 0
	for chair_mesh_node in animated_chair_meshes:
		var chair_mesh_instance := chair_mesh_node as MeshInstance3D
		if chair_mesh_instance != null and chair_mesh_instance.mesh != null and chair_mesh_instance.mesh.get_surface_count() > 0:
			visible_chair_mesh_count += 1
	if visible_chair_mesh_count <= 0 or int(desk_model.get_meta("chair_region_triangle_count", 0)) <= 0:
		_fail("Animated chair visual has no isolated chair-only triangle geometry")
		return
	if not bool(desk_model.get_meta("desk_chair_component_aware", false)):
		_fail("Desk/chair geometry was not split by complete welded mesh components")
		return
	var connected_component_count := int(desk_model.get_meta("desk_chair_connected_component_count", 0))
	if connected_component_count <= 1 or connected_component_count > 1000:
		_fail("Desk/chair connected-component analysis did not weld the GLB into a sane number of intact mesh parts")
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
	# The seat may be lifted to clear the desktop, but all four caster/leg
	# colliders must still reach the walkable floor instead of floating.
	for leg_path in ["LegFrontLeftCollision", "LegFrontRightCollision", "LegRearLeftCollision", "LegRearRightCollision"]:
		var leg_collision := chair.get_node_or_null(leg_path) as CollisionShape3D
		var leg_bounds := _collision_world_bounds(leg_collision)
		if leg_bounds == AABB() or absf(leg_bounds.position.y - 0.15) > 0.025:
			_fail("Chair leg collider does not reach the floor: " + leg_path)
			return
	var chair_visual := chair_motion_root.get_node_or_null("AnimatedChairVisualRoot") as Node3D
	if chair_visual == null or chair_visual.get_parent() != chair_motion_root:
		_fail("Chair-only visual must remain attached to the shared motion root")
		return
	if not _validate_imported_geometry(chair_visual, "Animated chair only"):
		_fail("Isolated chair mesh geometry/UV/material validation failed")
		return
	var stowed_body_position: Vector3 = world.get("computer_chair_stowed_position")
	var pulled_body_position: Vector3 = world.get("computer_chair_pulled_position")
	if chair_motion_root.global_position.distance_to(stowed_body_position) > 0.002 or chair_motion_root.global_position.distance_to(pulled_body_position) < 0.25:
		_fail("Chair must start tucked beneath the desktop with a separate shared-root pull-out pose")
		return
	var stowed_visual_position: Vector3 = world.get("computer_chair_visual_stowed_position")
	if chair_visual.position.distance_to(stowed_visual_position) > 0.002:
		_fail("Animated chair mesh must stay rigidly aligned beneath the shared motion root")
		return
	var seat_collision := chair.get_node_or_null("SeatCollision") as CollisionShape3D
	if seat_collision == null or seat_collision.shape == null or seat_collision.disabled:
		_fail("Chair seat collision is missing or disabled")
		return
	# The imported chair is grounded as one rigid shape. Confirm the source-space
	# correction matches its measured lowest point, then measure its transformed
	# world-space clearance against the actual walkable floor.
	var chair_ground_offset := float(desk_model.get_meta("chair_region_ground_offset", INF))
	var chair_source_min_y := float(desk_model.get_meta("chair_region_source_min_y", INF))
	var chair_region_vertices := int(desk_model.get_meta("chair_region_affected_vertices", 0))
	if not is_finite(chair_ground_offset) or not is_finite(chair_source_min_y) or chair_region_vertices <= 0:
		_fail("Rigid chair grounding metadata or source geometry is missing")
		return
	var chair_scale_compensation: Vector3 = chair_visual.get_meta("source_axis_scale_compensation", Vector3.ZERO)
	if chair_scale_compensation.length_squared() < 0.01 or absf(chair_ground_offset + chair_source_min_y * chair_scale_compensation.y) > 0.001:
		_fail("Rigid chair ground correction does not include the independent chair scale compensation")
		return
	var chair_visual_world_scale := chair_visual.global_transform.basis.get_scale()
	var chair_scale_uniformity_error := maxf(
		absf(chair_visual_world_scale.x - chair_visual_world_scale.y),
		maxf(
			absf(chair_visual_world_scale.y - chair_visual_world_scale.z),
			absf(chair_visual_world_scale.z - chair_visual_world_scale.x)
		)
	)
	var chair_average_world_scale := (chair_visual_world_scale.x + chair_visual_world_scale.y + chair_visual_world_scale.z) / 3.0
	if chair_scale_uniformity_error > 0.035 or absf(chair_average_world_scale - 1.55) > 0.04:
		_fail("Animated chair must preserve an isotropic 1.55 world-space scale instead of inheriting the stretched desktop scale")
		return
	var chair_visual_lowest_world_y := float(world.call("_get_computer_chair_visual_lowest_world_y"))
	var chair_visual_floor_clearance := chair_visual_lowest_world_y - 0.15
	if chair_visual_floor_clearance < -0.025 or chair_visual_floor_clearance > 0.06:
		_fail("Rigid chair visual does not meet the floor without sinking or floating: clearance=%s" % str(chair_visual_floor_clearance))
		return
	var chair_parent := chair.get_parent() as Node3D
	var chair_parent_scale_y := chair_parent.global_transform.basis.get_scale().y if chair_parent != null else 1.0
	var expected_chair_world_lift := chair_ground_offset * desk_model.scale.y * desk.global_transform.basis.get_scale().y
	var expected_chair_body_y := 0.15 + expected_chair_world_lift / maxf(absf(chair_parent_scale_y), 0.001)
	if absf(chair.global_position.y - expected_chair_body_y) > 0.002:
		_fail("Rigid chair visual grounding offset was not synchronized with the seat and leg collision bodies")
		return
	var chair_stowed_position: Vector3 = world.get("computer_chair_stowed_position")
	var chair_pulled_position: Vector3 = world.get("computer_chair_pulled_position")
	var chair_stowed_visual_position: Vector3 = world.get("computer_chair_visual_stowed_position")
	if chair_motion_root.global_position.distance_to(chair_stowed_position) > 0.01 or chair_pulled_position.distance_to(chair_stowed_position) < 0.30:
		_fail("Chair motion root must start tucked under the desk and have a clear pull-out travel distance")
		return
	if animated_chair_visual.position.distance_to(chair_stowed_visual_position) > 0.01:
		_fail("Chair-only GLB mesh must remain fixed relative to its shared motion root")
		return
	if not is_equal_approx(seat_collision.position.y, 0.547):
		_fail("Chair seat collider is no longer aligned with the raised imported cushion")
		return
	var fitted_desk_collision_size := (desk_collision.shape as BoxShape3D).size
	var fitted_desk_region_scale := float(desk_model.get_meta("desk_region_horizontal_scale", 0.0))
	if fitted_desk_region_scale < 1.17 or fitted_desk_collision_size.x < 3.15 or fitted_desk_collision_size.z < 1.18:
		_fail("Desk collision footprint was not expanded with the slightly larger imported desktop")
		return
	var seat_marker := chair.get_node_or_null("Seat") as Marker3D
	if seat_marker == null or not bool(seat_marker.get_meta("non_visual_seat_anchor", false)):
		_fail("Chair must use a non-visual Marker3D seat anchor after removing the legacy cushion mesh")
		return
	var remaining_static_seat_visuals := chair.find_children("Seat", "VisualInstance3D", true, false)
	if not remaining_static_seat_visuals.is_empty():
		_fail("The original static seat mesh must not remain beneath the animated chair")
		return
	if seat_marker.global_position.distance_to(seat_collision.global_position) > 0.02:
		_fail("Non-visual seat anchor must stay centred on the fitted seat collider")
		return
	if not _legacy_meshes_hidden(desk, desk_model, "Desk") or not _legacy_meshes_hidden(chair, desk_model, "Chair"):
		_fail("One or more legacy desk/chair meshes remain visible")
		return
	if _valid_interaction("BedroomFurniture/DeskInteraction", "desk_interaction") == null:
		_fail("Original desk interaction area was lost")
		return
	var computer_model := desk.get_node_or_null("ImportedVintageComputerSet") as Node3D
	if computer_model == null or not computer_model.is_visible_in_tree():
		_fail("Uploaded optimized computer GLB is not the visible live computer model")
		return
	if not _validate_imported_geometry(computer_model, "Uploaded computer"):
		_fail("Uploaded computer geometry/UV/material validation failed")
		return
	var expected_computer_scale := Vector3(1.43, 1.15, 1.43)
	if (computer_model.scale - expected_computer_scale).length() > 0.01:
		_fail("Uploaded computer was not enlarged to the updated 0.92 m world scale")
		return
	var legacy_monitor := desk.get_node_or_null("ComputerMonitor") as Node3D
	if legacy_monitor != null and legacy_monitor.visible:
		_fail("Legacy procedural CRT remains visible beside the uploaded computer")
		return
	var imported_crt_overlay := computer_model.find_child("ImportedCRTGlassOverlay", true, false) as MeshInstance3D
	if imported_crt_overlay == null or imported_crt_overlay.mesh == null or not imported_crt_overlay.visible:
		_fail("Uploaded computer CRT surface was not isolated for the interactive screen")
		return
	var imported_crt_material := imported_crt_overlay.material_override as ShaderMaterial
	if imported_crt_material == null:
		_fail("Uploaded computer CRT overlay has no controllable screen material")
		return
	world.call("_set_computer_screen_power", true, false)
	if float(imported_crt_material.get_shader_parameter("crt_power")) < 0.99:
		_fail("Uploaded computer CRT did not power on through the screen controller")
		return
	world.call("_set_computer_screen_power", false, false)
	if float(imported_crt_material.get_shader_parameter("crt_power")) > 0.01:
		_fail("Uploaded computer CRT did not power off through the screen controller")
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
	if not bool(world.get("bedside_lamp_is_on")) or imported_lamp_material.emission_energy_multiplier <= 0.0:
		_fail("Bedside lamp did not start in its powered-on state")
		return

	world.call("_toggle_bedside_lamp")
	var lamp_off_tween := world.get("lamp_tween") as Tween
	if lamp_off_tween == null:
		_fail("Bedside lamp switch-off did not create an animation tween")
		return
	await lamp_off_tween.finished
	if bool(world.get("bedside_lamp_is_on")) or imported_lamp_material.emission_energy_multiplier > 0.0:
		_fail("Imported bedside lamp did not switch fully off with its OmniLight3D")
		return
	world.call("_toggle_bedside_lamp")
	var lamp_on_tween := world.get("lamp_tween") as Tween
	if lamp_on_tween == null:
		_fail("Bedside lamp switch-on did not create an animation tween")
		return
	await lamp_on_tween.finished
	if not bool(world.get("bedside_lamp_is_on")) or imported_lamp_material.emission_energy_multiplier <= 0.0:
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

	# The view is a wooded suburban edge: keep the house out of the sightline,
	# put the road to the right at a distance, and provide a small bus shelter.
	var window_exterior := world.get_node_or_null("WindowExterior3D") as Node3D
	if window_exterior == null:
		_fail("Generated forest-edge 3D window exterior is missing")
		return
	var road_surface := window_exterior.get_node_or_null("RoadSurface") as MeshInstance3D
	if road_surface == null or not (road_surface.mesh is BoxMesh) or road_surface.material_override == null:
		_fail("Forest road is missing its real 3D asphalt surface")
		return
	var road_mesh := road_surface.mesh as BoxMesh
	var road_near_edge_z := road_surface.position.z - road_mesh.size.z * 0.5
	if road_surface.position.x > -3.0 or absf(road_surface.position.z - 3.5) > 0.25 or absf(road_near_edge_z - 0.6) > 0.25:
		_fail("Road centreline must be about 3.5 metres beyond the window, with its near edge about 0.6 metres away")
		return
	if window_exterior.find_children("SuburbanHomeBody_*", "MeshInstance3D", true, false).size() != 0:
		_fail("Dense detached houses must not appear in this forest-edge view")
		return
	var forest_trunks := window_exterior.get_node_or_null("ForestTreeTrunks") as MultiMeshInstance3D
	var forest_lower := window_exterior.get_node_or_null("ForestPineCanopyLower") as MultiMeshInstance3D
	var forest_middle := window_exterior.get_node_or_null("ForestPineCanopyMiddle") as MultiMeshInstance3D
	var forest_upper := window_exterior.get_node_or_null("ForestPineCanopyUpper") as MultiMeshInstance3D
	if forest_trunks == null or forest_trunks.multimesh == null or forest_trunks.multimesh.instance_count < 1090:
		_fail("Dense forest edge must contain at least 1,090 individually placed 3D tree trunks")
		return
	var far_sidewalk := window_exterior.get_node_or_null("ForestRoadSidewalkFar") as MeshInstance3D
	if far_sidewalk == null or not (far_sidewalk.mesh is BoxMesh):
		_fail("Far-side sidewalk is required to keep close forest trunks out of the pedestrian path")
		return
	var far_sidewalk_mesh := far_sidewalk.mesh as BoxMesh
	var far_sidewalk_outer_edge_z := far_sidewalk.position.z + far_sidewalk_mesh.size.z * 0.5
	var tree_buffer: PackedFloat32Array = forest_trunks.multimesh.get_buffer()
	if tree_buffer.size() != forest_trunks.multimesh.instance_count * 12:
		_fail("Forest trunk transform buffer is incomplete: %d floats for %d instances" % [
			tree_buffer.size(),
			forest_trunks.multimesh.instance_count
		])
		return
	var near_tree_count := 0
	var central_tree_count := 0
	var closest_tree_z := INF
	for tree_index in range(forest_trunks.multimesh.instance_count):
		var tree_position := _multimesh_buffer_origin(tree_buffer, tree_index)
		closest_tree_z = minf(closest_tree_z, tree_position.z)
		if tree_position.z < far_sidewalk_outer_edge_z + 0.20:
			_fail("Forest trunk clearance failed: tree=(%s) far_sidewalk_outer_edge=%s required_min=%s" % [
				str(tree_position),
				str(far_sidewalk_outer_edge_z),
				str(far_sidewalk_outer_edge_z + 0.20)
			])
			return
		if tree_position.z <= 14.0:
			near_tree_count += 1
		if absf(tree_position.x) <= 12.0 and tree_position.z <= 24.0:
			central_tree_count += 1
	if near_tree_count < 400:
		_fail("The forest front edge is too sparse; at least 400 trunks must sit in the near tree band")
		return
	if central_tree_count < 600:
		_fail("The actual window sightline is still sparse; at least 600 trees must occupy the central near/mid view")
		return
	if closest_tree_z > far_sidewalk_outer_edge_z + 0.55:
		_fail("The nearest tree trunks remain too far behind the roadside walkway")
		return
	if forest_lower == null or forest_middle == null or forest_upper == null:
		_fail("Layered low-poly pine canopy geometry is incomplete")
		return
	for canopy in [forest_lower, forest_middle, forest_upper]:
		if canopy.multimesh == null or canopy.multimesh.instance_count < 800:
			_fail("Pine canopy layers must each contain at least 800 3D instances")
			return
	var near_canopy_pine := window_exterior.get_node_or_null("ForestNearCanopyOverhangPine") as MultiMeshInstance3D
	var near_canopy_oak := window_exterior.get_node_or_null("ForestNearCanopyOverhangOak") as MultiMeshInstance3D
	if near_canopy_pine == null or near_canopy_oak == null or near_canopy_pine.multimesh == null or near_canopy_oak.multimesh == null or near_canopy_pine.multimesh.instance_count + near_canopy_oak.multimesh.instance_count < 400:
		_fail("A dense near-side canopy overhang must bring the visual forest edge about three metres closer without moving trunks onto the road")
		return
	var closest_canopy_front_z := INF
	for canopy in [near_canopy_pine, near_canopy_oak]:
		var canopy_buffer: PackedFloat32Array = canopy.multimesh.get_buffer()
		if canopy_buffer.size() != canopy.multimesh.instance_count * 12:
			_fail("Near canopy transform buffer is incomplete: " + str(canopy.name))
			return
		for canopy_index in range(canopy.multimesh.instance_count):
			var canopy_position := _multimesh_buffer_origin(canopy_buffer, canopy_index)
			closest_canopy_front_z = minf(closest_canopy_front_z, canopy_position.z)
	if closest_canopy_front_z > 5.45:
		_fail("The near-side canopy layer does not extend far enough toward the window")
		return
	var window_understory := window_exterior.get_node_or_null("ForestWindowUnderstory") as MultiMeshInstance3D
	if window_understory == null or window_understory.multimesh == null or window_understory.multimesh.instance_count < 950:
		_fail("Window-height understory must fill the lower forest sightline instead of leaving a black empty window")
		return
	var forest_underbrush := window_exterior.get_node_or_null("ForestUnderbrush") as MultiMeshInstance3D
	if forest_underbrush == null or forest_underbrush.multimesh == null or forest_underbrush.multimesh.instance_count < 1200:
		_fail("Forest understory is too sparse to read as continuous woodland")
		return
	var forest_oak_lower := window_exterior.get_node_or_null("ForestOakCanopyLower") as MultiMeshInstance3D
	var forest_oak_upper := window_exterior.get_node_or_null("ForestOakCanopyUpper") as MultiMeshInstance3D
	if forest_oak_lower == null or forest_oak_upper == null or forest_oak_lower.multimesh == null or forest_oak_upper.multimesh == null or forest_oak_lower.multimesh.instance_count < 1000 or forest_oak_upper.multimesh.instance_count < 1000:
		_fail("Mixed broadleaf tree crowns are missing from the forest")
		return
	var grass_deep := window_exterior.get_node_or_null("ForestGrassTuftsDeep") as MultiMeshInstance3D
	var grass_fresh := window_exterior.get_node_or_null("ForestGrassTuftsFresh") as MultiMeshInstance3D
	if grass_deep == null or grass_fresh == null or grass_deep.multimesh == null or grass_fresh.multimesh == null or grass_deep.multimesh.instance_count + grass_fresh.multimesh.instance_count < 21000:
		_fail("Dense 3D grass tufts are missing from the forest floor")
		return
	var closest_grass_z := INF
	for grass_layer in [grass_deep, grass_fresh]:
		var grass_buffer: PackedFloat32Array = grass_layer.multimesh.get_buffer()
		if grass_buffer.size() != grass_layer.multimesh.instance_count * 12:
			_fail("Grass transform buffer is incomplete: " + str(grass_layer.name))
			return
		for grass_index in range(grass_layer.multimesh.instance_count):
			var grass_position := _multimesh_buffer_origin(grass_buffer, grass_index)
			closest_grass_z = minf(closest_grass_z, grass_position.z)
	if closest_grass_z < far_sidewalk_outer_edge_z or closest_grass_z > far_sidewalk_outer_edge_z + 0.65:
		_fail("Grass must begin immediately beyond the far sidewalk without spilling onto the walkway")
		return
	var bus_roof := window_exterior.get_node_or_null("BusStopShelterRoof") as MeshInstance3D
	var bus_glass := window_exterior.get_node_or_null("BusStopShelterBackGlass") as MeshInstance3D
	var bus_bench := window_exterior.get_node_or_null("BusStopBenchSeat") as MeshInstance3D
	var bus_sign := window_exterior.get_node_or_null("ForestBusStopSignBoard") as MeshInstance3D
	if bus_roof == null or bus_glass == null or bus_bench == null or bus_sign == null:
		_fail("Right-side roadside bus shelter is missing its roof, glass, bench or stop sign")
		return
	if bus_roof.position.x > -5.0 or bus_sign.position.x > -5.0 or bus_roof.position.z <= road_surface.position.z + road_mesh.size.z * 0.5:
		_fail("Bus shelter and stop sign must be placed on the viewer's right side")
		return
	var lamps := window_exterior.find_children("ForestRoadStreetLampPole_*", "MeshInstance3D", true, false)
	if lamps.size() < 3:
		_fail("Distant forest road must have at least three street lamps")
		return
	if window_exterior.get_node_or_null("MoonSphere3D") == null:
		_fail("Night-sky moon is missing beyond the forest")
		return
	var legacy_night_view := world.get_node_or_null("BedroomFurniture/Window/DistantNightView") as Node3D
	if legacy_night_view != null and legacy_night_view.visible:
		_fail("Legacy flat night panorama must remain hidden behind the real 3D forest scene")
		return
	if world.get_node_or_null("TwoTallGreyWindowPanes") != null:
		_fail("Opaque grey placeholder window panes were recreated")
		return
	var exterior_bounds := _subtree_world_bounds(window_exterior)
	if exterior_bounds.size.x < 20.0 or exterior_bounds.size.z < 20.0:
		_fail("Forest and road scene does not extend far enough beyond the window")
		return
	print("Forest-edge window smoke passed: close road, dense mixed woodland, grass, bus shelter, street lamps, moon and no detached houses.")

	# Audio playback and source slicing are covered once by imported_furniture_smoke and audio_footstep_smoke.

	# Interaction targeting is exercised through player-facing gameplay tests, not implementation-specific collider measurements.
	print("Imported bedroom furniture smoke test passed: bed, nightstand, desk/chair, lamp, bookshelf, book stack and suburban 3D window environment.")
	world.queue_free()
	await process_frame
	quit(0)

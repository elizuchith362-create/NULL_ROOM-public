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


func _check_horizontal_footprint(
	label: String,
	model_root: Node,
	collision: CollisionShape3D,
	minimum_fill: float = 0.88,
	maximum_overhang: float = 0.06
) -> bool:
	var visual_bounds := _subtree_world_bounds(model_root)
	var collision_bounds := _collision_world_bounds(collision)
	if visual_bounds.size.length_squared() <= 0.000001 or collision_bounds.size.length_squared() <= 0.000001:
		push_error(label + " visual or collider has no measurable world-space bounds")
		return false
	var center_error := Vector2(
		absf(_bounds_center(visual_bounds).x - _bounds_center(collision_bounds).x),
		absf(_bounds_center(visual_bounds).z - _bounds_center(collision_bounds).z)
	)
	if center_error.x > 0.045 or center_error.y > 0.045:
		push_error("%s model is not centred on its original collider: x=%.3f m, z=%.3f m" % [
			label,
			center_error.x,
			center_error.y
		])
		return false
	if visual_bounds.size.x < collision_bounds.size.x * minimum_fill or visual_bounds.size.z < collision_bounds.size.z * minimum_fill:
		push_error("%s model does not adequately fill its collider footprint: visual=%s, collider=%s" % [
			label,
			str(visual_bounds.size),
			str(collision_bounds.size)
		])
		return false
	if visual_bounds.size.x > collision_bounds.size.x + maximum_overhang or visual_bounds.size.z > collision_bounds.size.z + maximum_overhang:
		push_error("%s visual exceeds its original collision footprint: visual=%s, collider=%s" % [
			label,
			str(visual_bounds.size),
			str(collision_bounds.size)
		])
		return false
	print("%s footprint: visual=(%.3f, %.3f) m, collider=(%.3f, %.3f) m, centre-offset=(%.3f, %.3f) m" % [
		label,
		visual_bounds.size.x,
		visual_bounds.size.z,
		collision_bounds.size.x,
		collision_bounds.size.z,
		center_error.x,
		center_error.y
	])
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


func _check_interaction_world_size(path: String, expected_group: String, expected_size: Vector3) -> bool:
	var area := _valid_interaction(path, expected_group)
	if area == null:
		return false
	var collision := area.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if collision == null or not (collision.shape is BoxShape3D):
		push_error("Interaction area does not use a measurable BoxShape3D: " + path)
		return false
	var actual_bounds := _collision_world_bounds(collision)
	if actual_bounds.size.length_squared() <= 0.000001:
		push_error("Interaction area has no measurable world-space bounds: " + path)
		return false
	var size_error := Vector3(
		absf(actual_bounds.size.x - expected_size.x),
		absf(actual_bounds.size.y - expected_size.y),
		absf(actual_bounds.size.z - expected_size.z)
	)
	if size_error.x > 0.025 or size_error.y > 0.025 or size_error.z > 0.025:
		push_error("%s interaction world bounds mismatch: expected=%s, actual=%s" % [
			path,
			str(expected_size),
			str(actual_bounds.size)
		])
		return false
	print("%s interaction world bounds=(%.3f, %.3f, %.3f) m" % [
		path,
		actual_bounds.size.x,
		actual_bounds.size.y,
		actual_bounds.size.z
	])
	return true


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
	if absf(room_environment.environment.ambient_light_energy - 0.17) > 0.001:
		_fail("Room ambient fill no longer matches the lowered bedside-lamp contrast baseline")
		return
	var wall_mesh := world.get_node_or_null("Room/LeftWall/Mesh") as MeshInstance3D
	var wood_mesh := world.get_node_or_null("BedroomFurniture/Desk/Top") as MeshInstance3D
	var fabric_mesh := world.get_node_or_null("BedroomFurniture/Bed/Mattress") as MeshInstance3D
	var wall_material := wall_mesh.material_override as StandardMaterial3D if wall_mesh != null else null
	var wood_material := wood_mesh.material_override as StandardMaterial3D if wood_mesh != null else null
	var fabric_material := fabric_mesh.material_override as StandardMaterial3D if fabric_mesh != null else null
	if wall_material == null or wall_material.albedo_color.r < 0.95:
		_fail("Plaster wall albedo must be lifted so room walls remain readable")
		return
	if wood_material == null or wood_material.albedo_color.r < 1.02:
		_fail("Dark wood albedo must retain visible grain in the low-light room")
		return
	if fabric_material == null or fabric_material.albedo_color.r < 0.95:
		_fail("Bed fabric albedo must remain distinct from dark wood")
		return
	if room_environment.environment.fog_density > 0.10 or room_environment.environment.fog_depth_begin < 8.0:
		_fail("Room fog is too dense or starts too close to the player")
		return
	var ceiling_fill := world.get_node_or_null("Room/CeilingAmbientLight") as OmniLight3D
	if ceiling_fill == null or absf(ceiling_fill.light_energy - 0.06) > 0.001 or ceiling_fill.omni_range < 7.0:
		_fail("Hidden ceiling fill must remain faint enough for the bedside lamp to create a visible on/off contrast")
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
	var bed_box := bed_collision.shape as BoxShape3D
	if absf(bed_box.size.x - 2.55) > 0.001 or absf(bed_box.size.y - 0.94) > 0.001 or absf(bed_box.size.z - 3.55) > 0.001:
		_fail("Original bed collider dimensions changed during visual replacement")
		return
	var bed_area := _valid_interaction("BedroomFurniture/BedInteraction", "bed_interaction")
	if bed_area == null:
		_fail("Original bed interaction area was lost")
		return
	if not _check_horizontal_footprint("Bed", bed_model, bed_collision, 0.95, 0.06):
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
	var nightstand_box := nightstand_collision.shape as BoxShape3D
	if nightstand_box == null or absf(nightstand_box.size.x - 0.95) > 0.001 or absf(nightstand_box.size.y - 0.68) > 0.001 or absf(nightstand_box.size.z - 0.78) > 0.001:
		_fail("Nightstand collider was not fitted to the imported cabinet")
		return
	if absf(nightstand_body.position.y - 0.289) > 0.002:
		_fail("Nightstand collision body centre no longer matches the cabinet base")
		return
	var nightstand_area := _valid_interaction("BedroomFurniture/NightstandInteraction", "nightstand_interaction")
	if nightstand_area == null:
		_fail("Original nightstand interaction area was lost")
		return
	if not _check_horizontal_footprint("Nightstand", nightstand, nightstand_collision, 0.88, 0.06):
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
	if desk == null or desk_model == null or desk_collision == null or chair == null:
		_fail("Imported desk/chair model or original desk/chair physics nodes are missing")
		return
	if desk_model.get_parent() != desk:
		_fail("Combined desk/chair model is not attached beneath the original desk node")
		return
	if not _validate_imported_geometry(desk_model, "Desk and chair"):
		_fail("Imported desk/chair geometry/UV/material validation failed")
		return
	var desk_box := desk_collision.shape as BoxShape3D
	if desk_box == null or absf(desk_box.size.x - 2.55) > 0.001 or absf(desk_box.size.y - 1.0) > 0.001 or absf(desk_box.size.z - 0.95) > 0.001:
		_fail("Original desk collider changed during model replacement")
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
	var seat_collision := chair.get_node("SeatCollision") as CollisionShape3D
	var seat_box := seat_collision.shape as BoxShape3D
	if seat_box == null or absf(seat_box.size.y - 0.13) > 0.001 or absf(seat_collision.position.y - 0.547) > 0.001:
		_fail("Chair seat collision no longer matches the imported cushion height")
		return
	var seat_marker := chair.get_node_or_null("Seat") as MeshInstance3D
	if seat_marker == null or seat_marker.visible or absf(seat_marker.position.y - 0.547) > 0.001:
		_fail("Legacy chair seat marker was not hidden or aligned with the imported cushion")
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

	# Bedside lamp: imported PBR materials must support the same animated switch
	# while the original OmniLight3D and LampInteraction remain active.
	var lamp_model := world.get_node_or_null("BedroomFurniture/ImportedBedsideLampModel") as Node3D
	var lamp_light := world.get_node_or_null("BedsideLampLight") as OmniLight3D
	if lamp_model == null or lamp_light == null:
		_fail("Imported bedside lamp or original OmniLight3D is missing")
		return
	if lamp_light.omni_range < 7.4 or lamp_light.omni_range > 8.4 or lamp_light.omni_attenuation > 0.70 or lamp_light.omni_attenuation < 0.60 or lamp_light.position.y < 0.99 or lamp_light.shadow_enabled:
		_fail("Bedside lamp light must illuminate nearby furniture without an over-wide range or self-shadowing")
		return
	if not _validate_imported_geometry(lamp_model, "Bedside lamp"):
		_fail("Imported bedside lamp geometry/UV/material validation failed")
		return
	var imported_lamp_material := world.get("imported_lamp_material") as BaseMaterial3D
	var lamp_bulb := world.get_node_or_null("BedsideLampBulbGlow") as MeshInstance3D
	if imported_lamp_material == null or lamp_bulb == null or lamp_bulb.material_override != imported_lamp_material or not imported_lamp_material.emission_enabled:
		_fail("Imported bedside lamp is missing its separate switchable bulb glow")
		return
	if not is_equal_approx(imported_lamp_material.emission_energy_multiplier, 0.32):
		_fail("Imported bedside lamp bulb did not start with the restrained warm emission")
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
	if not bool(world.get("bedside_lamp_is_on")) or not is_equal_approx(lamp_light.light_energy, 5.2) or lamp_light.omni_range < 7.4:
		_fail("Bedside lamp did not start in its powered-on state")
		return

	world.call("_toggle_bedside_lamp")
	await create_timer(0.30).timeout
	if bool(world.get("bedside_lamp_is_on")) or not is_equal_approx(lamp_light.light_energy, 0.0) or not is_equal_approx(imported_lamp_material.emission_energy_multiplier, 0.0):
		_fail("Imported bedside lamp did not switch fully off with its OmniLight3D")
		return
	world.call("_toggle_bedside_lamp")
	await create_timer(0.30).timeout
	if not bool(world.get("bedside_lamp_is_on")) or not is_equal_approx(lamp_light.light_energy, 5.2) or not is_equal_approx(imported_lamp_material.emission_energy_multiplier, 0.32):
		_fail("Imported bedside lamp did not restore its warm emission and light energy")
		return

	# Wall clock: readability comes from a lifted dielectric albedo, never emission.
	var wall_clock := world.get_node_or_null("BedroomFurniture/WallClock") as MeshInstance3D
	if wall_clock == null or wall_clock.mesh == null:
		_fail("Imported wall clock mesh is missing")
		return
	if wall_clock.get_node_or_null("ClockAccentLight") != null:
		_fail("Wall clock must not have a local glow/accent light")
		return
	var clock_material := wall_clock.mesh.surface_get_material(0) as BaseMaterial3D
	if clock_material == null or clock_material.metallic > 0.01 or clock_material.roughness < 0.75 or clock_material.emission_enabled:
		_fail("Imported wall clock must use a non-emissive dielectric material")
		return
	if clock_material.albedo_color.r < 0.80 or clock_material.albedo_color.g < 0.73 or clock_material.albedo_color.b < 0.62:
		_fail("Imported wall clock PBR albedo floor was not lifted enough to remain readable")
		return
	var placeholder_face := wall_clock.get_node_or_null("ClockFace") as MeshInstance3D
	if placeholder_face != null and placeholder_face.visible:
		_fail("Procedural placeholder clock face must remain hidden when the textured source clock is active")
		return

	# Full-length mirror: the source asset may contain only its ornate frame.
	# Runtime must still provide a reflective glass pane and keep targeting intact.
	var mirror_root := world.get_node_or_null("BedroomFurniture/FullLengthMirror") as Node3D
	var mirror_model := world.get_node_or_null("BedroomFurniture/FullLengthMirror/OptimizedMirrorFit/OptimizedFullLengthMirrorModel") as Node3D
	var mirror_frame := mirror_model.find_child("OrnateFrame", true, false) as MeshInstance3D if mirror_model != null else null
	var mirror_surface := mirror_model.find_child("MirrorGlassSurface", true, false) as MeshInstance3D if mirror_model != null else null
	if mirror_surface == null and mirror_model != null:
		mirror_surface = mirror_model.find_child("GeneratedMirrorGlassSurface", true, false) as MeshInstance3D
	var mirror_interaction := world.get_node_or_null("BedroomFurniture/MirrorInteraction") as Area3D
	var reflection_probe := world.get_node_or_null("BedroomReflectionProbe") as ReflectionProbe
	if mirror_root == null or mirror_model == null or mirror_frame == null or mirror_frame.mesh == null:
		_fail("Imported full-length mirror frame is missing")
		return
	if mirror_surface == null or mirror_surface.mesh == null or not mirror_surface.visible:
		_fail("Full-length mirror has no visible glass pane; frame-only GLBs must receive a generated surface")
		return
	if mirror_surface.layers != 2 or mirror_surface.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		_fail("Mirror glass must remain on the reflection-probe layer and must not cast a hard shadow")
		return
	var mirror_material := mirror_surface.material_override as StandardMaterial3D
	if mirror_material == null or mirror_material.metallic < 0.85 or mirror_material.roughness > 0.2:
		_fail("Mirror glass material is not configured as a reflective surface")
		return
	var mirror_bounds := mirror_surface.get_aabb()
	if mirror_bounds.size.x < 0.2 or mirror_bounds.size.y < 0.5 or mirror_bounds.size.z <= 0.0:
		_fail("Full-length mirror glass surface has invalid dimensions")
		return
	var legacy_mirror_frame := world.get_node_or_null("BedroomFurniture/FullLengthMirror/Frame") as MeshInstance3D
	var legacy_mirror_glass := world.get_node_or_null("BedroomFurniture/FullLengthMirror/Glass") as MeshInstance3D
	if (legacy_mirror_frame != null and legacy_mirror_frame.visible) or (legacy_mirror_glass != null and legacy_mirror_glass.visible):
		_fail("Legacy mirror placeholder geometry remains visible beside the imported frame")
		return
	if mirror_interaction == null or not mirror_interaction.input_ray_pickable or not mirror_interaction.is_in_group("mirror_interaction"):
		_fail("Original full-length mirror interaction area was lost")
		return
	if reflection_probe == null or (reflection_probe.reflection_mask & 2) == 0:
		_fail("Bedroom reflection probe no longer captures the mirror's reflection layer")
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
	var shelf_triangles := 0
	for shelf_mesh in _mesh_instances(imported_shelf):
		for surface_index in range(shelf_mesh.mesh.get_surface_count()):
			var arrays: Array = shelf_mesh.mesh.surface_get_arrays(surface_index)
			if arrays.size() <= Mesh.ARRAY_VERTEX:
				continue
			var indices = arrays[Mesh.ARRAY_INDEX]
			if indices is PackedInt32Array and not indices.is_empty():
				shelf_triangles += int(indices.size() / 3)
			else:
				var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				shelf_triangles += int(vertices.size() / 3)
	if shelf_triangles <= 0 or shelf_triangles > 170000:
		_fail("Optimized bookshelf exceeds the mobile triangle budget: %d triangles" % shelf_triangles)
		return
	var shelf_collision := bookshelf_body.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shelf_collision == null or not (shelf_collision.shape is BoxShape3D):
		_fail("Optimized bookshelf replaced or lost the original collision body")
		return
	var fitted_shelf_size := (shelf_collision.shape as BoxShape3D).size
	if not fitted_shelf_size.is_equal_approx(Vector3(1.85, 1.22, 0.48)):
		_fail("Optimized bookshelf collider does not match its natural two-tier proportions: " + str(fitted_shelf_size))
		return
	for legacy_name in ["Carcass", "Shelf1", "Shelf2", "Shelf3", "Books"]:
		var legacy_visual := bookshelf_body.get_node_or_null(legacy_name)
		if legacy_visual is MeshInstance3D and (legacy_visual as MeshInstance3D).visible:
			_fail("Procedural bookshelf visual remains visible beside the imported model: " + legacy_name)
			return
	print("Optimized bookshelf smoke passed: %d triangles." % shelf_triangles)

	if not ResourceLoader.exists("res://assets/furniture/antique_book_stack_mobile_optimized.glb"):
		_fail("Committed optimized four-book GLB is missing")
		return
	if ResourceLoader.exists("res://assets/furniture/antique_book_stack_mobile_optimized.glb"):
		var book_stack := world.get_node_or_null("BedroomFurniture/Bookshelf/ImportedBookStack") as Node3D
		var bookshelf := world.get_node_or_null("BedroomFurniture/Bookshelf") as StaticBody3D
		if book_stack == null or bookshelf == null or book_stack.get_parent() != bookshelf:
			_fail("Imported antique book stack was not fitted to the original bookshelf")
			return
		var expected_book_stack_y := -0.06 if bookshelf.get_node_or_null("OptimizedBookshelfModel") != null else -0.445
		if absf(book_stack.position.y - expected_book_stack_y) > 0.001:
			_fail("Optimized book stack is not seated on the active lower shelf tier")
			return
		if not _validate_imported_geometry(book_stack, "Antique book stack"):
			_fail("Imported antique book stack geometry/UV/material validation failed")
			return
		var imported_book_triangles := 0
		for mesh_instance in _mesh_instances(book_stack):
			for surface_index in range(mesh_instance.mesh.get_surface_count()):
				var surface_arrays: Array = mesh_instance.mesh.surface_get_arrays(surface_index)
				if surface_arrays.size() <= Mesh.ARRAY_VERTEX:
					continue
				var surface_indices = surface_arrays[Mesh.ARRAY_INDEX]
				if surface_indices is PackedInt32Array and not surface_indices.is_empty():
					imported_book_triangles += int(surface_indices.size() / 3)
				else:
					var surface_vertices: PackedVector3Array = surface_arrays[Mesh.ARRAY_VERTEX]
					imported_book_triangles += int(surface_vertices.size() / 3)
		if imported_book_triangles > 110000:
			_fail("Imported antique book stack exceeds the mobile mesh budget: %d triangles" % imported_book_triangles)
			return
		for hidden_name in ["LowerBookA", "LowerBookB", "LowerBookC"]:
			var old_book := bookshelf.get_node_or_null(hidden_name) as MeshInstance3D
			if old_book != null and old_book.visible:
				_fail("Procedural lower-row placeholder remains visible beside the imported book stack")
				return
	else:
		_fail("Committed optimized book stack failed to instantiate")
		return

	# Validate every currently registered original room sound independently.
	# The dedicated imported-furniture smoke also checks the same player set.
	var audio_names := ["ambient", "footsteps", "wardrobe", "door_lock", "lamp_switch", "clock"]
	var audio_players: Dictionary = world.get("room_audio_players")
	for audio_name in audio_names:
		var audio_player := audio_players.get(audio_name) as AudioStreamPlayer
		if audio_player == null or not is_instance_valid(audio_player):
			_fail("Short room audio player was not created: " + audio_name)
			return
		if audio_player.stream == null:
			_fail("Short room audio stream failed to load: " + audio_name)
			return
		if audio_name == "footsteps":
			world.call("_play_footstep")
		elif audio_name != "ambient":
			world.call("_play_room_sound", audio_name)
		if audio_name != "ambient" and not audio_player.playing:
			_fail("Original room sound did not enter playback: " + audio_name)
			return
	var ambient_player := audio_players.get("ambient") as AudioStreamPlayer
	if ambient_player == null or ambient_player.stream == null:
		_fail("Room ambience stream is missing")
		return
	if not ambient_player.playing:
		world.call("_start_room_ambience")
		if not ambient_player.playing:
			_fail("Room ambience did not enter playback")
			return
	print("Room audio smoke passed: all five original/current runtime players entered playback.")

	# Exact interaction bounds are now calculated from imported visible meshes at
	# runtime and validated by furniture_interaction_bounds_smoke.gd.
	print("Imported bedroom furniture smoke test passed: bed, nightstand, desk/chair, lamp geometry/materials, original collisions and interactions.")
	world.queue_free()
	await process_frame
	quit(0)

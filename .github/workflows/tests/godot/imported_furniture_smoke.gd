extends SceneTree


var _test_world: Node3D


func _initialize() -> void:
	call_deferred("_run_imported_furniture_smoke_test")


func _fail(message: String) -> void:
	push_error("Imported furniture smoke test failed: " + message)
	if is_instance_valid(_test_world):
		_test_world.free()
		_test_world = null
	quit(1)


func _mesh_vertex_count(mesh_instance: MeshInstance3D) -> int:
	if mesh_instance == null or not (mesh_instance.mesh is ArrayMesh):
		return 0
	var total := 0
	var mesh := mesh_instance.mesh as ArrayMesh
	for surface_index in range(mesh.get_surface_count()):
		var arrays: Array = mesh.surface_get_arrays(surface_index)
		if typeof(arrays[Mesh.ARRAY_VERTEX]) == TYPE_PACKED_VECTOR3_ARRAY:
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			total += vertices.size()
	return total


func _mesh_triangle_count(mesh_instance: MeshInstance3D) -> int:
	if mesh_instance == null or not (mesh_instance.mesh is ArrayMesh):
		return 0
	var total := 0
	var mesh := mesh_instance.mesh as ArrayMesh
	for surface_index in range(mesh.get_surface_count()):
		var arrays: Array = mesh.surface_get_arrays(surface_index)
		if arrays.size() > Mesh.ARRAY_INDEX and typeof(arrays[Mesh.ARRAY_INDEX]) == TYPE_PACKED_INT32_ARRAY:
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			total += int(indices.size() / 3)
		elif typeof(arrays[Mesh.ARRAY_VERTEX]) == TYPE_PACKED_VECTOR3_ARRAY:
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			total += int(vertices.size() / 3)
	return total


func _mesh_has_matching_uvs(mesh_instance: MeshInstance3D) -> bool:
	if mesh_instance == null or not (mesh_instance.mesh is ArrayMesh):
		return false
	var mesh := mesh_instance.mesh as ArrayMesh
	var found_uvs := false
	for surface_index in range(mesh.get_surface_count()):
		var arrays: Array = mesh.surface_get_arrays(surface_index)
		if arrays.size() <= Mesh.ARRAY_TEX_UV or typeof(arrays[Mesh.ARRAY_TEX_UV]) != TYPE_PACKED_VECTOR2_ARRAY:
			return false
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		if vertices.size() != uvs.size():
			return false
		found_uvs = true
	return found_uvs


func _mesh_has_normals(mesh_instance: MeshInstance3D) -> bool:
	if mesh_instance == null or not (mesh_instance.mesh is ArrayMesh):
		return false
	var mesh := mesh_instance.mesh as ArrayMesh
	var found_normals := false
	for surface_index in range(mesh.get_surface_count()):
		var arrays: Array = mesh.surface_get_arrays(surface_index)
		if arrays.size() <= Mesh.ARRAY_NORMAL or typeof(arrays[Mesh.ARRAY_NORMAL]) != TYPE_PACKED_VECTOR3_ARRAY:
			return false
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		if vertices.size() != normals.size():
			return false
		found_normals = true
	return found_normals


func _mesh_has_surface_material(mesh_instance: MeshInstance3D) -> bool:
	if mesh_instance == null or not (mesh_instance.mesh is ArrayMesh):
		return false
	var mesh := mesh_instance.mesh as ArrayMesh
	if mesh.get_surface_count() == 0:
		return false
	for surface_index in range(mesh.get_surface_count()):
		if mesh.surface_get_material(surface_index) == null:
			return false
	return true


func _global_mesh_bounds(mesh_instance: MeshInstance3D) -> AABB:
	var local_bounds: AABB = mesh_instance.get_aabb()
	var first_point: Vector3 = mesh_instance.global_transform * local_bounds.get_endpoint(0)
	var minimum := first_point
	var maximum := first_point
	for corner_index in range(1, 8):
		var point: Vector3 = mesh_instance.global_transform * local_bounds.get_endpoint(corner_index)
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


func _global_bounds_center_x(mesh_instance: MeshInstance3D) -> float:
	var bounds := _global_mesh_bounds(mesh_instance)
	return bounds.position.x + bounds.size.x * 0.5


func _run_imported_furniture_smoke_test() -> void:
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

	# The door casing is fixed, while the separate leaf stays under the original hinge.
	var door_root := world.get_node_or_null("BedroomFurniture/RearDoor") as Node3D
	var hinge := world.get_node_or_null("BedroomFurniture/RearDoor/Hinge") as Node3D
	var frame := world.get_node_or_null("BedroomFurniture/RearDoor/ImportedRearDoorFrame") as MeshInstance3D
	var leaf := world.get_node_or_null("BedroomFurniture/RearDoor/Hinge/ImportedRearDoorLeaf") as MeshInstance3D
	var door_body := world.get_node_or_null("BedroomFurniture/RearDoor/Hinge/DoorBody") as StaticBody3D
	var door_collision := world.get_node_or_null("BedroomFurniture/RearDoor/Hinge/DoorBody/CollisionShape3D") as CollisionShape3D
	var door_area := world.get_node_or_null("BedroomFurniture/RearDoor/DoorInteraction") as Area3D
	if door_root == null or hinge == null or frame == null or leaf == null:
		_fail("Imported door frame/leaf or original hinge hierarchy is missing")
		return
	if _mesh_vertex_count(frame) == 0 or _mesh_vertex_count(leaf) == 0:
		_fail("Imported door frame or moving leaf has no renderable vertices")
		return
	if _mesh_vertex_count(frame) > 50000 or _mesh_vertex_count(leaf) > 60000:
		_fail("Door frame/leaf vertex buffers were not compacted to their used geometry")
		return
	if _mesh_triangle_count(frame) != 36579 or _mesh_triangle_count(leaf) != 51468:
		_fail("Door frame/leaf partition no longer covers the expected 88,047 source triangles")
		return
	if not _mesh_has_matching_uvs(frame) or not _mesh_has_matching_uvs(leaf):
		_fail("Door split lost or mismatched the imported texture coordinates")
		return
	if not _mesh_has_surface_material(frame) or not _mesh_has_surface_material(leaf):
		_fail("Door split did not preserve the imported PBR surface materials")
		return
	if frame.get_parent() != door_root or leaf.get_parent() != hinge:
		_fail("Door casing and moving leaf are attached to the wrong transforms")
		return
	if door_body == null or door_collision == null or door_collision.shape == null or door_area == null:
		_fail("Original door collision body or interaction area was removed")
		return
	if not door_area.input_ray_pickable or not door_area.is_in_group("door_interaction"):
		_fail("DoorInteraction is no longer ray-pickable or in its interaction group")
		return
	var door_box := door_collision.shape as BoxShape3D
	var leaf_local_bounds := leaf.get_aabb()
	if door_box == null or not door_box.size.is_equal_approx(leaf_local_bounds.size):
		_fail("Door collision box extents do not match the imported leaf geometry")
		return
	if door_collision.position.length() > 0.001:
		_fail("Door collider child offset must stay zero; the owning body carries the measured leaf-centre offset")
		return
	var imported_leaf_world_bounds := _global_mesh_bounds(leaf)
	if (door_body.global_position - imported_leaf_world_bounds.get_center()).length() > 0.025:
		_fail("Door collision body is not centred on the imported leaf geometry")
		return
	# The rear wall header marks the centre of the actual door opening. The
	# imported leaf and its collider must align with it after parent scaling.
	var door_header := world.get_node_or_null("Room/DoorHeader") as StaticBody3D
	if door_header == null:
		_fail("Rear wall door header is missing; cannot validate door alignment")
		return
	var header_mesh := door_header.get_node_or_null("Mesh") as MeshInstance3D
	var left_wall_mesh := world.get_node_or_null("Room/BackWallLeft/Mesh") as MeshInstance3D
	var right_wall_mesh := world.get_node_or_null("Room/BackWallRight/Mesh") as MeshInstance3D
	if header_mesh == null or left_wall_mesh == null or right_wall_mesh == null:
		_fail("Rear wall segments or header mesh are missing")
		return
	var header_bounds := _global_mesh_bounds(header_mesh)
	var left_wall_bounds := _global_mesh_bounds(left_wall_mesh)
	var right_wall_bounds := _global_mesh_bounds(right_wall_mesh)
	if absf((left_wall_bounds.position.x + left_wall_bounds.size.x) - header_bounds.position.x) > 0.002:
		_fail("Left rear wall does not meet the door header edge")
		return
	if absf((header_bounds.position.x + header_bounds.size.x) - right_wall_bounds.position.x) > 0.002:
		_fail("Right rear wall does not meet the door header edge")
		return
	var imported_frame_width_x := _global_mesh_bounds(frame).size.x
	if absf(imported_frame_width_x - header_bounds.size.x) > 0.04:
		_fail("Door frame width does not fill the rear wall opening (frame=%.3f m, opening=%.3f m)" % [
			imported_frame_width_x,
			header_bounds.size.x
		])
		return
	# Validate all three axes of the fixed door frame against the measured
	# aperture, not just its width. The wall header's lower edge is the opening
	# top, and the rear wall's lower edge is the opening bottom.
	var frame_bounds := _global_mesh_bounds(frame)
	var opening_bottom_y := left_wall_bounds.position.y
	var opening_top_y := header_bounds.position.y
	var frame_center := frame_bounds.position + frame_bounds.size * 0.5
	var expected_frame_center := Vector3(
		door_header.global_position.x,
		(opening_bottom_y + opening_top_y) * 0.5,
		door_header.global_position.z
	)
	if absf(frame_bounds.position.y - opening_bottom_y) > 0.01 or absf(frame_bounds.position.y + frame_bounds.size.y - opening_top_y) > 0.01:
		_fail("Imported door frame does not meet the wall opening floor/header edges")
		return
	if absf(frame_bounds.size.z - 0.16) > 0.01 or (frame_center - expected_frame_center).length() > 0.01:
		_fail("Imported door frame is offset from the measured aperture centre or depth")
		return

	var opening_center_x := door_header.global_position.x
	var imported_leaf_center_x := _global_bounds_center_x(leaf)
	var collider_center_x := door_collision.global_position.x
	if absf(imported_leaf_center_x - opening_center_x) > 0.025:
		_fail("Imported door leaf is horizontally offset from the wall opening by %.3f m" % (imported_leaf_center_x - opening_center_x))
		return
	if absf(collider_center_x - opening_center_x) > 0.025:
		_fail("Door collider is horizontally offset from the wall opening by %.3f m" % (collider_center_x - opening_center_x))
		return
	if absf(door_area.global_position.x - opening_center_x) > 0.04:
		_fail("Door interaction area is no longer centred on the opening")
		return
	for legacy_path in ["Frame", "Hinge/Panel", "Hinge/Handle"]:
		var legacy_visual := door_root.get_node_or_null(legacy_path) as MeshInstance3D
		if legacy_visual != null and legacy_visual.visible:
			_fail("Legacy door visual remains visible: " + legacy_path)
			return

	# The rear door remains locked, but the restored original keys recording
	# is the matching mechanical handle/lock sound and must play on interaction.
	var room_audio_players: Dictionary = world.get("room_audio_players")
	world.call("_interact_with_locked_door")
	var door_audio := room_audio_players.get("door_lock") as AudioStreamPlayer
	if door_audio == null or not is_instance_valid(door_audio):
		_fail("Locked-door interaction has no dedicated door-lock audio player")
		return
	if door_audio.stream == null:
		_fail("Original keys/door-lock recording failed to load")
		return
	if not door_audio.playing:
		_fail("Locked-door interaction did not start the original keys/door-lock recording")
		return
	await create_timer(0.10).timeout
	if bool(world.get("door_is_open")) or absf(hinge.rotation.y) > 0.02:
		_fail("Rear door became openable; it must remain permanently locked")
		return

	# Exercise only the short clips that match their runtime interactions.
	var required_room_sounds := [
		"ambient", "footsteps", "wardrobe", "lamp_switch", "clock"
	]
	for audio_name in required_room_sounds:
		var audio_player := room_audio_players.get(audio_name) as AudioStreamPlayer
		if audio_player == null or not is_instance_valid(audio_player):
			_fail("Room sound player was not created: " + audio_name)
			return
		if audio_player.stream == null:
			_fail("Room sound stream failed to load: " + audio_name)
			return
		if audio_player.bus != "Master" or audio_player.stream_paused:
			_fail("Room sound player has an invalid bus or remains paused: " + audio_name)
			return
		if audio_name == "ambient":
			world.call("_start_room_ambience")
		elif audio_name == "footsteps":
			world.call("_play_footstep")
		else:
			world.call("_play_room_sound", audio_name)
		if not audio_player.playing:
			_fail("Room sound did not enter playback in the running scene: " + audio_name)
			return
		audio_player.stop()
	print("Room audio runtime smoke passed: all five original/current runtime players entered playback.")
	# The clock keeps its original textured case/dial and only separates the three
	# pointers into independently animated meshes.
	var wall_clock := world.get_node_or_null("BedroomFurniture/WallClock") as MeshInstance3D
	var hour_pivot := world.get_node_or_null("BedroomFurniture/WallClock/ClockHands/HourHandPivot") as Node3D
	var minute_pivot := world.get_node_or_null("BedroomFurniture/WallClock/ClockHands/MinuteHandPivot") as Node3D
	var second_pivot := world.get_node_or_null("BedroomFurniture/WallClock/ClockHands/SecondHandPivot") as Node3D
	var hands_root := world.get_node_or_null("BedroomFurniture/WallClock/ClockHands") as Node3D
	var hour_mesh := world.get_node_or_null("BedroomFurniture/WallClock/ClockHands/HourHandPivot/ImportedHourHand") as MeshInstance3D
	var minute_mesh := world.get_node_or_null("BedroomFurniture/WallClock/ClockHands/MinuteHandPivot/ImportedMinuteHand") as MeshInstance3D
	var second_mesh := world.get_node_or_null("BedroomFurniture/WallClock/ClockHands/SecondHandPivot/ImportedSecondHand") as MeshInstance3D
	var clock_area := world.get_node_or_null("BedroomFurniture/ClockInteraction") as Area3D
	if wall_clock == null or not (wall_clock.mesh is ArrayMesh):
		_fail("Original textured wall clock body did not load as an ArrayMesh")
		return
	if hour_pivot == null or minute_pivot == null or second_pivot == null or hands_root == null:
		_fail("Original clock hand pivots or shared hand root are missing")
		return
	if hour_mesh == null or minute_mesh == null or second_mesh == null:
		_fail("One or more imported clock pointer meshes are missing")
		return
	var body_triangles := _mesh_triangle_count(wall_clock)
	var hour_triangles := _mesh_triangle_count(hour_mesh)
	var minute_triangles := _mesh_triangle_count(minute_mesh)
	var second_triangles := _mesh_triangle_count(second_mesh)
	if body_triangles < 75000 or body_triangles > 85000:
		_fail("Textured clock body lost a significant portion of its original geometry: %d triangles" % body_triangles)
		return
	if hour_triangles < 300 or hour_triangles > 1500 or minute_triangles < 900 or minute_triangles > 2200 or second_triangles < 300 or second_triangles > 1500:
		_fail("Imported hour/minute/second hands were not separated into their expected geometry ranges: %d/%d/%d" % [hour_triangles, minute_triangles, second_triangles])
		return
	if hour_mesh.mesh == minute_mesh.mesh or hour_mesh.mesh == second_mesh.mesh or minute_mesh.mesh == second_mesh.mesh:
		_fail("Clock hands must each use their own independent mesh resource")
		return
	for pointer_mesh in [hour_mesh, minute_mesh, second_mesh]:
		if not _mesh_has_matching_uvs(pointer_mesh) or not _mesh_has_normals(pointer_mesh) or not _mesh_has_surface_material(pointer_mesh):
			_fail("An imported clock pointer lost its UVs, normals, or source material")
			return
	if not _mesh_has_matching_uvs(wall_clock) or not _mesh_has_normals(wall_clock) or not _mesh_has_surface_material(wall_clock):
		_fail("Textured clock body lost UVs, smooth normals, or the imported PBR material")
		return
	var clock_material := wall_clock.get_active_material(0) as StandardMaterial3D
	if clock_material == null or clock_material.albedo_texture == null or clock_material.normal_texture == null:
		_fail("Clock body did not retain its embedded base-color and normal textures")
		return
	if clock_material.metallic > 0.01 or clock_material.roughness < 0.75 or clock_material.emission_enabled or clock_material.emission_energy_multiplier > 0.001:
		_fail("Imported clock must be readable through brightened PBR albedo, without any emission")
		return
	if clock_material.albedo_color.r < 0.90 or clock_material.albedo_color.g < 0.84 or clock_material.albedo_color.b < 0.74:
		_fail("Imported clock material albedo was not lifted enough for mobile readability")
		return
	if wall_clock.material_override != null:
		_fail("Legacy DarkWood material override is hiding the imported clock's own PBR surface")
		return
	var clock_bounds := wall_clock.get_aabb()
	if clock_bounds.size.x < 1.0 or clock_bounds.size.z < 1.0 or clock_bounds.size.y < 0.10:
		_fail("Imported clock body bounds are too small or have lost its rim depth")
		return
	if hands_root.position.length() > 0.001:
		_fail("Imported clock pointer mesh pivots must share the source dial's centre and depth")
		return
	if absf(hour_pivot.rotation_degrees.y - 25.0) > 0.1 or absf(minute_pivot.rotation_degrees.y + 60.0) > 0.1 or absf(second_pivot.rotation_degrees.y) > 0.1:
		_fail("Clock hands no longer start at the authored 11:10 reference position")
		return
	if hour_mesh.get_parent() != hour_pivot or minute_mesh.get_parent() != minute_pivot or second_mesh.get_parent() != second_pivot:
		_fail("Imported clock hands are not children of their independent animation pivots")
		return
	if clock_area == null or not clock_area.input_ray_pickable or not clock_area.is_in_group("clock_interaction"):
		_fail("Original ClockInteraction area or interaction group was lost")
		return
	if not wall_clock.scale.is_equal_approx(Vector3(0.72, 0.72, 0.72)) or absf(wall_clock.position.y - 2.05) > 0.001:
		_fail("Wall clock must fit below the ceiling instead of appearing suspended through the roof")
		return
	var clock_top_y := wall_clock.position.y + 0.575 * wall_clock.scale.y
	if clock_top_y > 2.55:
		_fail("Imported clock protrudes into the ceiling: top Y=%.3f m" % clock_top_y)
		return
	if wall_clock.get_node_or_null("ClockAccentLight") != null:
		_fail("Clock face must not use a local accent light to fake material brightness")
		return
	for legacy_path in ["ClockFace", "ClockHands/HourHandPivot/HourHand", "ClockHands/MinuteHandPivot/MinuteHand", "ClockHands/SecondHandPivot/SecondHand"]:
		var legacy_visual := wall_clock.get_node_or_null(legacy_path) as MeshInstance3D
		if legacy_visual != null and legacy_visual.visible:
			_fail("Legacy placeholder clock geometry remains visible: " + legacy_path)
			return

	# The optimized GLB must provide independent ornate-frame and mirror-pane meshes.
	# The pane receives the existing opaque reflective material and remains on the
	# reflection-only layer; the probe must not sample its own mirror surface.
	# Resolve imported GLB nodes recursively: Godot's GLTF importer may insert
	# transform-wrapper nodes between the imported root and named mesh children.
	var mirror_root := world.find_child("FullLengthMirror", true, false) as Node3D
	var mirror_fit: Node3D
	var imported_mirror: Node3D
	var mirror_frame: MeshInstance3D
	var mirror_glass: MeshInstance3D
	var legacy_frame: MeshInstance3D
	var legacy_glass: MeshInstance3D
	if mirror_root != null:
		mirror_fit = mirror_root.find_child("OptimizedMirrorFit", true, false) as Node3D
		legacy_frame = mirror_root.find_child("Frame", true, false) as MeshInstance3D
		legacy_glass = mirror_root.find_child("Glass", true, false) as MeshInstance3D
	if mirror_fit != null:
		imported_mirror = mirror_fit.find_child("OptimizedFullLengthMirrorModel", true, false) as Node3D
	if imported_mirror != null:
		mirror_frame = imported_mirror.find_child("OrnateFrame", true, false) as MeshInstance3D
		mirror_glass = imported_mirror.find_child("MirrorGlassSurface", true, false) as MeshInstance3D
		# Frame-only optimized GLBs receive a separate generated pane at runtime.
		if mirror_glass == null:
			mirror_glass = imported_mirror.find_child("GeneratedMirrorGlassSurface", true, false) as MeshInstance3D
	var reflection_probe := world.find_child("BedroomReflectionProbe", true, false) as ReflectionProbe
	var mirror_interaction := world.find_child("MirrorInteraction", true, false) as Area3D
	var missing_mirror_nodes: Array[String] = []
	if mirror_root == null:
		missing_mirror_nodes.append("FullLengthMirror")
	if mirror_fit == null:
		missing_mirror_nodes.append("OptimizedMirrorFit")
	if imported_mirror == null:
		missing_mirror_nodes.append("OptimizedFullLengthMirrorModel")
	if mirror_frame == null:
		missing_mirror_nodes.append("OrnateFrame")
	if mirror_glass == null:
		missing_mirror_nodes.append("MirrorGlassSurface")
	if legacy_frame == null:
		missing_mirror_nodes.append("legacy Frame")
	if legacy_glass == null:
		missing_mirror_nodes.append("legacy Glass")
	if reflection_probe == null:
		missing_mirror_nodes.append("BedroomReflectionProbe")
	if mirror_interaction == null:
		missing_mirror_nodes.append("MirrorInteraction")
	if not missing_mirror_nodes.is_empty():
		_fail("Imported mirror nodes missing from scene tree: " + ", ".join(missing_mirror_nodes))
		return
	if mirror_frame.mesh == null or mirror_glass.mesh == null or mirror_frame.mesh == mirror_glass.mesh:
		_fail("Optimized mirror frame and reflective pane must use separate meshes")
		return
	var mirror_frame_triangles := _mesh_triangle_count(mirror_frame)
	var mirror_pane_triangles := _mesh_triangle_count(mirror_glass)
	if mirror_frame_triangles < 150000 or mirror_frame_triangles > 200000:
		_fail("Optimized ornate frame triangle count is outside the expected 150k–200k budget: %d" % mirror_frame_triangles)
		return
	var generated_mirror_pane := mirror_glass.name == "GeneratedMirrorGlassSurface"
	if generated_mirror_pane:
		if mirror_pane_triangles != 12:
			_fail("Generated mirror pane should use a simple 12-triangle box, got %d" % mirror_pane_triangles)
			return
	elif mirror_pane_triangles < 1000 or mirror_pane_triangles > 10000:
		_fail("Imported mirror pane is missing or unexpectedly dense: %d triangles" % mirror_pane_triangles)
		return
	var mirror_material := mirror_glass.material_override as StandardMaterial3D
	var frame_material := mirror_frame.get_active_material(0) as StandardMaterial3D
	if frame_material == null or frame_material == mirror_material:
		_fail("Ornate frame did not retain its separately imported PBR material")
		return
	if frame_material.albedo_texture == null or frame_material.normal_texture == null:
		_fail("Ornate frame lost its embedded base-color or normal texture during GLB import")
		return
	if legacy_frame == null or legacy_glass == null or legacy_frame.visible or legacy_glass.visible:
		_fail("Legacy placeholder mirror geometry must be hidden after the imported asset loads")
		return
	if mirror_material == null or mirror_material.metallic < 0.90 or mirror_material.roughness > 0.15 or mirror_material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		_fail("Imported mirror pane is not using the opaque reflective mirror material")
		return
	if mirror_glass.layers != 2 or mirror_glass.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		_fail("Mirror pane must be isolated on layer 2 and must not cast a shadow")
		return
	if absf(mirror_fit.scale.x - mirror_fit.scale.y) > 0.001 or absf(mirror_fit.scale.y - mirror_fit.scale.z) > 0.001:
		_fail("Ornate mirror must use uniform scaling to preserve its proportions")
		return
	var fitted_bounds := mirror_frame.get_aabb()
	if absf(fitted_bounds.size.y * mirror_fit.scale.y - 2.04) > 0.03:
		_fail("Optimized mirror height does not match the original scene envelope")
		return
	if not mirror_interaction.is_in_group("mirror_interaction"):
		_fail("Mirror interaction group was not preserved")
		return
	if reflection_probe.cull_mask != 1 or reflection_probe.reflection_mask != 2 or reflection_probe.update_mode != ReflectionProbe.UPDATE_ONCE:
		_fail("Mirror reflection probe layers/update mode are not configured to avoid self-reflection")
		return

	# Crossing 360 degrees must preserve the optimized model's baked second-hand
	# rest angle instead of wrapping to world angle zero.
	var expected_angles := {"hour": 25.0, "minute": -60.0, "second": 0.0}
	world.set("clock_event_completed", true)
	second_pivot.rotation_degrees.y = expected_angles.second + 359.95
	await create_timer(0.08).timeout
	var wrapped_second_angle := second_pivot.rotation_degrees.y
	if wrapped_second_angle < expected_angles.second - 0.5 or wrapped_second_angle > expected_angles.second + 2.0:
		_fail("Clock second hand jumped to the wrong angle when crossing 360 degrees")
		return

	world.queue_free()
	await process_frame
	print("Imported furniture smoke test passed: door split/hinge animation/collision, articulated clock, textured optimized mirror frame, independent reflective pane, and interaction areas.")
	quit(0)

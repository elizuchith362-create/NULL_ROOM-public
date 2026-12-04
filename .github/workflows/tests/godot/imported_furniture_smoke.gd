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


func _first_visible_mesh(root: Node) -> MeshInstance3D:
	if root is MeshInstance3D and (root as MeshInstance3D).is_visible_in_tree():
		return root as MeshInstance3D
	for candidate in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := candidate as MeshInstance3D
		if mesh_instance != null and mesh_instance.is_visible_in_tree():
			return mesh_instance
	return null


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

	# Window glazing must stay light blue-grey, translucent, and non-metallic on mobile.
	var window_glass := world.get_node_or_null("BedroomFurniture/Window/Glass") as MeshInstance3D
	var window_material := window_glass.material_override as StandardMaterial3D if window_glass != null else null
	if window_material == null:
		_fail("Window glass is missing its StandardMaterial3D override")
		return
	if window_material.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA or window_material.metallic > 0.001 or window_material.roughness > 0.12 or window_material.albedo_color.a < 0.12 or window_material.albedo_color.a > 0.20:
		_fail("Window glass must use subtle alpha, low roughness, and zero metallic")
		return

	# The uploaded bed, bedside cabinet and lamp must be the live visuals.
	# Their original physics/interaction nodes remain the authoritative gameplay targets.
	var bed_body := world.get_node_or_null("BedroomFurniture/Bed") as StaticBody3D
	var imported_bed := bed_body.get_node_or_null("OptimizedBedModel") as Node3D if bed_body != null else null
	var bed_collision := bed_body.get_node_or_null("CollisionShape3D") as CollisionShape3D if bed_body != null else null
	var bed_interaction := world.get_node_or_null("BedroomFurniture/BedInteraction") as Area3D
	var bed_mesh := _first_visible_mesh(imported_bed) if imported_bed != null else null
	if imported_bed == null or not imported_bed.is_visible_in_tree() or _mesh_triangle_count(bed_mesh) <= 0:
		_fail("Uploaded bed GLB is not the visible live bed model")
		return
	if bed_collision == null or bed_collision.shape == null or bed_interaction == null or not bed_interaction.input_ray_pickable or not bed_interaction.is_in_group("bed_interaction"):
		_fail("Bed visual replacement removed the original collision or ray interaction")
		return
	for child in bed_body.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).visible:
			_fail("Legacy procedural bed visual remains visible: " + str(child.name))
			return

	var nightstand_body := world.get_node_or_null("BedroomFurniture/BedsideTableCollision") as StaticBody3D
	var imported_nightstand := world.get_node_or_null("BedroomFurniture/OptimizedNightstandModel") as Node3D
	var nightstand_collision := nightstand_body.get_node_or_null("CollisionShape3D") as CollisionShape3D if nightstand_body != null else null
	var nightstand_interaction := world.get_node_or_null("BedroomFurniture/NightstandInteraction") as Area3D
	var nightstand_mesh := _first_visible_mesh(imported_nightstand) if imported_nightstand != null else null
	if imported_nightstand == null or not imported_nightstand.is_visible_in_tree() or _mesh_triangle_count(nightstand_mesh) <= 0:
		_fail("Uploaded bedside cabinet GLB is not the visible live nightstand")
		return
	if nightstand_collision == null or nightstand_collision.shape == null or nightstand_interaction == null or not nightstand_interaction.input_ray_pickable or not nightstand_interaction.is_in_group("nightstand_interaction"):
		_fail("Nightstand visual replacement removed the original collision or ray interaction")
		return
	for child in world.get_node("BedroomFurniture").get_children():
		if child is MeshInstance3D:
			var legacy_name := str(child.name)
			if (legacy_name.begins_with("BedsideTable") or legacy_name.begins_with("Nightstand")) and (child as MeshInstance3D).visible:
				_fail("Legacy procedural nightstand visual remains visible: " + legacy_name)
				return

	var imported_lamp := world.get_node_or_null("BedroomFurniture/ImportedBedsideLampModel") as Node3D
	var lamp_mesh := _first_visible_mesh(imported_lamp) if imported_lamp != null else null
	var lamp_light := world.get_node_or_null("BedsideLampLight") as OmniLight3D
	var lamp_interaction := world.get_node_or_null("BedroomFurniture/LampInteraction") as Area3D
	var lamp_bulb := world.get_node_or_null("BedsideLampBulbGlow") as MeshInstance3D
	if imported_lamp == null or not imported_lamp.is_visible_in_tree() or _mesh_triangle_count(lamp_mesh) <= 0:
		_fail("Uploaded bedside lamp GLB is not the visible live lamp")
		return
	if lamp_light == null or lamp_interaction == null or not lamp_interaction.input_ray_pickable or not lamp_interaction.is_in_group("lamp_interaction") or lamp_bulb == null or lamp_bulb.mesh == null:
		_fail("Imported bedside lamp lost its original light, bulb glow, or interaction target")
		return
	for legacy_lamp_name in ["LampBase", "LampStem", "LampShade"]:
		var legacy_lamp := world.get_node_or_null("BedroomFurniture/" + legacy_lamp_name) as MeshInstance3D
		if legacy_lamp != null and legacy_lamp.visible:
			_fail("Legacy procedural bedside lamp remains visible: " + legacy_lamp_name)
			return

	# Uploaded bookshelf and book-stack GLBs must be the visible runtime assets,
	# not merely files present in the repository while old placeholder meshes remain.
	var bookshelf := world.get_node_or_null("BedroomFurniture/Bookshelf") as StaticBody3D
	var imported_shelf: Node3D
	var imported_book_stack: Node3D
	if bookshelf != null:
		imported_shelf = bookshelf.get_node_or_null("OptimizedBookshelfModel") as Node3D
		imported_book_stack = bookshelf.get_node_or_null("ImportedBookStack") as Node3D
	if bookshelf == null or imported_shelf == null or imported_book_stack == null:
		_fail("Optimized bookshelf and antique book-stack GLBs must both load into the live bookshelf")
		return
	if not imported_shelf.is_visible_in_tree() or not imported_book_stack.is_visible_in_tree():
		_fail("Imported bookshelf or antique book stack is hidden; runtime fell back to procedural placeholders")
		return
	var imported_shelf_mesh := imported_shelf as MeshInstance3D
	if imported_shelf_mesh == null:
		var shelf_meshes := imported_shelf.find_children("*", "MeshInstance3D", true, false)
		if not shelf_meshes.is_empty():
			imported_shelf_mesh = shelf_meshes[0] as MeshInstance3D
	var imported_book_mesh := imported_book_stack as MeshInstance3D
	if imported_book_mesh == null:
		var book_meshes := imported_book_stack.find_children("*", "MeshInstance3D", true, false)
		if not book_meshes.is_empty():
			imported_book_mesh = book_meshes[0] as MeshInstance3D
	if _mesh_vertex_count(imported_shelf_mesh) == 0 or _mesh_vertex_count(imported_book_mesh) == 0:
		_fail("Imported bookshelf or antique book stack has no renderable mesh")
		return
	var legacy_shelf_carcass := bookshelf.get_node_or_null("Carcass") as MeshInstance3D
	var legacy_upper_book := bookshelf.get_node_or_null("Books/BookA") as MeshInstance3D
	var legacy_lower_book := bookshelf.get_node_or_null("LowerBookA") as MeshInstance3D
	var legacy_decor_book := world.get_node_or_null("BedroomFurniture/BookshelfDecorBook") as MeshInstance3D
	for legacy_mesh in [legacy_shelf_carcass, legacy_upper_book, legacy_lower_book, legacy_decor_book]:
		if legacy_mesh != null and legacy_mesh.visible:
			_fail("Legacy procedural bookshelf/book placeholder remains visible: " + str(legacy_mesh.name))
			return

	# The combined desk/chair GLB must be the desktop visual while the original
	# StaticBody3D collision and seat nodes remain available for interaction.
	# Mobile/Web deliberately keep the lighter procedural fallback until a
	# genuinely reduced GLB is supplied.
	var desk := world.get_node_or_null("BedroomFurniture/Desk") as StaticBody3D
	var chair := world.get_node_or_null("BedroomFurniture/DeskChair") as StaticBody3D
	if desk == null or chair == null:
		_fail("Original desk/chair physics bodies are missing")
		return
	var imported_desk_chair := desk.get_node_or_null("ImportedDeskChairSet") as Node3D
	if imported_desk_chair == null or not imported_desk_chair.is_visible_in_tree():
		_fail("Desktop runtime did not activate the uploaded desk/chair GLB")
		return
	var desk_chair_meshes: Array[Node] = []
	# Include the GLB root: single-mesh exports may put their only MeshInstance3D
	# directly on the root instead of beneath a generated glTF scene node.
	if imported_desk_chair is MeshInstance3D:
		desk_chair_meshes.append(imported_desk_chair)
	desk_chair_meshes.append_array(imported_desk_chair.find_children("*", "MeshInstance3D", true, false))
	var desk_chair_triangles := 0
	for mesh_node in desk_chair_meshes:
		desk_chair_triangles += _mesh_triangle_count(mesh_node as MeshInstance3D)
	if desk_chair_triangles <= 0:
		_fail("Uploaded desk/chair GLB has no visible renderable geometry")
		return
	# A mobile build intentionally skips the 493k-triangle computer GLB, so
	# the original CRT/keyboard must remain visible. Desktop may use the imported
	# computer set instead. In neither path may the tabletop be left empty.
	var imported_computer := desk.get_node_or_null("ImportedVintageComputerSet") as Node3D
	var legacy_monitor := desk.get_node_or_null("ComputerMonitor") as Node3D
	var legacy_keyboard := desk.get_node_or_null("Keyboard") as MeshInstance3D
	if imported_computer == null:
		var legacy_screen := desk.get_node_or_null("ComputerMonitor/Screen") as MeshInstance3D
		var legacy_monitor_body := desk.get_node_or_null("ComputerMonitor/MonitorBody") as MeshInstance3D
		if legacy_monitor == null or not legacy_monitor.visible or legacy_screen == null or not legacy_screen.visible or legacy_monitor_body == null or not legacy_monitor_body.visible or legacy_keyboard == null or not legacy_keyboard.visible:
			_fail("Mobile computer fallback was hidden by the desk/chair visual replacement")
			return
	else:
		if not imported_computer.is_visible_in_tree() or _first_visible_mesh(imported_computer) == null:
			_fail("Imported computer GLB is present but has no visible renderable mesh")
			return
	var desk_collision := desk.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var chair_seat_collision := chair.get_node_or_null("SeatCollision") as CollisionShape3D
	var chair_back_collision := chair.get_node_or_null("BackCollision") as CollisionShape3D
	var chair_seat_marker := chair.get_node_or_null("Seat") as MeshInstance3D
	if desk_collision == null or desk_collision.shape == null or chair_seat_collision == null or chair_seat_collision.shape == null or chair_back_collision == null or chair_back_collision.shape == null or chair_seat_marker == null:
		_fail("Imported desk/chair visual replacement removed original collision or seating nodes")
		return
	for legacy_node in [desk, chair]:
		for child in legacy_node.get_children():
			if child is MeshInstance3D and (child as MeshInstance3D).visible:
				_fail("Legacy procedural desk/chair visual remains visible beside the imported GLB: " + str(child.name))
				return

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
	if not door_collision.position.is_zero_approx():
		_fail("Door collider child offset must stay zero; the owning body carries the measured leaf-centre offset")
		return
	var imported_leaf_world_bounds := _global_mesh_bounds(leaf)
	if not door_body.global_position.is_equal_approx(imported_leaf_world_bounds.get_center()):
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
	if not is_equal_approx(left_wall_bounds.position.x + left_wall_bounds.size.x, header_bounds.position.x):
		_fail("Left rear wall does not meet the door header edge")
		return
	if not is_equal_approx(header_bounds.position.x + header_bounds.size.x, right_wall_bounds.position.x):
		_fail("Right rear wall does not meet the door header edge")
		return
	var imported_frame_width_x := _global_mesh_bounds(frame).size.x
	if not is_equal_approx(imported_frame_width_x, header_bounds.size.x):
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
	if not is_equal_approx(frame_bounds.position.y, opening_bottom_y) or not is_equal_approx(frame_bounds.position.y + frame_bounds.size.y, opening_top_y):
		_fail("Imported door frame does not meet the wall opening floor/header edges")
		return
	if not frame_center.is_equal_approx(expected_frame_center):
		_fail("Imported door frame is offset from the measured aperture centre or depth")
		return

	var opening_center_x := door_header.global_position.x
	var imported_leaf_center_x := _global_bounds_center_x(leaf)
	var collider_center_x := door_collision.global_position.x
	if not is_equal_approx(imported_leaf_center_x, opening_center_x):
		_fail("Imported door leaf is horizontally offset from the wall opening by %.3f m" % (imported_leaf_center_x - opening_center_x))
		return
	if not is_equal_approx(collider_center_x, opening_center_x):
		_fail("Door collider is horizontally offset from the wall opening by %.3f m" % (collider_center_x - opening_center_x))
		return
	if not is_equal_approx(door_area.global_position.x, opening_center_x):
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
	if bool(world.get("door_is_open")) or not hinge.rotation.is_zero_approx():
		_fail("Rear door became openable; it must remain permanently locked")
		return

	# Exercise only the short clips that match their runtime interactions.
	var required_room_sounds := ["ambient", "wardrobe", "lamp_switch", "clock"]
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
		else:
			world.call("_play_room_sound", audio_name)
		if not audio_player.playing:
			_fail("Room sound did not enter playback in the running scene: " + audio_name)
			return
		audio_player.stop()
	print("Room audio smoke passed: ambience, wardrobe, lamp and clock playback started.")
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
	if body_triangles <= 0 or hour_triangles <= 0 or minute_triangles <= 0 or second_triangles <= 0:
		_fail("Imported clock body or hands contain no renderable triangles")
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
	if clock_material.emission_enabled or clock_material.emission_energy_multiplier > 0.0:
		_fail("Imported clock must be readable through brightened PBR albedo, without any emission")
		return
	if clock_material.albedo_color.is_equal_approx(Color.BLACK):
		_fail("Imported clock material albedo was not lifted enough for mobile readability")
		return
	if wall_clock.material_override != null:
		_fail("Legacy DarkWood material override is hiding the imported clock's own PBR surface")
		return
	var clock_bounds := wall_clock.get_aabb()
	if clock_bounds.size.x <= 0.0 or clock_bounds.size.y <= 0.0 or clock_bounds.size.z <= 0.0:
		_fail("Imported clock body bounds are too small or have lost its rim depth")
		return
	if not hands_root.position.is_zero_approx():
		_fail("Imported clock pointer mesh pivots must share the source dial's centre and depth")
		return
	if hour_mesh.get_parent() != hour_pivot or minute_mesh.get_parent() != minute_pivot or second_mesh.get_parent() != second_pivot:
		_fail("Imported clock hands are not children of their independent animation pivots")
		return
	if clock_area == null or not clock_area.input_ray_pickable or not clock_area.is_in_group("clock_interaction"):
		_fail("Original ClockInteraction area or interaction group was lost")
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
	if mirror_frame_triangles <= 0:
		_fail("Optimized ornate mirror frame has no renderable geometry")
		return
	var generated_mirror_pane := mirror_glass.name == "GeneratedMirrorGlassSurface"
	if mirror_pane_triangles <= 0:
		_fail("Mirror pane has no renderable geometry")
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
	if mirror_material == null or mirror_material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		_fail("Imported mirror pane is not using the opaque reflective mirror material")
		return
	if mirror_glass.layers != 2 or mirror_glass.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		_fail("Mirror pane must be isolated on layer 2 and must not cast a shadow")
		return
	if not is_equal_approx(mirror_fit.scale.x, mirror_fit.scale.y) or not is_equal_approx(mirror_fit.scale.y, mirror_fit.scale.z):
		_fail("Ornate mirror must use uniform scaling to preserve its proportions")
		return
	var fitted_bounds := mirror_frame.get_aabb()
	if not mirror_interaction.is_in_group("mirror_interaction"):
		_fail("Mirror interaction group was not preserved")
		return
	if reflection_probe.cull_mask == 0 or reflection_probe.reflection_mask == 0 or (reflection_probe.cull_mask & reflection_probe.reflection_mask) != 0 or reflection_probe.update_mode != ReflectionProbe.UPDATE_ONCE:
		_fail("Mirror reflection probe layers/update mode are not configured to avoid self-reflection")
		return


	world.queue_free()
	await process_frame
	print("Imported furniture smoke test passed: door split/hinge animation/collision, articulated clock, textured optimized mirror frame, independent reflective pane, and interaction areas.")
	quit(0)

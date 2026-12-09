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

	# Window glazing must be genuinely clear so the night view is visible through it.
	# The old 0.12-0.20 alpha band made the pane read as a grey opaque panel on Web/mobile.
	var window_glass := world.get_node_or_null("BedroomFurniture/Window/Glass") as MeshInstance3D
	var window_material := window_glass.material_override as StandardMaterial3D if window_glass != null else null
	if window_material == null:
		_fail("Window glass is missing its StandardMaterial3D override")
		return
	if window_material.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA or window_material.metallic > 0.001 or window_material.roughness > 0.12 or window_material.albedo_color.a > 0.06:
		_fail("Window glass must be nearly clear, low roughness, and non-metallic")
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
	var imported_shelf_mesh := _first_visible_mesh(imported_shelf)
	var imported_book_mesh := _first_visible_mesh(imported_book_stack)
	if imported_shelf_mesh == null or imported_book_mesh == null:
		_fail("Imported bookshelf or antique book stack has no visible MeshInstance3D in the live scene")
		return
	if _mesh_vertex_count(imported_shelf_mesh) == 0 or _mesh_vertex_count(imported_book_mesh) == 0:
		_fail("Imported bookshelf or antique book stack has no renderable mesh")
		return
	if not _mesh_has_matching_uvs(imported_shelf_mesh) or not _mesh_has_matching_uvs(imported_book_mesh):
		_fail("Imported bookshelf or antique book stack lost its UV-mapped material geometry")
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
	var chair := world.get_node_or_null("BedroomFurniture/ComputerChairMotionRoot/DeskChair") as StaticBody3D
	if chair == null:
		chair = world.get_node_or_null("BedroomFurniture/DeskChair") as StaticBody3D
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
	# The uploaded computer GLB must remain the visible live replacement on
	# every target, including mobile/Web; budget warnings must not hide it.
	var imported_computer := desk.get_node_or_null("ImportedVintageComputerSet") as Node3D
	var legacy_monitor := desk.get_node_or_null("ComputerMonitor") as Node3D
	var legacy_keyboard := desk.get_node_or_null("Keyboard") as MeshInstance3D
	if imported_computer == null or not imported_computer.is_visible_in_tree() or _first_visible_mesh(imported_computer) == null:
		_fail("Optimized computer GLB is not the visible live model on this target")
		return
	if legacy_monitor != null and legacy_monitor.visible:
		_fail("Legacy CRT remains visible on top of the optimized computer model")
		return
	var imported_crt_overlay := imported_computer.find_child("ImportedCRTGlassOverlay", true, false) as MeshInstance3D
	if imported_crt_overlay == null or imported_crt_overlay.mesh == null or _mesh_triangle_count(imported_crt_overlay) <= 0:
		_fail("Uploaded computer model loaded, but its extracted CRT glass surface is missing")
		return
	# Check nested legacy controls too; the direct-child keyboard assertion alone
	# missed meshes wrapped in imported/organizational Node3D parents.
	if legacy_keyboard != null and legacy_keyboard.is_visible_in_tree():
		_fail("Legacy keyboard remains visible beside the optimized computer model")
		return
	for legacy_input in desk.find_children("*", "Node3D", true, false):
		if imported_computer == legacy_input or imported_computer.is_ancestor_of(legacy_input):
			continue
		var legacy_input_name := str(legacy_input.name)
		if legacy_input_name == "Keyboard" or legacy_input_name == "Mouse" or legacy_input_name.begins_with("Key_") or legacy_input_name.begins_with("Mouse"):
			if legacy_input.is_visible_in_tree():
				_fail("Nested legacy keyboard/mouse visual remains visible: " + legacy_input_name)
				return
	var desk_collision := desk.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var chair_seat_collision := chair.get_node_or_null("SeatCollision") as CollisionShape3D
	var chair_back_collision := chair.get_node_or_null("BackCollision") as CollisionShape3D
	var chair_seat_marker := chair.get_node_or_null("Seat") as Marker3D
	if (
		desk_collision == null
		or desk_collision.shape == null
		or chair_seat_collision == null
		or chair_seat_collision.shape == null
		or chair_back_collision == null
		or chair_back_collision.shape == null
		or chair_seat_marker == null
		or not bool(chair_seat_marker.get_meta("non_visual_seat_anchor", false))
	):
		_fail("Imported desk/chair replacement must retain both collision bodies and the non-rendering Marker3D seat anchor")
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
	# Footsteps use two independent short WAV one-shots rather than clipped
	# fragments of the long ambience recording. Verify both variants actually play.
	for audio_name in ["footsteps_a", "footsteps_b"]:
		var step_player := room_audio_players.get(audio_name) as AudioStreamPlayer
		if step_player == null or not is_instance_valid(step_player) or step_player.stream == null:
			_fail("Alternating wooden footstep stream failed to load: " + audio_name)
			return
	world.call("_play_footstep")
	var first_step_variant := int(world.get("footstep_variant"))
	var first_step_key := "footsteps_a" if first_step_variant == 1 else "footsteps_b"
	var first_step_player := room_audio_players.get(first_step_key) as AudioStreamPlayer
	if first_step_player == null or not first_step_player.playing:
		_fail("First wooden footstep one-shot did not start")
		return
	world.call("_play_footstep")
	var second_step_variant := int(world.get("footstep_variant"))
	var second_step_key := "footsteps_a" if second_step_variant == 1 else "footsteps_b"
	var second_step_player := room_audio_players.get(second_step_key) as AudioStreamPlayer
	if second_step_variant == first_step_variant or second_step_player == null or not second_step_player.playing:
		_fail("Wooden footstep playback did not alternate between the two supplied recordings")
		return
	world.call("_stop_footstep_clip")
	print("Room audio smoke passed: ambience, interaction sounds, and alternating wooden footsteps started.")
	# The optimized clock GLB supplies the textured case/dial; original hand
	# meshes remain under their independent pivots so animation is preserved.
	var wall_clock := world.get_node_or_null("BedroomFurniture/WallClock") as MeshInstance3D
	var imported_clock_body := world.get_node_or_null("BedroomFurniture/WallClock/ImportedClockBody") as MeshInstance3D
	var hour_pivot := world.get_node_or_null("BedroomFurniture/WallClock/ClockHands/HourHandPivot") as Node3D
	var minute_pivot := world.get_node_or_null("BedroomFurniture/WallClock/ClockHands/MinuteHandPivot") as Node3D
	var second_pivot := world.get_node_or_null("BedroomFurniture/WallClock/ClockHands/SecondHandPivot") as Node3D
	var hands_root := world.get_node_or_null("BedroomFurniture/WallClock/ClockHands") as Node3D
	var hour_mesh := world.get_node_or_null("BedroomFurniture/WallClock/ClockHands/HourHandPivot/HourHand") as MeshInstance3D
	var minute_mesh := world.get_node_or_null("BedroomFurniture/WallClock/ClockHands/MinuteHandPivot/MinuteHand") as MeshInstance3D
	var second_mesh := world.get_node_or_null("BedroomFurniture/WallClock/ClockHands/SecondHandPivot/SecondHand") as MeshInstance3D
	var clock_area := world.get_node_or_null("BedroomFurniture/ClockInteraction") as Area3D
	if wall_clock == null or wall_clock.mesh != null or imported_clock_body == null:
		_fail("Optimized textured clock body was not mounted as a separate imported mesh")
		return
	if hour_pivot == null or minute_pivot == null or second_pivot == null or hands_root == null:
		_fail("Original clock hand pivots or shared hand root are missing")
		return
	if hour_mesh == null or minute_mesh == null or second_mesh == null:
		_fail("Original animated clock hand meshes are missing")
		return
	if imported_clock_body.mesh == null or imported_clock_body.mesh.get_surface_count() == 0:
		_fail("Optimized clock body contains no renderable surfaces")
		return
	for pointer_mesh in [hour_mesh, minute_mesh, second_mesh]:
		if pointer_mesh.mesh == null or pointer_mesh.mesh.get_surface_count() == 0 or not pointer_mesh.visible:
			_fail("An original animated clock hand is hidden or has no geometry")
			return
	if not _mesh_has_matching_uvs(imported_clock_body) or not _mesh_has_normals(imported_clock_body) or not _mesh_has_surface_material(imported_clock_body):
		_fail("Optimized textured clock body lost UVs, smooth normals, or its imported PBR material")
		return
	var clock_material := imported_clock_body.get_active_material(0) as StandardMaterial3D
	if clock_material == null or clock_material.albedo_texture == null or clock_material.normal_texture == null:
		_fail("Optimized clock body did not retain its embedded base-color and normal textures")
		return
	if clock_material.emission_enabled or clock_material.emission_energy_multiplier > 0.0:
		_fail("Imported clock must be readable through brightened PBR albedo, without any emission")
		return
	if clock_material.albedo_color.is_equal_approx(Color.BLACK):
		_fail("Imported clock material albedo was not lifted enough for mobile readability")
		return
	if wall_clock.material_override != null:
		_fail("Legacy DarkWood material override is hiding the optimized clock's own PBR surface")
		return
	var clock_bounds := imported_clock_body.get_aabb()
	if clock_bounds.size.x <= 0.0 or clock_bounds.size.y <= 0.0 or clock_bounds.size.z <= 0.0:
		_fail("Optimized clock body bounds are too small or have lost its rim depth")
		return
	if not hands_root.position.is_equal_approx(Vector3(0.0, 0.067, 0.0)):
		_fail("Original clock hand pivots are not positioned in front of the optimized dial")
		return
	if hour_mesh.get_parent() != hour_pivot or minute_mesh.get_parent() != minute_pivot or second_mesh.get_parent() != second_pivot:
		_fail("Original clock hands are not children of their independent animation pivots")
		return
	if clock_area == null or not clock_area.input_ray_pickable or not clock_area.is_in_group("clock_interaction"):
		_fail("Original ClockInteraction area or interaction group was lost")
		return
	if wall_clock.get_node_or_null("ClockAccentLight") != null:
		_fail("Clock face must not use a local accent light to fake material brightness")
		return
	var legacy_face := wall_clock.get_node_or_null("ClockFace") as MeshInstance3D
	if legacy_face != null and legacy_face.visible:
		_fail("Legacy procedural clock face remains visible behind the optimized body")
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
	var mirror_material := mirror_glass.material_override as ShaderMaterial
	var frame_material := mirror_frame.get_active_material(0) as StandardMaterial3D
	if frame_material == null:
		_fail("Ornate frame did not retain its separately imported PBR material")
		return
	if frame_material.albedo_texture == null or frame_material.normal_texture == null:
		_fail("Ornate frame lost its embedded base-color or normal texture during GLB import")
		return
	if legacy_frame == null or legacy_glass == null or legacy_frame.visible or legacy_glass.visible:
		_fail("Legacy placeholder mirror geometry must be hidden after the imported asset loads")
		return
	if mirror_material == null or mirror_material.shader == null:
		_fail("Imported mirror pane is not using the projective reflective shader")
		return
	if not bool(mirror_glass.get_meta("uses_projective_reflection", false)):
		_fail("Imported mirror pane did not enable projective reflection mapping")
		return
	if not (mirror_material.get_shader_parameter("reflection_texture") is ViewportTexture):
		_fail("Imported mirror pane is not sampling its live reflection viewport")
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
	print("Imported furniture smoke test passed: door split/hinge animation/collision, optimized textured clock with animated original hands, textured optimized mirror frame, independent reflective pane, and interaction areas.")
	quit(0)

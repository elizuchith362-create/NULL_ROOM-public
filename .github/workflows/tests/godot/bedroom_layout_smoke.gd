extends SceneTree


var _test_world: Node3D


func _initialize() -> void:
	call_deferred("_run_bedroom_layout_smoke_test")


func _fail(message: String) -> void:
	push_error("Bedroom layout smoke test failed: " + message)
	if is_instance_valid(_test_world):
		_test_world.free()
		_test_world = null
	quit(1)


func _has_valid_box_collision(path: String) -> bool:
	var collision := _test_world.get_node_or_null(path) as CollisionShape3D
	if collision == null or collision.disabled or not (collision.shape is BoxShape3D):
		_fail("Missing or disabled furniture collision: " + path)
		return false
	var size := (collision.shape as BoxShape3D).size
	if size.x <= 0.0 or size.y <= 0.0 or size.z <= 0.0:
		_fail("Furniture collision has no usable volume: " + path)
		return false
	return true


func _has_renderable_mesh(path: String) -> bool:
	var visual_root := _test_world.get_node_or_null(path)
	if visual_root == null:
		_fail("Required bedroom visual is missing: " + path)
		return false
	var mesh_instances: Array[MeshInstance3D] = []
	if visual_root is MeshInstance3D:
		mesh_instances.append(visual_root as MeshInstance3D)
	for candidate in visual_root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := candidate as MeshInstance3D
		if mesh_instance != null:
			mesh_instances.append(mesh_instance)
	for mesh_instance in mesh_instances:
		if mesh_instance.mesh != null and mesh_instance.mesh.get_surface_count() > 0 and mesh_instance.visible:
			return true
	_fail("Required bedroom visual has no visible renderable mesh: " + path)
	return false


func _run_bedroom_layout_smoke_test() -> void:
	var packed_scene := load("res://main_world.tscn") as PackedScene
	if packed_scene == null:
		_fail("Unable to load res://main_world.tscn")
		return
	_test_world = packed_scene.instantiate() as Node3D
	if _test_world == null:
		_fail("Main world scene root is not a Node3D")
		return
	get_root().add_child(_test_world)
	await process_frame

	for path in [
		"Room/RightWall/Collision",
		"BedroomFurniture/Wardrobe/CollisionShape3D",
		"BedroomFurniture/Bed/CollisionShape3D",
		"BedroomFurniture/BedsideTableCollision/CollisionShape3D",
		"BedroomFurniture/Desk/CollisionShape3D",
		"BedroomFurniture/DeskChair/SeatCollision",
		"BedroomFurniture/Bookshelf/CollisionShape3D"
	]:
		if not _has_valid_box_collision(path):
			return

	if not _has_renderable_mesh("BedroomFurniture/Rug"):
		return
	if not _has_renderable_mesh("BedroomFurniture/Window/Frame"):
		return
	if not _has_renderable_mesh("BedroomFurniture/Window/Glass"):
		return
	if not _has_renderable_mesh("BedroomFurniture/Curtains/OptimizedWindowCurtainsModel"):
		return
	if not _has_renderable_mesh("BedroomFurniture/RearDoor/ImportedRearDoorFrame"):
		return

	var window_area := _test_world.get_node_or_null("BedroomFurniture/WindowInteraction") as Area3D
	if window_area == null or not window_area.input_ray_pickable or not window_area.is_in_group("window_interaction"):
		_fail("Window interaction is not connected to the visible window")
		return

	print("Bedroom layout smoke test passed: room shell, furniture collision volumes and primary imported visuals are present.")
	_test_world.queue_free()
	await process_frame
	quit(0)

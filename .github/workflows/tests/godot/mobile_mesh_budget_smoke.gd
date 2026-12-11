extends SceneTree

const WORLD_SCRIPT := preload("res://main_world.gd")


func _initialize() -> void:
	call_deferred("_run")


func _reference_count(mesh: Mesh) -> int:
	var count := 0
	for surface in range(mesh.get_surface_count()):
		if mesh.surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var arrays: Array = mesh.surface_get_arrays(surface)
		var indices = arrays[Mesh.ARRAY_INDEX]
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		count += int(indices.size() / 3) if indices is PackedInt32Array and not indices.is_empty() else int(vertices.size() / 3)
	return count


func _check_count(world: Node, mesh: Mesh, count: int, name: String) -> bool:
	var current: int = world.call("_count_mesh_triangles", mesh)
	if current == count:
		return true
	push_error("Mobile mesh budget mismatch for %s: expected %d, got %d." % [name, count, current])
	return false


func _run() -> void:
	var world := WORLD_SCRIPT.new()
	if not world.has_method("_count_mesh_triangles"):
		push_error("Mobile startup is still copying mesh surfaces solely for budgeting.")
		world.free()
		quit(1)
		return

	var indexed := ArrayMesh.new()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP, Vector3.ONE])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 1, 2, 3])
	indexed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	arrays[Mesh.ARRAY_INDEX] = null
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP])
	indexed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP, Vector3.ONE, Vector3.FORWARD, Vector3.BACK])
	indexed.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)

	var ok := _check_count(world, indexed, 3, "mixed triangle / line ArrayMesh")
	ok = _check_count(world, BoxMesh.new(), 12, "fallback primitive BoxMesh") and ok
	var total_triangles := 0
	for path in [
		"res://assets/furniture/desk_chair_set_mobile_optimized.glb",
		"res://assets/furniture/full_length_mirror_optimized.glb",
		"res://assets/furniture/vintage_computer_set_20261206.glb"
	]:
		var packed := load(path) as PackedScene
		if packed == null:
			push_error("Missing imported GLB for budget test: " + path)
			ok = false
			continue
		var model := packed.instantiate()
		var instances := model.find_children("*", "MeshInstance3D", true, false)
		if model is MeshInstance3D:
			instances.push_front(model)
		for node in instances:
			var mesh := (node as MeshInstance3D).mesh
			if mesh == null:
				continue
			var reference := _reference_count(mesh)
			total_triangles += reference
			ok = _check_count(world, mesh, reference, str(node.name)) and ok
		model.free()
	world.free()
	if not ok or total_triangles <= 100000:
		quit(1)
		return
	print("Mobile mesh budget smoke passed: metadata matches old counts on %d imported triangles." % total_triangles)
	quit(0)

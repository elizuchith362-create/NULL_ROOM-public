extends SceneTree

const WINDOW_EXTERIOR := preload("res://window_exterior.gd")


func _initialize() -> void:
	call_deferred("_run")


func _fail(message: String) -> void:
	push_error("Mobile vegetation batch smoke test failed: " + message)
	quit(1)


func _build_exterior(mobile_batches: bool) -> Node3D:
	var exterior := WINDOW_EXTERIOR.new()
	root.add_child(exterior)
	exterior.call("configure", 2.1, 1.8, Vector3(-4.9, 1, 0), -5.0, 0.0, mobile_batches)
	return exterior


func _sorted_transform_keys(instances: Array[MultiMeshInstance3D]) -> PackedStringArray:
	var keys := PackedStringArray()
	for instance in instances:
		var buffer := instance.multimesh.get_buffer()
		for offset in range(0, buffer.size(), 12):
			keys.append(str(buffer.slice(offset, offset + 12)))
	keys.sort()
	return keys


func _aabb_may_cross_frustum(bounds: AABB, frustum: Array[Plane]) -> bool:
	for plane in frustum:
		var all_corners_outside := true
		for corner in range(8):
			if plane.distance_to(bounds.get_endpoint(corner)) <= 0.0:
				all_corners_outside = false
				break
		if all_corners_outside:
			return false
	return true


func _submitted_tufts(instances: Array[MultiMeshInstance3D], frustum: Array[Plane]) -> int:
	var total := 0
	for instance in instances:
		var world_bounds: AABB = instance.global_transform * instance.multimesh.custom_aabb
		if instance.visible and _aabb_may_cross_frustum(world_bounds, frustum):
			total += instance.multimesh.instance_count
	return total


func _run() -> void:
	# Probe for the feature before calling the expanded configure API so a baseline
	# failure identifies the missing mobile optimization rather than an arg error.
	var probe := WINDOW_EXTERIOR.new()
	var has_batched_grass := probe.has_method("_add_grass_batches")
	probe.free()
	if not has_batched_grass:
		_fail("Mobile grass is still submitted as two unpartitioned forest-size batches.")
		return

	var desktop := _build_exterior(false)
	var mobile := _build_exterior(true)
	var baseline_batches: Array[MultiMeshInstance3D] = []
	var mobile_batches: Array[MultiMeshInstance3D] = []
	var total := 0
	for name in ["ForestGrassTuftsDeep", "ForestGrassTuftsFresh"]:
		var single := desktop.get_node_or_null(name) as MultiMeshInstance3D
		var mobile_group := mobile.get_node_or_null(name) as Node3D
		if single == null or mobile_group == null or mobile_group is MultiMeshInstance3D:
			_fail("Grass batches do not use the expected desktop and mobile layouts.")
			return
		var bucket: Array[MultiMeshInstance3D] = []
		for child in mobile_group.get_children():
			var cell := child as MultiMeshInstance3D
			if cell == null or cell.multimesh == null or cell.multimesh.instance_count <= 0:
				_fail("A mobile grass cell was unexpectedly empty.")
				return
			if cell.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or cell.material_override.albedo_color != single.material_override.albedo_color:
				_fail("Grass material or shadows changed during mobile batching.")
				return
			var cell_bounds := cell.multimesh.custom_aabb
			# Verify the bounds encompass the full geometry in every transform, not
			# merely the cell origins; otherwise tufts can pop near camera edges.
			var buffer := cell.multimesh.get_buffer()
			if buffer.size() != cell.multimesh.instance_count * 12:
				_fail("A mobile cell lost instance data.")
				return
			var mesh_bounds := cell.multimesh.mesh.get_aabb()
			for i in range(0, buffer.size(), 12):
				var pose := Transform3D(
					Vector3(buffer[i], buffer[i + 4], buffer[i + 8]),
					Vector3(buffer[i + 1], buffer[i + 5], buffer[i + 9]),
					Vector3(buffer[i + 2], buffer[i + 6], buffer[i + 10]),
					Vector3(buffer[i + 3], buffer[i + 7], buffer[i + 11])
				)
				var bounds: AABB = pose * mesh_bounds
				if not cell_bounds.encloses(bounds):
					_fail("Mobile cell bounds clip a grass tuft.")
					return
			bucket.append(cell)
		if bucket.size() <= 1 or bucket.size() > 16:
			_fail("Mobile grass draw call budget exceeded, or spatial bins not present: %s." % name)
			return
		var one: Array[MultiMeshInstance3D] = [single]
		if _sorted_transform_keys(one) != _sorted_transform_keys(bucket):
			_fail("Deterministic grass positions changed on mobile: %s." % name)
			return
		baseline_batches.append(single)
		total += single.multimesh.instance_count
		mobile_batches.append_array(bucket)

	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	root.add_child(viewport)
	var camera := Camera3D.new()
	camera.fov = 62.0
	viewport.add_child(camera)
	camera.make_current()
	var view_from := Vector3(0, 0.35, -3)
	camera.global_position = desktop.to_global(view_from)
	var view_angles := [-50.0, -25.0, 0.0, 25.0, 50.0]
	var baseline_sum := 0
	var mobile_sum := 0
	var samples := PackedStringArray()
	for view_angle in view_angles:
		var view_direction := Vector3(0, -0.16, 1).rotated(Vector3.UP, deg_to_rad(view_angle))
		camera.look_at(desktop.to_global(view_from + view_direction), Vector3.UP)
		var planes := camera.get_frustum()
		mobile.update_mobile_grass_visibility(camera)
		var baseline_count := _submitted_tufts(baseline_batches, planes)
		var mobile_count := _submitted_tufts(mobile_batches, planes)
		if baseline_count == 0 or mobile_count > baseline_count:
			_fail("Candidate count invalid at view angle %.0f: %d → %d." % [view_angle, baseline_count, mobile_count])
			return
		baseline_sum += baseline_count
		mobile_sum += mobile_count
		samples.append("%+.0f° %d→%d" % [view_angle, baseline_count, mobile_count])
	if mobile_sum >= baseline_sum * 0.70:
		_fail("Window-aware culling did not shave at least 30%% of grass submissions across turns: %s." % ", ".join(samples))
		return

	# A camera turned into the room must not submit off-screen grass, while a
	# reflected camera facing the aperture still needs that same grass.
	var center_direction := Vector3(0, -0.16, 1)
	camera.look_at(desktop.to_global(view_from + center_direction), Vector3.UP)
	mobile.update_mobile_grass_visibility(camera)
	var straight_count := _submitted_tufts(mobile_batches, camera.get_frustum())
	if straight_count <= 0 or straight_count >= total:
		_fail("The open window test removed everything or kept the entire forest.")
		return
	var mirrored_camera := Camera3D.new()
	mirrored_camera.fov = camera.fov
	viewport.add_child(mirrored_camera)
	var reflected_from := Vector3(0.55, 0.35, -6.7)
	mirrored_camera.global_position = mobile.to_global(reflected_from)
	mirrored_camera.look_at(mobile.to_global(Vector3(0, -0.1, 12)), Vector3.UP)
	mobile.update_mobile_grass_visibility(mirrored_camera)
	var mirror_only_count := _submitted_tufts(mobile_batches, mirrored_camera.get_frustum())
	camera.look_at(desktop.to_global(view_from - center_direction), Vector3.UP)
	mobile.update_mobile_grass_visibility(camera)
	for grass_cell in mobile_batches:
		if grass_cell.visible:
			_fail("Grass remained enabled while looking away from the window and mirror.")
			return
	mobile.update_mobile_grass_visibility(camera, mirrored_camera)
	if mirror_only_count <= 0 or _submitted_tufts(mobile_batches, mirrored_camera.get_frustum()) != mirror_only_count:
		_fail("Looking away with the window visible only in the mirror changed the reflected grass.")
		return
	camera.global_position = mobile.to_global(Vector3(0, 0, 0))
	mobile.update_mobile_grass_visibility(camera)
	for grass_cell in mobile_batches:
		if not grass_cell.visible:
			_fail("A near-window camera was not handled by the conservative fallback.")
			return
	print("Mobile vegetation smoke passed: %d identical grass tufts, %d mobile batches; frustum candidates %d→%d (%s)." % [
		total, mobile_batches.size(), baseline_sum, mobile_sum, ", ".join(samples)
	])
	mobile.queue_free()
	desktop.queue_free()
	viewport.queue_free()
	await process_frame
	quit(0)

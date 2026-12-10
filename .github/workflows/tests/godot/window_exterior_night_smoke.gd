extends SceneTree

const WINDOW_EXTERIOR_SCRIPT := preload("res://window_exterior.gd")


func _initialize() -> void:
	call_deferred("_run_window_exterior_night_smoke")


func _fail(message: String) -> void:
	push_error("Window exterior night smoke test failed: " + message)
	quit(1)


func _buffer_transform(buffer: PackedFloat32Array, index: int) -> Dictionary:
	var offset := index * 12
	return {
		"x": float(buffer[offset + 3]),
		"y": float(buffer[offset + 7]),
		"z": float(buffer[offset + 11]),
		"scale_y": float(buffer[offset + 5])
	}


func _assert_canopy_meets_trunk(
	trunks: MultiMeshInstance3D,
	canopies: MultiMeshInstance3D,
	label: String,
	lower_limit: float
) -> int:
	var trunk_buffer := trunks.multimesh.get_buffer()
	var canopy_buffer := canopies.multimesh.get_buffer()
	var trunk_mesh_min_y := trunks.multimesh.mesh.get_aabb().position.y
	var canopy_mesh_min_y := canopies.multimesh.mesh.get_aabb().position.y
	var checked := 0

	for canopy_index in range(canopies.multimesh.instance_count):
		var canopy := _buffer_transform(canopy_buffer, canopy_index)
		var canopy_bottom: float = float(canopy["y"]) + float(canopy["scale_y"]) * canopy_mesh_min_y
		var nearest_trunk_top := -INF
		var nearest_distance := INF
		for trunk_index in range(trunks.multimesh.instance_count):
			var trunk := _buffer_transform(trunk_buffer, trunk_index)
			var distance := Vector2(canopy.x - trunk.x, canopy.z - trunk.z).length()
			if distance < nearest_distance:
				nearest_distance = distance
				nearest_trunk_top = trunk.y + trunk.scale_y * 0.5
		if nearest_distance > 0.001:
			_fail("%s instance %d has no matching trunk." % [label, canopy_index])
			return checked
		var vertical_gap: float = canopy_bottom - nearest_trunk_top
		if vertical_gap > 0.025:
			_fail("%s instance %d floats %.3f m above its trunk." % [label, canopy_index, vertical_gap])
			return checked
		if vertical_gap < -lower_limit:
			_fail("%s instance %d sinks %.3f m into its trunk." % [label, canopy_index, -vertical_gap])
			return checked
		checked += 1
	return checked


func _run_window_exterior_night_smoke() -> void:
	var exterior := WINDOW_EXTERIOR_SCRIPT.new() as Node3D
	if exterior == null:
		_fail("Could not instantiate the 3D window exterior.")
		return
	get_root().add_child(exterior)
	exterior.configure(2.1, 1.8, Vector3(0.0, 1.0, 0.0), -5.0, 0.0)
	await process_frame

	var trunks := exterior.get_node_or_null("ForestTreeTrunks") as MultiMeshInstance3D
	var branches := exterior.get_node_or_null("ForestTreeBranches") as MultiMeshInstance3D
	var pine_lower := exterior.get_node_or_null("ForestPineCanopyLower") as MultiMeshInstance3D
	var broadleaf := exterior.get_node_or_null("ForestBroadleafCanopies") as MultiMeshInstance3D
	if trunks == null or branches == null or pine_lower == null or broadleaf == null:
		_fail("Forest trunk, branch or canopy MultiMeshes are missing.")
		return
	if trunks.multimesh.instance_count < 120:
		_fail("Forest tree line is incomplete: %d trunks." % trunks.multimesh.instance_count)
		return
	if branches.multimesh.instance_count != trunks.multimesh.instance_count * 3:
		_fail("Every tree must have three connector branches.")
		return

	var pine_checked := _assert_canopy_meets_trunk(trunks, pine_lower, "Pine lower canopy", 0.04)
	var broadleaf_checked := _assert_canopy_meets_trunk(trunks, broadleaf, "Broadleaf crown", 0.22)
	if pine_checked < 35 or broadleaf_checked < 75:
		_fail("Canopy contact coverage was incomplete: pine=%d broadleaf=%d." % [pine_checked, broadleaf_checked])
		return

	for node_name in [
		"ForestTreeTrunks",
		"ForestTreeBranches",
		"ForestPineCanopyLower",
		"ForestPineCanopyMiddle",
		"ForestPineCanopyUpper",
		"ForestBroadleafCanopies"
	]:
		var shadow_mesh := exterior.get_node_or_null(node_name) as GeometryInstance3D
		if shadow_mesh == null or shadow_mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
			_fail("%s is not configured to cast shadows." % node_name)
			return

	var shadow_lights := 0
	var max_lamp_energy := 0.0
	for index in range(3):
		var light := exterior.get_node_or_null("ForestRoadStreetLampLight_%02d" % index) as OmniLight3D
		if light == null:
			_fail("Street lamp light %d is missing." % index)
			return
		max_lamp_energy = maxf(max_lamp_energy, light.light_energy)
		if light.shadow_enabled:
			shadow_lights += 1
	if shadow_lights != 1 or max_lamp_energy > 0.40:
		_fail("Street lighting is still too even or over-bright: shadow_lights=%d max_energy=%.2f." % [shadow_lights, max_lamp_energy])
		return

	var pine_material := exterior.get("_pine_material") as StandardMaterial3D
	var pine_light_material := exterior.get("_pine_light_material") as StandardMaterial3D
	if (
		pine_material == null
		or pine_light_material == null
		or pine_material.emission_energy_multiplier > 0.50
		or pine_light_material.emission_energy_multiplier > 0.50
		or pine_material.emission.r + pine_material.emission.g + pine_material.emission.b > 0.07
	):
		_fail("Night foliage still uses excessive self-illumination.")
		return

	print("Window exterior night smoke passed: %d trunks, %d connected pine crowns, %d connected broadleaf crowns, three branches per tree and localized shadow lighting." % [
		trunks.multimesh.instance_count,
		pine_checked,
		broadleaf_checked
	])
	exterior.queue_free()
	await process_frame
	quit(0)

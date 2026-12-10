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


func _model_root_node_mesh_bounds(model_root: Node3D, mesh_root: Node) -> AABB:
	var combined := AABB()
	var has_bounds := false
	var meshes: Array[MeshInstance3D] = []
	if mesh_root is MeshInstance3D:
		meshes.append(mesh_root as MeshInstance3D)
	for candidate in mesh_root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := candidate as MeshInstance3D
		if mesh_instance != null and mesh_instance.mesh != null:
			meshes.append(mesh_instance)
	for mesh_instance in meshes:
		var bounds := _model_root_mesh_bounds(model_root, mesh_instance)
		if not has_bounds:
			combined = bounds
			has_bounds = true
		else:
			combined = combined.merge(bounds)
	return combined if has_bounds else AABB()


func _global_root_node_mesh_bounds(mesh_root: Node) -> AABB:
	var combined := AABB()
	var has_bounds := false
	var meshes: Array[MeshInstance3D] = []
	if mesh_root is MeshInstance3D:
		meshes.append(mesh_root as MeshInstance3D)
	for candidate in mesh_root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := candidate as MeshInstance3D
		if mesh_instance != null and mesh_instance.mesh != null:
			meshes.append(mesh_instance)
	for mesh_instance in meshes:
		var bounds := _global_root_mesh_bounds(mesh_instance)
		if not has_bounds:
			combined = bounds
			has_bounds = true
		else:
			combined = combined.merge(bounds)
	return combined if has_bounds else AABB()


func _model_root_mesh_bounds(model_root: Node3D, mesh_instance: MeshInstance3D) -> AABB:
	if mesh_instance == null or mesh_instance.mesh == null:
		return AABB()
	var transform_in_model := Transform3D.IDENTITY
	var cursor: Node = mesh_instance
	while cursor != model_root:
		var node_3d := cursor as Node3D
		if node_3d == null:
			return AABB()
		transform_in_model = node_3d.transform * transform_in_model
		cursor = node_3d.get_parent()
		if cursor == null:
			return AABB()
	var local_bounds := mesh_instance.get_aabb()
	var combined := AABB()
	var has_bounds := false
	for corner_index in range(8):
		var point := transform_in_model * local_bounds.get_endpoint(corner_index)
		if not has_bounds:
			combined = AABB(point, Vector3.ZERO)
			has_bounds = true
		else:
			combined = combined.expand(point)
	return combined if has_bounds else AABB()


func _global_root_mesh_bounds(root: Node3D) -> AABB:
	var has_bounds := false
	var combined := AABB()
	for mesh_instance in _mesh_instances(root):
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


func _test_interaction_box_ray_depth(world: Node3D) -> bool:
	var target := Area3D.new()
	target.name = "RayDepthFixture"
	target.position = Vector3(0.0, 0.0, -5.0)
	target.rotation.y = PI * 0.5
	var collision := CollisionShape3D.new()
	collision.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = Vector3(4.0, 2.0, 2.0)
	collision.shape = box
	target.add_child(collision)
	world.add_child(target)
	await world.get_tree().process_frame
	var measured_depth: float = world.call(
		"_get_interaction_area_ray_depth",
		target,
		Vector3.ZERO,
		Vector3(0.0, 0.0, -1.0)
	)
	# A 90-degree Y rotation puts the box's 4 m local X dimension across
	# world Z. The near face is 3 m away; the 0.18 m aim tolerance extends it.
	if absf(measured_depth - 2.82) > 0.01:
		push_error("Rotated interaction box ray depth is incorrect: %.3f (expected 2.820)" % measured_depth)
		target.free()
		return false
	target.free()
	return true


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

	var ray_depth_test_passed: bool = await _test_interaction_box_ray_depth(world)
	if not ray_depth_test_passed:
		_fail("Interaction ray depth failed its rotated-box regression")
		return

	# The replacement computer must be the reduced uploaded assembly, not the retired CRT placeholder.
	var computer_set := world.get_node_or_null("BedroomFurniture/Desk/ImportedVintageComputerSet") as Node3D
	if computer_set == null or not computer_set.visible:
		_fail("Reduced uploaded computer assembly is missing or hidden")
		return
	var expected_computer_scale := Vector3(1.1859, 0.9492, 1.1859)
	var actual_computer_scale := computer_set.scale
	var actual_transform_scale := computer_set.transform.basis.get_scale()
	print("Imported computer scale diagnostic: local=%s transform_basis=%s parent_global_scale=%s expected=%s" % [
		str(actual_computer_scale),
		str(actual_transform_scale),
		str((computer_set.get_parent() as Node3D).global_transform.basis.get_scale()),
		str(expected_computer_scale)
	])
	if not actual_computer_scale.is_equal_approx(expected_computer_scale):
		_fail("Uploaded computer assembly scale mismatch: actual=%s transform_basis=%s expected=%s" % [
			str(actual_computer_scale),
			str(actual_transform_scale),
			str(expected_computer_scale)
		])
		return
	var crt_overlay := computer_set.find_child("ImportedCRTGlassOverlay", true, false) as MeshInstance3D
	if crt_overlay == null or crt_overlay.mesh == null:
		_fail("Imported CRT glass overlay is missing; the screen would remain partly unlit")
		return
	var crt_bounds := crt_overlay.get_aabb()
	if crt_bounds.size.x < 0.20 or crt_bounds.size.y < 0.15 or crt_bounds.size.x / crt_bounds.size.y < 1.05:
		_fail("CRT glass overlay does not cover a complete monitor display: %s" % str(crt_bounds.size))
		return

	if ResourceLoader.exists("res://assets/furniture/Operable_Double_Door_Wardrobe.glb"):
		# The uploaded GLB is split into a permanent carcass and two independently hinged leaves.
		var wardrobe := world.get_node_or_null("BedroomFurniture/Wardrobe") as StaticBody3D
		var wardrobe_model := world.get_node_or_null("BedroomFurniture/Wardrobe/OptimizedWardrobeModel") as Node3D
		var wardrobe_collision := world.get_node_or_null("BedroomFurniture/Wardrobe/CollisionShape3D") as CollisionShape3D
		var wardrobe_area := world.get_node_or_null("BedroomFurniture/WardrobeInteraction") as Area3D
		var wardrobe_body := world.get_node_or_null("BedroomFurniture/Wardrobe/Body") as MeshInstance3D
		var wardrobe_carcass := wardrobe_model.find_child("ImportedWardrobeCarcass", true, false) as Node3D if wardrobe_model != null else null
		var left_pivot := wardrobe_model.find_child("WardrobeLeftDoorPivot", true, false) as Node3D if wardrobe_model != null else null
		var right_pivot := wardrobe_model.find_child("WardrobeRightDoorPivot", true, false) as Node3D if wardrobe_model != null else null
		if not ResourceLoader.exists("res://assets/furniture/Operable_Double_Door_Wardrobe.glb"):
			_fail("The new operable wardrobe GLB is missing from the project assets")
			return
		if wardrobe == null or wardrobe_model == null or not wardrobe_model.visible:
			_fail("Uploaded wardrobe GLB is not visible in the closed state")
			return
		if not _has_valid_imported_geometry(wardrobe_model, "Uploaded wardrobe"):
			_fail("Uploaded wardrobe geometry/UV/material validation failed")
			return

		# The imported wardrobe source has its base at local Y=0. It must be grounded
		# even though the retired placeholder body was centred at Y=1.296.
		var imported_wardrobe_bounds := _global_root_mesh_bounds(wardrobe_model)
		print("Wardrobe world-bounds diagnostic: root=%s root_scale=%s parent=%s parent_scale=%s bounds=%s" % [
			str(wardrobe_model.global_transform),
			str(wardrobe_model.scale),
			str(wardrobe_model.get_parent().global_transform),
			str((wardrobe_model.get_parent() as Node3D).global_transform.basis.get_scale()),
			str(imported_wardrobe_bounds)
		])
		for contributor in _mesh_instances(wardrobe_model):
			if contributor.mesh == null:
				continue
			print("Wardrobe mesh diagnostic: name=%s local=%s global=%s world=%s" % [
				str(contributor.get_path()),
				str(contributor.get_aabb()),
				str(contributor.global_transform),
				str(_global_root_mesh_bounds(contributor))
			])
		if absf(imported_wardrobe_bounds.position.y) > 0.05:
			_fail("Imported wardrobe is floating above the floor: base Y=%.3f m" % imported_wardrobe_bounds.position.y)
			return
		if not wardrobe_model.scale.is_equal_approx(Vector3(1.90, 2.0193, 1.70)):
			_fail("Wardrobe scale must produce the measured 1.96 m carcass height: %s" % str(wardrobe_model.scale))
			return
		if absf(imported_wardrobe_bounds.size.y - 1.96) > 0.04:
			_fail("Wardrobe carcass height does not match the 1.96 m room target: %.3f m" % imported_wardrobe_bounds.size.y)
			return
		if wardrobe_body == null or wardrobe_body.visible or wardrobe_carcass == null or not wardrobe_carcass.visible:
			_fail("Legacy wardrobe body must be hidden while the uploaded carcass remains visible")
			return
		if left_pivot == null or right_pivot == null:
			_fail("Independent left/right wardrobe hinge pivots are missing")
			return
		if left_pivot.get_parent() != wardrobe_model or right_pivot.get_parent() != wardrobe_model:
			_fail("Wardrobe hinge pivots must be direct children of the imported model root")
			return
		var left_leaf := left_pivot.find_child("WardrobeDoorLeft", true, false) as MeshInstance3D
		var right_leaf := right_pivot.find_child("WardrobeDoorRight", true, false) as MeshInstance3D
		if left_leaf == null or right_leaf == null or left_leaf.mesh == null or right_leaf.mesh == null:
			_fail("Wardrobe leaves were not attached to their independent hinges")
			return
		# Door panels must be solid while moving; visual-only leaves allow the
		# player to walk through them and clip the first-person camera into the cabinet.
		for pivot in [left_pivot, right_pivot]:
			if not (pivot is AnimatableBody3D):
				_fail("Wardrobe door hinge is not an AnimatableBody3D with moving collision")
				return
			var door_collision := pivot.find_child("DoorLeafCollision", true, false) as CollisionShape3D
			if door_collision == null or door_collision.shape == null or not (door_collision.shape is BoxShape3D):
				_fail("Wardrobe moving door leaf is missing its fitted BoxShape3D collider")
				return
			var door_box := door_collision.shape as BoxShape3D
			if door_box.size.x <= 0.04 or door_box.size.y <= 0.04 or door_box.size.z <= 0.035:
				_fail("Wardrobe moving door collider has invalid dimensions: " + str(door_box.size))
				return
			var door_leaf := pivot.find_child("WardrobeDoorLeft", true, false) as MeshInstance3D
			if door_leaf == null:
				door_leaf = pivot.find_child("WardrobeDoorRight", true, false) as MeshInstance3D
			if door_leaf == null or door_leaf.mesh == null:
				_fail("Wardrobe moving collider cannot resolve its matching visual leaf")
				return
			var expected_collision_transform := door_leaf.transform * Transform3D(Basis.IDENTITY, door_leaf.get_aabb().get_center())
			if not door_collision.transform.is_equal_approx(expected_collision_transform):
				_fail("Wardrobe moving collider is not centred on the complete scaled door leaf")
				return
			if not door_box.size.is_equal_approx(door_leaf.get_aabb().size):
				_fail("Wardrobe moving collider dimensions do not match the complete door leaf bounds")
				return
			if (pivot as AnimatableBody3D).collision_layer != 1:
				_fail("Wardrobe moving door collider is not on the player-solid collision layer")
				return
		var closed_carcass_model_bounds := _model_root_node_mesh_bounds(wardrobe_model, wardrobe_carcass)
		if absf(closed_carcass_model_bounds.size.x - 0.575487) > 0.003:
			_fail("Wardrobe carcass bounds do not match the uploaded source width: %.4f m" % closed_carcass_model_bounds.size.x)
			return
		if wardrobe_collision == null or not (wardrobe_collision.shape is BoxShape3D):
			_fail("Wardrobe permanent carcass blocker is missing its fitted box collider")
			return
		var fitted_carcass_collision := wardrobe_collision.shape as BoxShape3D
		var expected_carcass_collision_size := closed_carcass_model_bounds.size * wardrobe_model.scale.abs()
		var expected_carcass_collision_position := wardrobe_model.position + closed_carcass_model_bounds.get_center() * wardrobe_model.scale
		if not fitted_carcass_collision.size.is_equal_approx(expected_carcass_collision_size):
			_fail("Wardrobe permanent collider does not match the uploaded carcass bounds: actual=%s expected=%s" % [
				fitted_carcass_collision.size, expected_carcass_collision_size
			])
			return
		if not wardrobe_collision.position.is_equal_approx(expected_carcass_collision_position):
			_fail("Wardrobe permanent collider is not centred on the uploaded carcass bounds")
			return

		var closed_left_model_bounds := _model_root_mesh_bounds(wardrobe_model, left_leaf)
		var closed_right_model_bounds := _model_root_mesh_bounds(wardrobe_model, right_leaf)
		var left_leaf_world_bounds := _global_root_mesh_bounds(left_leaf)
		var right_leaf_world_bounds := _global_root_mesh_bounds(right_leaf)
		var carcass_world_bounds := _global_root_mesh_bounds(wardrobe_carcass)
		var expected_door_bottom_y := carcass_world_bounds.position.y + 0.06
		var expected_model_bottom_reveal := 0.06 / wardrobe_model.global_transform.basis.y.length()
		if absf(left_leaf_world_bounds.position.y - expected_door_bottom_y) > 0.01 or absf(right_leaf_world_bounds.position.y - expected_door_bottom_y) > 0.01:
			_fail("Wardrobe door leaves are vertically detached from the carcass: bottoms=%.3f/%.3f expected=%.3f" % [
				left_leaf_world_bounds.position.y, right_leaf_world_bounds.position.y, expected_door_bottom_y
			])
			return
		if left_leaf_world_bounds.end.y >= carcass_world_bounds.end.y or right_leaf_world_bounds.end.y >= carcass_world_bounds.end.y:
			_fail("Wardrobe door leaves extend above the carcass top: door_tops=%.3f/%.3f carcass_top=%.3f" % [
				left_leaf_world_bounds.end.y, right_leaf_world_bounds.end.y, carcass_world_bounds.end.y
			])
			return
		if absf(left_leaf_world_bounds.size.y - 1.70) > 0.04 or absf(right_leaf_world_bounds.size.y - 1.70) > 0.04:
			_fail("Wardrobe door leaves must match the 1.70 m target height: %.3f / %.3f m" % [
				left_leaf_world_bounds.size.y, right_leaf_world_bounds.size.y
			])
			return
		var closed_seam_gap := closed_right_model_bounds.position.x - closed_left_model_bounds.end.x
		var wardrobe_world_x_scale := wardrobe_model.global_transform.basis.x.length()
		var wardrobe_world_z_scale := wardrobe_model.global_transform.basis.z.length()
		var expected_outer_reveal_model := 0.024 / maxf(wardrobe_world_x_scale, 0.001)
		var expected_seam_gap_model := 0.012 / maxf(wardrobe_world_x_scale, 0.001)
		var expected_front_recess_model := 0.018 / maxf(wardrobe_world_z_scale, 0.001)
		if absf(closed_seam_gap - expected_seam_gap_model) > 0.0015:
			_fail("Wardrobe centre seam must retain the 12 mm world-space reveal: actual=%.4f expected=%.4f model units" % [
				closed_seam_gap, expected_seam_gap_model
			])
			return
		# Keep the door faces close to the carcass front instead of burying them 80 mm deep.
		var left_front_alignment := closed_left_model_bounds.end.z - closed_carcass_model_bounds.end.z
		var right_front_alignment := closed_right_model_bounds.end.z - closed_carcass_model_bounds.end.z
		if absf(left_front_alignment + expected_front_recess_model) > 0.0015 or absf(right_front_alignment + expected_front_recess_model) > 0.0015:
			_fail("Closed wardrobe outer faces do not keep the new 18 mm front recess: %.4f / %.4f m" % [
				left_front_alignment, right_front_alignment
			])
			return
		var left_outer_gap := closed_left_model_bounds.position.x - closed_carcass_model_bounds.position.x
		var right_outer_gap := closed_carcass_model_bounds.end.x - closed_right_model_bounds.end.x
		var left_bottom_reveal := closed_left_model_bounds.position.y - closed_carcass_model_bounds.position.y
		var right_bottom_reveal := closed_right_model_bounds.position.y - closed_carcass_model_bounds.position.y
		var left_top_reveal := closed_carcass_model_bounds.end.y - closed_left_model_bounds.end.y
		var right_top_reveal := closed_carcass_model_bounds.end.y - closed_right_model_bounds.end.y
		if absf(left_bottom_reveal - expected_model_bottom_reveal) > 0.0015 or absf(right_bottom_reveal - expected_model_bottom_reveal) > 0.0015:
			_fail("Wardrobe doors are still mounted too high: bottom reveals=%.4f / %.4f m" % [
				left_bottom_reveal, right_bottom_reveal
			])
			return
		if absf(left_top_reveal - right_top_reveal) > 0.0015 or left_top_reveal <= 0.08:
			_fail("Wardrobe door top reveals are not balanced after lowering: %.4f / %.4f m" % [
				left_top_reveal, right_top_reveal
			])
			return
		if (
			absf(left_outer_gap - expected_outer_reveal_model) > 0.0015
			or absf(right_outer_gap - expected_outer_reveal_model) > 0.0015
		):
			_fail("Closed wardrobe leaves must keep a 24 mm world-space reveal at both outer edges: %.4f / %.4f expected %.4f model units" % [
				left_outer_gap, right_outer_gap, expected_outer_reveal_model
			])
			return

		# The two leaves must align with each other vertically. Do not force them
		# to cover the carcass's full height: the source design may include top/bottom
		# rails or intentional reveals that are not part of the moving door panels.
		var door_top_alignment := closed_left_model_bounds.end.y - closed_right_model_bounds.end.y
		var door_bottom_alignment := closed_left_model_bounds.position.y - closed_right_model_bounds.position.y
		if absf(door_top_alignment) > 0.005 or absf(door_bottom_alignment) > 0.005:
			_fail("Closed wardrobe door leaves are vertically misaligned: top=%.4f bottom=%.4f m" % [
				door_top_alignment, door_bottom_alignment
			])
			return
		# Compare widths in the same wardrobe-root coordinate space. Mesh-local AABBs
		# omit the hinge and imported-parent transforms, so mixing them with the
		# carcass's local AABB can produce a meaningless coverage percentage.
		if closed_left_model_bounds.size.x < 0.18 or closed_right_model_bounds.size.x < 0.18:
			_fail("Wardrobe split produced narrow fragments instead of full door leaves")
			return
		var extracted_door_width := closed_left_model_bounds.size.x + closed_right_model_bounds.size.x
		if extracted_door_width < closed_carcass_model_bounds.size.x * 0.82:
			_fail("Wardrobe door leaves cover only %.1f%% of the carcass width" % (
				extracted_door_width / maxf(closed_carcass_model_bounds.size.x, 0.001) * 100.0
			))
			return
		# The source GLB stores both slabs in model-centred coordinates. Runtime
		# hinges are derived from the outer edges, so the child meshes are offset back
		# beneath those hinges to preserve the original closed-door silhouette.
		if left_leaf.position.is_zero_approx() or right_leaf.position.is_zero_approx():
			_fail("Wardrobe door meshes were not offset relative to their derived outer-edge hinges")
			return
		# The GLB may place each hinge under a different imported parent. Compare both
		# positions in the common wardrobe-root coordinate space, not their unrelated
		# immediate-parent local spaces.
		var left_hinge_model_position := wardrobe_model.to_local(left_pivot.global_position)
		var right_hinge_model_position := wardrobe_model.to_local(right_pivot.global_position)
		print("Wardrobe hinge positions in model space: left=%s right=%s" % [
			left_hinge_model_position, right_hinge_model_position
		])
		if not left_pivot.transform.basis.is_equal_approx(Basis.IDENTITY) or not right_pivot.transform.basis.is_equal_approx(Basis.IDENTITY):
			_fail("Wardrobe hinge axes must align with cabinet-root Y, independent of imported GLB pivot rotations")
			return
		var left_leaf_x_axis := (world.call("_wardrobe_transform_in_model", wardrobe_model, left_leaf) as Transform3D).basis.x.normalized()
		var right_leaf_x_axis := (world.call("_wardrobe_transform_in_model", wardrobe_model, right_leaf) as Transform3D).basis.x.normalized()
		if absf(absf(left_leaf_x_axis.dot(Vector3.RIGHT)) - 1.0) > 0.001 or absf(absf(right_leaf_x_axis.dot(Vector3.RIGHT)) - 1.0) > 0.001:
			_fail("Wardrobe door model-space X axes are not parallel to model-root X; width fitting would be invalid")
			return
		if left_hinge_model_position.x >= right_hinge_model_position.x:
			_fail("Left/right wardrobe hinges are not on their expected outer sides: left=%s right=%s" % [
				left_hinge_model_position, right_hinge_model_position
			])
			return
		if right_hinge_model_position.x - left_hinge_model_position.x < 0.40:
			_fail("Native wardrobe hinge pivots are not separated across the two door leaves: left=%s right=%s" % [
				left_hinge_model_position, right_hinge_model_position
			])
			return
		if (
			absf(left_hinge_model_position.x - closed_carcass_model_bounds.position.x) > 0.0015
			or absf(right_hinge_model_position.x - closed_carcass_model_bounds.end.x) > 0.0015
		):
			_fail("Wardrobe hinge axes do not sit on the carcass outer edges: left=%s right=%s carcass=%s" % [
				left_hinge_model_position, right_hinge_model_position, closed_carcass_model_bounds
			])
			return
		if absf(left_hinge_model_position.y - right_hinge_model_position.y) > 0.005 or absf(left_hinge_model_position.z - right_hinge_model_position.z) > 0.005:
			_fail("Native wardrobe hinge pivots do not share a common vertical axis and depth plane: left=%s right=%s" % [
				left_hinge_model_position, right_hinge_model_position
			])
			return
		if wardrobe_collision == null or wardrobe_collision.shape == null or not (wardrobe_collision.shape is BoxShape3D):
			_fail("Original wardrobe collision shape is missing")
			return
		var wardrobe_box := wardrobe_collision.shape as BoxShape3D
		if wardrobe_box.size.x <= 0.0 or wardrobe_box.size.y <= 0.0 or wardrobe_box.size.z <= 0.0:
			_fail("Wardrobe collision shape has no usable volume")
			return
		# The permanent blocker is fitted to the imported carcass at runtime.
		# Its exact dimensions are validated against measured model bounds above;
		# do not compare it with the retired placeholder's fixed dimensions here.
		if wardrobe_area == null or not wardrobe_area.input_ray_pickable or not wardrobe_area.is_in_group("wardrobe_interaction"):
			_fail("Original WardrobeInteraction ray-pick area or group was lost")
			return
		var wardrobe_area_shape := wardrobe_area.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if wardrobe_area_shape == null or wardrobe_area_shape.shape == null:
			_fail("Original wardrobe interaction collision shape is missing")
			return
		if not (wardrobe_area_shape.shape is BoxShape3D):
			_fail("Wardrobe interaction area must use its fitted box shape")
			return
		# Verify the runtime interaction volume is fitted to the imported model,
		# rather than merely retaining the old placeholder dimensions from the scene.
		var wardrobe_visual_roots: Array[Node3D] = [wardrobe]
		var expected_interaction_bounds: AABB = world.call(
			"_compute_visible_mesh_bounds_in_space",
			wardrobe_visual_roots,
			wardrobe_area.get_parent()
		)
		var expected_interaction_padding: Vector3 = wardrobe_area.get_meta("interaction_padding", Vector3.ZERO)
		var expected_interaction_center := expected_interaction_bounds.position + expected_interaction_bounds.size * 0.5
		var expected_interaction_size := expected_interaction_bounds.size + expected_interaction_padding * 2.0
		var actual_interaction_shape := wardrobe_area_shape.shape as BoxShape3D
		if wardrobe_area.position.distance_to(expected_interaction_center) > 0.01:
			_fail("Wardrobe interaction area centre does not match the imported visual bounds")
			return
		if actual_interaction_shape.size.distance_to(expected_interaction_size) > 0.01:
			_fail("Wardrobe interaction area size does not match imported visual bounds and padding")
			return
		if not is_equal_approx(float(wardrobe_area.get_meta("max_interaction_distance", 0.0)), 3.0):
			_fail("Wardrobe interaction range must remain capped at 3.0 m")
			return
		if not wardrobe_model.has_method("set_both_open"):
			_fail("Native operable wardrobe controller is not attached to the imported GLB root")
			return
		if wardrobe_model.get_script() == null:
			_fail("Native operable wardrobe controller script is missing")
			return

		# The interaction must drive actual two-leaf hinge motion, not only update text,
		# and each open/close action must trigger the loaded creak sound.
		var room_audio_players: Dictionary = world.get("room_audio_players")
		var wardrobe_audio := room_audio_players.get("wardrobe") as AudioStreamPlayer
		if wardrobe_audio == null or wardrobe_audio.stream == null:
			_fail("Wardrobe creak audio player or stream is missing")
			return
		# Capture world-space geometry before interaction. Angle-only assertions can
		# pass even when a partitioned leaf is detached, rotates around the wrong
		# point, or leaves most of its visible geometry stuck on the carcass.
		var closed_left_world_bounds := _global_root_mesh_bounds(left_pivot)
		var closed_right_world_bounds := _global_root_mesh_bounds(right_pivot)
		var closed_carcass_world_bounds := _global_root_node_mesh_bounds(wardrobe_carcass)
		world.set("wardrobe_is_open", false)
		world.call("_set_wardrobe_visual_state", false, false)
		world.call("_toggle_wardrobe_interaction")
		if not wardrobe_audio.playing:
			_fail("Opening the wardrobe did not trigger its creak sound")
			return
		if not bool(world.get("wardrobe_is_open")):
			_fail("Wardrobe interaction did not enter its open state")
			return
		var opening_tween := world.get("wardrobe_tween") as Tween
		if opening_tween == null:
			_fail("Wardrobe opening did not create an animation tween")
			return
		await opening_tween.finished
		var opened_left_angle := left_pivot.rotation_degrees.y
		var opened_right_angle := right_pivot.rotation_degrees.y
		if not wardrobe_model.visible or not wardrobe_carcass.visible:
			_fail("Opening must keep the uploaded wardrobe carcass visible")
			return
		var opened_left_leaf := left_pivot.find_child("WardrobeDoorLeft", true, false) as MeshInstance3D
		var opened_right_leaf := right_pivot.find_child("WardrobeDoorRight", true, false) as MeshInstance3D
		if opened_left_leaf == null or opened_right_leaf == null or not opened_left_leaf.visible or not opened_right_leaf.visible:
			_fail("Both uploaded wardrobe door leaves must remain visible while open")
			return
		# The moving BoxShape3D must follow the visual leaf through the full
		# hinge rotation, not merely have the right dimensions in the closed pose.
		for pivot in [left_pivot, right_pivot]:
			var moving_leaf := pivot.find_child("WardrobeDoorLeft", true, false) as MeshInstance3D
			if moving_leaf == null:
				moving_leaf = pivot.find_child("WardrobeDoorRight", true, false) as MeshInstance3D
			var moving_collision := pivot.find_child("DoorLeafCollision", true, false) as CollisionShape3D
			if moving_leaf == null or moving_collision == null:
				_fail("Opened wardrobe leaf lost its matching moving collider")
				return
			var expected_open_collision := moving_leaf.transform * Transform3D(
				Basis.IDENTITY, moving_leaf.get_aabb().get_center()
			)
			if not moving_collision.transform.is_equal_approx(expected_open_collision):
				_fail("Wardrobe collider did not rotate with its visual door leaf")
				return
			if (pivot as AnimatableBody3D).sync_to_physics:
				_fail("Wardrobe hinge must remain node-driven; physics synchronization overrides its fitted world transform")
				return
		if opened_left_angle >= 0.0 or opened_right_angle <= 0.0:
			_fail("Wardrobe leaves did not swing inward into the room in opposing directions")
			return
		if (
			absf(opened_left_angle) < 78.0 or absf(opened_left_angle) > 86.0
			or absf(opened_right_angle) < 78.0 or absf(opened_right_angle) > 86.0
		):
			_fail("Wardrobe doors overswung past the intended 82-degree open position: left=%.1f right=%.1f" % [
				opened_left_angle, opened_right_angle
			])
			return
		var opened_left_world_bounds := _global_root_mesh_bounds(left_pivot)
		var opened_right_world_bounds := _global_root_mesh_bounds(right_pivot)
		var opened_carcass_world_bounds := _global_root_mesh_bounds(wardrobe_carcass)
		# Let the physics server process at least one full frame. Node-driven
		# AnimatableBody3D hinges must retain their fitted height instead of being
		# snapped back to their pre-fit transform by physics synchronization.
		await physics_frame
		var post_physics_left_bounds := _global_root_mesh_bounds(left_pivot)
		var post_physics_right_bounds := _global_root_mesh_bounds(right_pivot)
		if (
			post_physics_left_bounds.position.distance_to(opened_left_world_bounds.position) > 0.005
			or post_physics_right_bounds.position.distance_to(opened_right_world_bounds.position) > 0.005
			or absf(post_physics_left_bounds.end.y - opened_left_world_bounds.end.y) > 0.005
			or absf(post_physics_right_bounds.end.y - opened_right_world_bounds.end.y) > 0.005
		):
			_fail("Wardrobe door world-space bounds changed after a physics frame")
			return
		# A symmetric double-door wardrobe does not create different Z-depth
		# centres: both leaves swing forward by the same amount. Verify the actual
		# geometry instead: the panels remain separated across the cabinet width,
		# and their combined centre advances into the room along the depth axis.
		var wardrobe_depth_axis := wardrobe_model.global_transform.basis.z.normalized()
		var wardrobe_width_axis := wardrobe_model.global_transform.basis.x.normalized()
		var opened_leaf_width_separation := absf(
			(opened_right_world_bounds.get_center() - opened_left_world_bounds.get_center()).dot(wardrobe_width_axis)
		)
		if opened_leaf_width_separation < 0.04:
			_fail("Opened wardrobe leaves overlap across the cabinet width: separation=%.3f m" % opened_leaf_width_separation)
			return
		var closed_leaf_pair_center := (closed_left_world_bounds.get_center() + closed_right_world_bounds.get_center()) * 0.5
		var opened_leaf_pair_center := (opened_left_world_bounds.get_center() + opened_right_world_bounds.get_center()) * 0.5
		var forward_swing_distance := absf((opened_leaf_pair_center - closed_leaf_pair_center).dot(wardrobe_depth_axis))
		if forward_swing_distance < 0.12:
			_fail("Opened wardrobe leaves did not swing forward into the room: travel=%.3f m" % forward_swing_distance)
			return
		if closed_left_world_bounds.get_center().distance_to(opened_left_world_bounds.get_center()) < 0.08:
			_fail("Left wardrobe leaf angle changed but its actual world-space geometry did not swing")
			return
		if closed_right_world_bounds.get_center().distance_to(opened_right_world_bounds.get_center()) < 0.08:
			_fail("Right wardrobe leaf angle changed but its actual world-space geometry did not swing")
			return
		# The cabinet faces into the room along world -X. Both leaves must swing
		# into that clearance, not into the adjacent wall or behind the carcass.
		var left_inward_swing := closed_left_world_bounds.get_center().x - opened_left_world_bounds.get_center().x
		var right_inward_swing := closed_right_world_bounds.get_center().x - opened_right_world_bounds.get_center().x
		if left_inward_swing < 0.14 or left_inward_swing > 0.45:
			_fail("Left wardrobe door did not swing cleanly into the room: %.3f m" % left_inward_swing)
			return
		if right_inward_swing < 0.14 or right_inward_swing > 0.45:
			_fail("Right wardrobe door did not swing cleanly into the room: %.3f m" % right_inward_swing)
			return
		if closed_carcass_world_bounds.get_center().distance_to(opened_carcass_world_bounds.get_center()) > 0.001:
			_fail("Wardrobe carcass moved while opening; only door leaves may rotate")
			return
		var subtitle_panel := world.get("subtitle_panel") as PanelContainer
		var subtitle_body := world.get("subtitle_body") as Label
		if subtitle_panel == null or not subtitle_panel.visible or subtitle_body == null or not subtitle_body.text.contains("柜门打开了"):
			_fail("Wardrobe inspection did not display its bottom subtitle")
			return
		world.call("_toggle_wardrobe_interaction")
		if not wardrobe_audio.playing:
			_fail("Closing the wardrobe did not trigger its creak sound")
			return
		var closing_tween := world.get("wardrobe_tween") as Tween
		if closing_tween == null:
			_fail("Wardrobe closing did not create an animation tween")
			return
		await closing_tween.finished
		if bool(world.get("wardrobe_is_open")) or absf(left_pivot.rotation_degrees.y) >= absf(opened_left_angle) or absf(right_pivot.rotation_degrees.y) >= absf(opened_right_angle):
			_fail("Wardrobe did not return both hinged leaves toward their closed positions")
			return
		if not wardrobe_model.visible or not wardrobe_carcass.visible:
			_fail("Closing did not retain the uploaded wardrobe carcass")
			return
		if not subtitle_body.text.contains("柜门"):
			_fail("Wardrobe close feedback did not update the bottom subtitle")
			return
		var closed_again_left_world_bounds := _global_root_mesh_bounds(left_pivot)
		var closed_again_right_world_bounds := _global_root_mesh_bounds(right_pivot)
		if closed_again_left_world_bounds.get_center().distance_to(closed_left_world_bounds.get_center()) > 0.02:
			_fail("Left wardrobe leaf did not return to its original closed world-space placement")
			return
		if closed_again_right_world_bounds.get_center().distance_to(closed_right_world_bounds.get_center()) > 0.02:
			_fail("Right wardrobe leaf did not return to its original closed world-space placement")
			return
		var closed_again_carcass_world_bounds := _global_root_mesh_bounds(wardrobe_carcass)
		if closed_again_carcass_world_bounds.get_center().distance_to(closed_carcass_world_bounds.get_center()) > 0.001:
			_fail("Wardrobe carcass moved during the open/close cycle")
			return

		# Interrupt a live opening halfway through and reverse it immediately.
		# The controller must continue from the current angles, not snap or leave a
		# stale tween that later reopens the doors.
		world.call("_toggle_wardrobe_interaction")
		var interrupted_open_tween := world.get("wardrobe_tween") as Tween
		if interrupted_open_tween == null:
			_fail("Wardrobe could not start an opening animation for interruption testing")
			return
		await create_timer(0.18).timeout
		var mid_left_angle := left_pivot.rotation_degrees.y
		var mid_right_angle := right_pivot.rotation_degrees.y
		if absf(mid_left_angle) < 1.0 or absf(mid_right_angle) < 1.0:
			_fail("Wardrobe opening did not advance before the interruption check")
			return
		world.call("_toggle_wardrobe_interaction")
		var interrupted_close_tween := world.get("wardrobe_tween") as Tween
		if interrupted_close_tween == null or bool(world.get("wardrobe_is_open")):
			_fail("Wardrobe interaction did not reverse the in-progress opening")
			return
		await interrupted_close_tween.finished
		if absf(left_pivot.rotation_degrees.y) > 0.1 or absf(right_pivot.rotation_degrees.y) > 0.1:
			_fail("Interrupted wardrobe opening left one or both doors partially open")
			return
		if bool(world.get("wardrobe_is_open")):
			_fail("Interrupted wardrobe reversal did not finish in the closed state")
			return


	else:
		# The old GLB is intentionally removed while a replacement is being made.
		# Keep the scene's interaction/collision contract and verify the procedural placeholder still animates.
		var fallback_wardrobe := world.get_node_or_null("BedroomFurniture/Wardrobe") as StaticBody3D
		var fallback_area := world.get_node_or_null("BedroomFurniture/WardrobeInteraction") as Area3D
		var fallback_left := world.get("wardrobe_left_door_pivot") as Node3D
		var fallback_right := world.get("wardrobe_right_door_pivot") as Node3D
		var fallback_interior := world.get_node_or_null("BedroomFurniture/Wardrobe/WardrobeAnimatedInterior") as Node3D
		if fallback_wardrobe == null or fallback_area == null or fallback_left == null or fallback_right == null or fallback_interior == null:
			_fail("Temporary wardrobe placeholder lost its body, interaction, articulated doors or interior")
			return
		if not fallback_area.input_ray_pickable or not fallback_area.is_in_group("wardrobe_interaction"):
			_fail("Temporary wardrobe placeholder lost its original ray-pick interaction")
			return
		world.set("wardrobe_is_open", false)
		world.call("_set_wardrobe_visual_state", false, false)
		world.call("_toggle_wardrobe_interaction")
		var fallback_open_tween := world.get("wardrobe_tween") as Tween
		if fallback_open_tween == null or not bool(world.get("wardrobe_is_open")):
			_fail("Temporary wardrobe placeholder could not start opening")
			return
		await fallback_open_tween.finished
		if absf(fallback_left.rotation_degrees.y + 82.0) > 0.1 or absf(fallback_right.rotation_degrees.y - 82.0) > 0.1 or not fallback_interior.visible:
			_fail("Temporary wardrobe placeholder doors/interior did not reach the open state")
			return
		world.call("_toggle_wardrobe_interaction")
		var fallback_close_tween := world.get("wardrobe_tween") as Tween
		if fallback_close_tween == null or bool(world.get("wardrobe_is_open")):
			_fail("Temporary wardrobe placeholder could not start closing")
			return
		await fallback_close_tween.finished
		if absf(fallback_left.rotation_degrees.y) > 0.1 or absf(fallback_right.rotation_degrees.y) > 0.1:
			_fail("Temporary wardrobe placeholder doors did not return to closed position")
			return
		print("Wardrobe handoff mode: old GLB absent; placeholder interaction and door animation passed.")

	# The rear door is a fixed architectural barrier, not an openable prop.
	var rear_door := world.get_node_or_null("BedroomFurniture/RearDoor") as Node3D
	var door_hinge := world.get_node_or_null("BedroomFurniture/RearDoor/Hinge") as Node3D
	var door_frame := world.get_node_or_null("BedroomFurniture/RearDoor/ImportedRearDoorFrame") as MeshInstance3D
	if rear_door == null or door_hinge == null or door_frame == null or door_frame.mesh == null:
		_fail("Imported rear door frame or locked hinge is missing")
		return
	world.call("_toggle_door")
	if bool(world.get("door_is_open")) or not door_hinge.rotation.is_zero_approx():
		_fail("Rear door must remain locked and must not animate open")
		return

	# The uploaded GLB is an independent wooden window frame; the blind is generated separately.
	# Verify the frame, roller, cloth, glass and preserved interaction without duplicate edge bars.
	var curtains := world.get_node_or_null("BedroomFurniture/Curtains") as Node3D
	var curtains_model := world.get_node_or_null("BedroomFurniture/Curtains/OptimizedWindowFrameModel") as Node3D
	var window_root := world.get_node_or_null("BedroomFurniture/Window") as Node3D
	var window_glass := world.get_node_or_null("BedroomFurniture/Window/Glass") as MeshInstance3D
	var night_view := world.get_node_or_null("BedroomFurniture/Window/DistantNightView") as Node3D
	var window_area := world.get_node_or_null("BedroomFurniture/WindowInteraction") as Area3D
	if curtains == null or curtains_model == null or window_root == null or window_glass == null or night_view == null or window_area == null:
		_fail("Window nodes missing: Curtains=%s, ImportedWindowFrame=%s, Window=%s, Glass=%s, NightView=%s, Interaction=%s" % [
			curtains != null, curtains_model != null, window_root != null,
			window_glass != null, night_view != null, window_area != null
		])
		return
	if not bool(curtains_model.get_meta("uses_clear_window_frame_rails", false)):
		_fail("Window frame is not assembled from separate wooden rails around the open glass aperture")
		return
	if night_view.visible or not bool(night_view.get_meta("window_backdrop_geometry_removed", false)):
		_fail("Opaque DistantNightView backplate is still visible behind the clear window glass")
		return
	for backdrop_node in night_view.find_children("*", "MeshInstance3D", true, false):
		var backdrop_mesh := backdrop_node as MeshInstance3D
		if backdrop_mesh != null and backdrop_mesh.visible:
			_fail("Opaque window-backdrop mesh is still visible: " + backdrop_mesh.name)
			return
	if world.get_node_or_null("TwoTallGreyWindowPanes") != null:
		_fail("Legacy grey window pane geometry is still present")
		return
	for legacy_window_mesh_node in window_root.find_children("*", "MeshInstance3D", true, false):
		var legacy_window_mesh := legacy_window_mesh_node as MeshInstance3D
		if legacy_window_mesh != null and legacy_window_mesh != window_glass and legacy_window_mesh.visible:
			_fail("An old opaque window mesh is still visible beside the transparent pane: " + legacy_window_mesh.name)
			return
	var roller_root := curtains.get_node_or_null("NewRollerBlind") as Node3D
	var roller := roller_root.get_node_or_null("RollerCylinder") as MeshInstance3D if roller_root != null else null
	var blind := roller_root.get_node_or_null("DroppedBlindCloth") as MeshInstance3D if roller_root != null else null
	if roller_root == null or roller == null or roller.mesh == null or blind == null or blind.mesh == null or not blind.visible:
		_fail("Independent roller blind assembly is missing its visible cylinder or lowered cloth")
		return
	if window_root.get_node_or_null("WindowDarkEdgeBlockers") != null:
		_fail("Duplicate dark edge blocker bars must not overlap the uploaded wooden window frame")
		return
	if not (roller.mesh is CylinderMesh) or not (blind.mesh is ArrayMesh):
		_fail("Roller blind must use a cylinder and a continuous pleated ArrayMesh cloth surface")
		return
	var curtain_surface := blind.mesh as ArrayMesh
	if curtain_surface.get_surface_count() != 1 or curtain_surface.get_aabb().size.z < 0.055:
		_fail("Curtain mesh has no clearly readable alternating cloth folds")
		return
	var curtain_arrays := curtain_surface.surface_get_arrays(0)
	var curtain_vertices := curtain_arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var curtain_normals := curtain_arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array
	var curtain_tangents := curtain_arrays[Mesh.ARRAY_TANGENT] as PackedFloat32Array
	if curtain_vertices.is_empty() or curtain_normals.size() != curtain_vertices.size() or curtain_tangents.size() != curtain_vertices.size() * 4:
		_fail("Curtain cloth is missing per-vertex normals or the tangent basis required by its normal map")
		return
	for sample_index in range(0, curtain_vertices.size(), 37):
		if absf(curtain_normals[sample_index].length() - 1.0) > 0.02:
			_fail("Curtain vertex normals are not normalized")
			return
		var tangent_offset := sample_index * 4
		var tangent_direction := Vector3(curtain_tangents[tangent_offset], curtain_tangents[tangent_offset + 1], curtain_tangents[tangent_offset + 2])
		if absf(tangent_direction.length() - 1.0) > 0.02 or absf(absf(curtain_tangents[tangent_offset + 3]) - 1.0) > 0.001:
			_fail("Curtain normal-map tangent data is invalid")
			return
	var blind_lowered_position := blind.position
	var blind_lowered_scale := blind.scale
	var blind_collision := roller_root.get_node_or_null("AnimatedCurtainCollision/CurtainClothCollider") as CollisionShape3D
	if blind_collision == null or not (blind_collision.shape is BoxShape3D):
		_fail("Imported curtain is missing its physical cloth collider")
		return
	var blind_collision_full_height := (blind_collision.shape as BoxShape3D).size.y
	var blind_body := blind_collision.get_parent() as CollisionObject3D
	if blind_body == null or blind_body.collision_layer != 0 or blind_body.collision_mask != 0:
		_fail("Curtain cloth must not remain a solid collision wall in front of the window")
		return
	var curtain_area := roller_root.get_node_or_null("CurtainInteraction") as Area3D
	if curtain_area == null or not curtain_area.is_in_group("curtain_interaction") or not curtain_area.monitoring or not curtain_area.monitorable or not curtain_area.input_ray_pickable or curtain_area.collision_layer != 2:
		_fail("Live cloth does not have its own active, ray-pickable CurtainInteraction Area")
		return
	if window_area.collision_layer != 2 or not window_area.input_ray_pickable or window_area.monitoring or window_area.monitorable:
		_fail("Window glass must have a shallow ray-pick Area that remains disabled while the curtain is lowered")
		return
	world.call("_toggle_window_blind")
	var raising_tween := world.get("window_blind_tween") as Tween
	if not bool(world.get("window_blind_is_raised")) or raising_tween == null:
		_fail("Window interaction did not start the blind raising animation")
		return
	await raising_tween.finished
	if blind.position.distance_to(world.get("window_blind_raised_position")) > 0.01 or blind.scale.y >= blind_lowered_scale.y * 0.2:
		_fail("Window blind did not visibly retract toward the roller")
		return
	if (blind_collision.shape as BoxShape3D).size.y >= blind_collision_full_height * 0.2 or blind_collision.position.distance_to(world.get("window_blind_raised_position")) > 0.01:
		_fail("Raised curtain collider did not shrink and rise with the cloth")
		return
	# A ray through the raised cloth plane must still be allowed to reach the
	# window interaction target; the curtain's own body is not an occluder.
	var raised_probe_origin := window_area.global_position + Vector3(1.0, 0.0, 0.0)
	var raised_probe_end := Vector3(
		window_area.global_position.x - 0.45,
		blind.global_position.y,
		window_area.global_position.z
	)
	if not bool(world.call("_has_clear_interaction_line", raised_probe_origin, raised_probe_end, window_area)):
		_fail("Raised curtain collider still blocks the window interaction line")
		return
	if not window_area.monitoring or not window_area.monitorable or not window_area.input_ray_pickable or window_area.collision_layer != 2:
		_fail("Window glass Area was not enabled after the curtain finished raising")
		return
	var raised_curtain_area_collision := curtain_area.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var raised_curtain_area_box := raised_curtain_area_collision.shape as BoxShape3D if raised_curtain_area_collision != null else null
	var raised_curtain_area_height := raised_curtain_area_box.size.y * raised_curtain_area_collision.global_transform.basis.y.length() if raised_curtain_area_box != null else 0.0
	if (
		curtain_area.scale.y < 0.98
		or absf(raised_curtain_area_height - 0.30) > 0.02
		or curtain_area.position.distance_to(world.get("window_blind_raised_position")) > 0.01
	):
		_fail("CurtainInteraction did not retain a stable 30 cm touch hotspot at the raised roller")
		return
	if not bool(world.call("_e2e_aim_at_target", "BedroomFurniture/WindowInteraction", Vector3.RIGHT)):
		_fail("Could not aim at the separate glass interaction Area after raising the curtain")
		return
	await physics_frame
	await physics_frame
	if world.call("_get_look_target") != window_area:
		_fail("Raised window did not become the actual centre-ray interaction target")
		return
	# The curtain interaction's field-note is intentionally modal. Dismiss it before
	# exercising the separate glass target, just as a player would tap to continue.
	var previous_dialogue: Variant = world.get("dialogue_ui")
	if previous_dialogue != null and bool(previous_dialogue.call("is_dialogue_open")):
		previous_dialogue.call("close_dialogue")
		await process_frame
	world.call("_interact_with_target", window_area)
	if int(world.get("window_interaction_count")) != 1 or not str(world.get("subtitle_body").text).contains("玻璃") or not bool(world.get("window_blind_is_raised")):
		_fail("Interacting with the raised glass did not show the window response while keeping the curtain raised")
		return
	world.call("_toggle_window_blind")
	var lowering_tween := world.get("window_blind_tween") as Tween
	if bool(world.get("window_blind_is_raised")) or lowering_tween == null:
		_fail("Window interaction did not start the blind lowering animation")
		return
	await lowering_tween.finished
	if blind.position.distance_to(blind_lowered_position) > 0.01 or absf(blind.scale.y - blind_lowered_scale.y) > 0.01:
		_fail("Window blind did not return to its fully lowered state")
		return
	var lowered_curtain_area_box := (curtain_area.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
	var original_curtain_area_height := float(curtain_area.get_meta("full_cloth_hitbox_height", 0.0))
	if absf(lowered_curtain_area_box.size.y - original_curtain_area_height) > 0.01:
		_fail("Lowered curtain interaction did not restore its full cloth hitbox")
		return
	if absf((blind_collision.shape as BoxShape3D).size.y - blind_collision_full_height) > 0.01 or blind_collision.position.distance_to(blind_lowered_position) > 0.01:
		_fail("Lowered curtain collider did not restore its full dimensions")
		return
	if window_area.monitoring or window_area.monitorable:
		_fail("Window glass target remained enabled after the curtain was lowered")
		return
	var moon := night_view.get_node_or_null("Moon") as MeshInstance3D
	if moon != null and moon.visible:
		_fail("The obsolete bright moon sphere must be hidden; the night sky is supplied by the window background")
		return
	print("Window/curtain smoke: wardrobe animation passed and obsolete moon sphere is hidden.")
	if curtains == null or curtains_model == null or window_root == null:
		_fail("Optimized window assembly was not instantiated under the existing window/curtain nodes")
		return
	for wall_part_path in ["Room/LeftWall/Collision", "Room/LeftWallFront/Collision", "Room/LeftWallSill/Collision", "Room/LeftWallHeader/Collision"]:
		var wall_part := world.get_node_or_null(wall_part_path) as CollisionShape3D
		if wall_part == null or not (wall_part.shape is BoxShape3D):
			_fail("Window wall opening is missing a structural wall/collision segment: " + wall_part_path)
			return
	var sill_shape := (world.get_node("Room/LeftWallSill/Collision") as CollisionShape3D).shape as BoxShape3D
	var header_shape := (world.get_node("Room/LeftWallHeader/Collision") as CollisionShape3D).shape as BoxShape3D
	if sill_shape.size.x <= 0.0 or sill_shape.size.y <= 0.0 or sill_shape.size.z <= 0.0 or header_shape.size.x <= 0.0 or header_shape.size.y <= 0.0 or header_shape.size.z <= 0.0:
		_fail("Window sill/header collision segments have no usable volume")
		return
	var rear_wall_collision := world.get_node("Room/LeftWall/Collision") as CollisionShape3D
	var front_wall_collision := world.get_node("Room/LeftWallFront/Collision") as CollisionShape3D
	var sill_collision := world.get_node("Room/LeftWallSill/Collision") as CollisionShape3D
	var header_collision := world.get_node("Room/LeftWallHeader/Collision") as CollisionShape3D
	var rear_shape := rear_wall_collision.shape as BoxShape3D
	var front_shape := front_wall_collision.shape as BoxShape3D
	var rear_scale := rear_wall_collision.global_transform.basis.get_scale()
	var front_scale := front_wall_collision.global_transform.basis.get_scale()
	var sill_scale := sill_collision.global_transform.basis.get_scale()
	var header_scale := header_collision.global_transform.basis.get_scale()
	var wall_cutout_near_z := rear_wall_collision.global_position.z + rear_shape.size.z * absf(rear_scale.z) * 0.5
	var wall_cutout_far_z := front_wall_collision.global_position.z - front_shape.size.z * absf(front_scale.z) * 0.5
	var sill_near_z := sill_collision.global_position.z - sill_shape.size.z * absf(sill_scale.z) * 0.5
	var sill_far_z := sill_collision.global_position.z + sill_shape.size.z * absf(sill_scale.z) * 0.5
	var header_near_z := header_collision.global_position.z - header_shape.size.z * absf(header_scale.z) * 0.5
	var header_far_z := header_collision.global_position.z + header_shape.size.z * absf(header_scale.z) * 0.5
	var opening_near_z := maxf(sill_near_z, header_near_z)
	var opening_far_z := minf(sill_far_z, header_far_z)
	var aperture_edge_mismatch := maxf(
		absf(opening_near_z - wall_cutout_near_z),
		absf(opening_far_z - wall_cutout_far_z)
	)
	if aperture_edge_mismatch > 0.02:
		_fail("Window sill/header supports do not align with the wall cut-out (%.3f m mismatch)" % aperture_edge_mismatch)
		return
	var opening_bottom_y := sill_collision.global_position.y + sill_shape.size.y * absf(sill_scale.y) * 0.5
	var opening_top_y := header_collision.global_position.y - header_shape.size.y * absf(header_scale.y) * 0.5
	var ceiling := world.get_node_or_null("Room/Ceiling") as MeshInstance3D
	if ceiling == null:
		_fail("Room ceiling mesh is missing; cannot verify the window header junction")
		return
	var ceiling_bounds := _global_root_mesh_bounds(ceiling)
	var header_ceiling_clearance := ceiling_bounds.position.y - opening_top_y
	if absf(header_ceiling_clearance - 0.02) > 0.003:
		_fail("Window header must sit 2 cm below the ceiling underside to avoid coplanar z-fighting: opening=%.3f m, ceiling=%.3f m" % [
			opening_top_y,
			ceiling_bounds.position.y
		])
		return
	var expected_center := Vector3(
		rear_wall_collision.global_position.x,
		(opening_bottom_y + opening_top_y) * 0.5,
		(opening_near_z + opening_far_z) * 0.5
	)
	var measured_opening_width := opening_far_z - opening_near_z
	var measured_opening_height := opening_top_y - opening_bottom_y
	var rear_wall_visual := world.get_node_or_null("Room/LeftWall/Mesh") as MeshInstance3D
	var front_wall_visual := world.get_node_or_null("Room/LeftWallFront/Mesh") as MeshInstance3D
	var sill_wall_visual := world.get_node_or_null("Room/LeftWallSill/Mesh") as MeshInstance3D
	var header_wall_visual := world.get_node_or_null("Room/LeftWallHeader/Mesh") as MeshInstance3D
	if rear_wall_visual == null or front_wall_visual == null or sill_wall_visual == null or header_wall_visual == null:
		_fail("Window aperture wall visuals are missing")
		return
	var rear_wall_bounds := _global_root_mesh_bounds(rear_wall_visual)
	var front_wall_bounds := _global_root_mesh_bounds(front_wall_visual)
	var sill_wall_bounds := _global_root_mesh_bounds(sill_wall_visual)
	var header_wall_bounds := _global_root_mesh_bounds(header_wall_visual)
	if (
		rear_wall_bounds.end.z > opening_near_z + 0.02
		or front_wall_bounds.position.z < opening_far_z - 0.02
		or sill_wall_bounds.end.y > opening_bottom_y + 0.02
		or header_wall_bounds.position.y < opening_top_y - 0.02
	):
		_fail("Opaque wall meshes intrude into the measured window aperture; the opening is blocked visually")
		return
	var lowered_cloth_world_height := blind.get_aabb().size.y * blind.global_transform.basis.y.length()
	if lowered_cloth_world_height < measured_opening_height * 0.90:
		_fail("Lowered curtain does not cover the full window opening: %.3f / %.3f m" % [lowered_cloth_world_height, measured_opening_height])
		return
	var wall_thickness_world := rear_shape.size.x * absf(rear_scale.x)
	var wall_inner_face_x := rear_wall_collision.global_position.x + wall_thickness_world * 0.5
	if not is_equal_approx(window_root.global_position.y, expected_center.y) or not is_equal_approx(window_root.global_position.z, expected_center.z):
		_fail("Window glass is not centred in the wall opening")
		return
	var glass_plane_x := window_glass.global_position.x
	if not is_equal_approx(glass_plane_x, wall_inner_face_x):
		_fail("Window glass is hidden inside the wall instead of sitting at the inner wall face")
		return
	var glass_bounds := window_glass.get_aabb()
	var glass_world_width := glass_bounds.size.x * window_glass.global_transform.basis.x.length()
	var glass_world_height := glass_bounds.size.y * window_glass.global_transform.basis.y.length()
	if glass_world_width < measured_opening_width or glass_world_height < measured_opening_height:
		_fail("Window glass does not fully cover the measured wall aperture: %.3f x %.3f m" % [glass_world_width, glass_world_height])
		return
	# The opening must remain clear behind the glass: no opaque sky/backing mesh
	# is allowed to cover the view into the room environment.
	if night_view.visible or not bool(night_view.get_meta("window_backdrop_geometry_removed", false)):
		_fail("Opaque night-sky backing must be removed behind the transparent window glass")
		return
	if not is_equal_approx(curtains.global_position.y, expected_center.y) or not is_equal_approx(curtains.global_position.z, expected_center.z):
		_fail("Imported window frame is not centred on the wall opening")
		return
	var window_area_collision := window_area.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var window_area_box := window_area_collision.shape as BoxShape3D if window_area_collision != null else null
	if window_area_box == null:
		_fail("Window glass hitbox is missing its fitted BoxShape3D")
		return
	var window_area_scale := window_area_collision.global_transform.basis.get_scale()
	var window_hitbox_world_width := window_area_box.size.x * absf(window_area_scale.x)
	var window_hitbox_world_height := window_area_box.size.y * absf(window_area_scale.y)
	if (
		absf(window_hitbox_world_width - measured_opening_width * 0.92) > 0.02
		or absf(window_hitbox_world_height - measured_opening_height * 0.76) > 0.02
	):
		_fail("Shallow window glass hitbox must cover 76% of the aperture and leave the upper roller strip clear")
		return
	var area_depth_world := window_area_box.size.z * absf(window_area_scale.z)
	if area_depth_world < 0.12 or area_depth_world > 0.16:
		_fail("Window glass hitbox is not shallow enough to leave the curtain interaction unobstructed")
		return
	if window_area.collision_layer != 2 or window_area.collision_mask != 0 or window_area.monitoring or window_area.monitorable or not window_area.input_ray_pickable:
		_fail("Window glass target must keep its dedicated ray-pick area disabled while the curtain is lowered")
		return
	var expected_area_center := window_glass.global_position + Vector3(0.055, 0.0, 0.0)
	if window_area == null or window_area.global_position.distance_to(expected_area_center) > 0.002:
		_fail("Window glass target is not aligned to the actual pane")
		return
	var glass_hitbox_vertical_offset := window_area_collision.position.y * absf(window_area_scale.y)
	if absf(glass_hitbox_vertical_offset + measured_opening_height * 0.10) > 0.02:
		_fail("Window glass hitbox must remain below the reserved upper roller interaction strip")
		return
	var imported_window_bounds := _global_root_mesh_bounds(curtains_model)
	var frame_parts := _mesh_instances(curtains_model)
	if frame_parts.size() != 5:
		_fail("Window frame must contain five separate rails and no opaque backing panel")
		return
	for frame_part in frame_parts:
		var frame_mesh := frame_part as MeshInstance3D
		if frame_mesh == null or not frame_mesh.visible or not bool(frame_mesh.get_meta("is_clear_window_frame_rail", false)):
			_fail("Window frame contains an unexpected opaque or hidden mesh")
			return
		var frame_part_bounds := _global_root_mesh_bounds(frame_mesh)
		if (
			frame_part_bounds.size.y > measured_opening_height * 0.80
			and frame_part_bounds.size.z > measured_opening_width * 0.80
		):
			_fail("A solid mesh still spans most of the transparent window aperture")
			return
	var blind_world_bounds := _global_root_mesh_bounds(blind)
	var expected_frame_depth := minf(0.065, maxf(0.04, wall_thickness_world * 0.14))
	# Validate the cloth panel itself against the frame/wall plane. The roller
	# cylinder is intentionally wider than the cloth and its outer edge may
	# sit closer to the frame; using the complete roller-root AABB here measured
	# the cylinder radius instead of the curtain's actual room-side clearance.
	var curtain_clearance := blind_world_bounds.position.x - maxf(imported_window_bounds.end.x, wall_inner_face_x)
	if curtain_clearance < 0.015:
		_fail("Animated curtain cloth is hidden by or too close to the wall/frame (clearance %.3f m)" % curtain_clearance)
		return
	print("Window assembly bounds diagnostic: bounds=%s expected depth/width/height=%s/%s/%s wrapper_scale=%s curtains_global_scale=%s" % [
		str(imported_window_bounds),
		str(expected_frame_depth),
		str(measured_opening_width),
		str(measured_opening_height),
		str(curtains_model.scale),
		str(curtains.global_transform.basis.get_scale())
	])
	if (
		absf(imported_window_bounds.size.x - expected_frame_depth) > 0.02
		or absf(imported_window_bounds.size.z - measured_opening_width) > 0.02
		or absf(imported_window_bounds.size.y - measured_opening_height) > 0.02
	):
		# Report each contributor separately. The combined AABB alone cannot tell
		# whether the uploaded GLB or generated wooden side jambs exceed the aperture.
		for mesh_node in _mesh_instances(curtains_model):
			if mesh_node.mesh == null:
				continue
			var mesh_bounds := AABB()
			var has_mesh_bounds := false
			var local_mesh_bounds := mesh_node.get_aabb()
			for corner_index in range(8):
				var world_point := mesh_node.global_transform * local_mesh_bounds.get_endpoint(corner_index)
				if not has_mesh_bounds:
					mesh_bounds = AABB(world_point, Vector3.ZERO)
					has_mesh_bounds = true
				else:
					mesh_bounds = mesh_bounds.expand(world_point)
			print("Window assembly contributor: path=%s visible=%s local_scale=%s global_scale=%s world_bounds=%s" % [
				str(mesh_node.get_path()),
				str(mesh_node.visible),
				str(mesh_node.scale),
				str(mesh_node.global_transform.basis.get_scale()),
				str(mesh_bounds)
			])
		_fail("Imported window frame assembly bounds do not match the fitted wall opening")
		return
	# The imported frame itself must span the opening; do not accept generated
	# side fillers, which previously created thick doubled borders at both edges.
	if curtains_model.get_node_or_null("WindowFrameSideFillers") != null:
		_fail("Generated window side fillers must remain absent; the imported frame is fitted directly to the aperture")
		return
	if imported_window_bounds.position.x > wall_inner_face_x + 0.01 or imported_window_bounds.end.x < wall_inner_face_x + 0.005:
		_fail("Imported window frame is buried in the wall or does not protrude into the room")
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
			var material := mesh_instance.get_active_material(surface_index) as Material
			if material == null:
				_fail("Imported window/curtain surface is missing its material")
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
	if window_glass == null or not window_glass.visible or night_view == null or night_view.visible:
		_fail("Transparent window glass must stay visible while the opaque night-sky backing stays removed")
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
	# These legacy trim meshes may be nested under Window or directly under
	# BedroomFurniture depending on scene layout. Search the whole furniture
	# subtree so the regression check catches both arrangements.
	var furniture_root := world.get_node_or_null("BedroomFurniture") as Node3D
	if furniture_root == null:
		_fail("BedroomFurniture root is missing while checking legacy window trim overlays")
		return
	for overlay_name in ["WindowSillDetail", "WindowInnerHeaderTrim", "WindowInnerLeftTrim", "WindowInnerRightTrim"]:
		for candidate in furniture_root.find_children(overlay_name, "MeshInstance3D", true, false):
			var legacy_overlay := candidate as MeshInstance3D
			if legacy_overlay != null and legacy_overlay.visible:
				_fail("Obsolete window trim remains visible over the imported frame: " + overlay_name)
				return
	if window_area == null or not window_area.input_ray_pickable or not window_area.is_in_group("window_interaction"):
		_fail("Original WindowInteraction ray-pick area or group was lost")
		return
	var window_area_shape := window_area.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if window_area_shape == null or window_area_shape.shape == null:
		_fail("Original window interaction collision shape is missing")
		return

	# Validate the actual window and blind materials before simulating the failure fallback.
	var live_blind := curtains.get_node_or_null("NewRollerBlind/DroppedBlindCloth") as MeshInstance3D
	if live_blind == null or not live_blind.visible or not (live_blind.material_override is StandardMaterial3D):
		_fail("Live roller blind is missing its visible PBR linen surface")
		return
	if not bool(live_blind.get_meta("uses_fabric086_pbr", false)):
		_fail("Live roller blind did not mark its Fabric086 PBR material as active")
		return
	var blind_pbr := live_blind.material_override as StandardMaterial3D
	if not bool(live_blind.get_meta("has_analytic_normals_and_tangents", false)) or int(live_blind.get_meta("curtain_fold_count", 0)) != 16:
		_fail("Live curtain is missing the denser, tangent-ready pleated cloth surface")
		return
	if (
		blind_pbr.albedo_texture == null
		or blind_pbr.albedo_texture.resource_path != "res://Fabric086_1K-JPG_Color.jpg"
		or not blind_pbr.normal_enabled
		or blind_pbr.normal_texture == null
		or blind_pbr.normal_texture.resource_path != "res://Fabric086_1K-JPG_NormalGL.jpg"
		or blind_pbr.roughness_texture == null
		or blind_pbr.roughness_texture.resource_path != "res://Fabric086_1K-JPG_Roughness.jpg"
		or not blind_pbr.heightmap_enabled
		or blind_pbr.heightmap_texture == null
		or blind_pbr.heightmap_texture.resource_path != "res://Fabric086_1K-JPG_Displacement.jpg"
		or blind_pbr.roughness_texture_channel != 4
		or absf(blind_pbr.uv1_scale.x - 3.2) > 0.01
		or absf(blind_pbr.uv1_scale.y - 2.4) > 0.01
		or blind_pbr.normal_scale < 0.68
		or blind_pbr.normal_scale > 0.78
		or absf(blind_pbr.heightmap_scale - 0.018) > 0.002
		or blind_pbr.roughness < 0.95
		or blind_pbr.metallic > 0.01
		or blind_pbr.albedo_color.r < 0.20
		or blind_pbr.albedo_color.r > 0.28
		or blind_pbr.albedo_color.g < 0.21
		or blind_pbr.albedo_color.g > 0.29
		or blind_pbr.albedo_color.b < 0.24
		or blind_pbr.albedo_color.b > 0.32
		or not blind_pbr.emission_enabled
		or blind_pbr.emission_texture == null
		or blind_pbr.emission_texture != blind_pbr.albedo_texture
		or blind_pbr.emission_energy_multiplier < 0.015
		or blind_pbr.emission_energy_multiplier > 0.025
	):
		_fail("Visible roller blind must use Fabric086 colour/normal/roughness/height maps with subtle relief and restrained emission")
		return
	var live_window_glass := world.get_node_or_null("BedroomFurniture/Window/Glass") as MeshInstance3D
	if live_window_glass == null or not (live_window_glass.material_override is StandardMaterial3D):
		_fail("Window glass is missing its dedicated tinted glazing material")
		return
	var live_glass_material := live_window_glass.material_override as StandardMaterial3D
	if not bool(live_window_glass.get_meta("uses_tinted_window_glass", false)) or live_glass_material.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA or live_glass_material.albedo_color.a > 0.06:
		_fail("Window glass must remain optically clear so the night scenery is not blocked")
		return
	var imported_frame := curtains.get_node_or_null("OptimizedWindowFrameModel") as Node3D
	var has_wood_pbr := false
	if imported_frame != null:
		for candidate in imported_frame.find_children("*", "MeshInstance3D", true, false):
			var frame_mesh := candidate as MeshInstance3D
			if frame_mesh != null and frame_mesh.visible and bool(frame_mesh.get_meta("uses_wood036_pbr", false)):
				has_wood_pbr = true
				for surface_index in range(frame_mesh.mesh.get_surface_count()):
					var wood_surface := frame_mesh.get_surface_override_material(surface_index) as StandardMaterial3D
					if (
						wood_surface == null
						or wood_surface.albedo_texture == null
						or wood_surface.albedo_texture.resource_path != "res://Wood036_2K-JPG_Color.jpg"
						or not wood_surface.normal_enabled
						or wood_surface.normal_texture == null
						or wood_surface.roughness_texture == null
					):
						_fail("Visible imported window frame is missing the Wood036 albedo/normal/roughness PBR texture set")
						return
	if not has_wood_pbr:
		_fail("Imported window frame has no visible Wood036 PBR material assignment")
		return

	# Simulate fallback after removing the primary open frame and roller.
	var primary_clear_frame := curtains.get_node_or_null("OptimizedWindowFrameModel") as Node3D
	if primary_clear_frame != null:
		primary_clear_frame.queue_free()
	var imported_blind_root := curtains.get_node_or_null("NewRollerBlind") as Node3D
	if imported_blind_root != null:
		imported_blind_root.queue_free()
	await process_frame
	world.set("window_blind_mesh", null)
	await process_frame
	world.call("_setup_fallback_window_blind")
	await process_frame
	var fallback_frame := world.get_node_or_null("FallbackClearWindowFrameAssembly") as Node3D
	if fallback_frame == null or not bool(fallback_frame.get_meta("uses_clear_window_frame_rails", false)):
		_fail("Fallback did not rebuild a transparent aperture with separate wooden rails")
		return
	var fallback_legacy_frame := window_root.get_node_or_null("Frame") as MeshInstance3D
	if fallback_legacy_frame != null and fallback_legacy_frame.visible:
		_fail("Fallback left the old opaque window frame visible")
		return
	var fallback_root := world.get_node_or_null("FallbackAnimatedCurtain") as Node3D
	var fallback_cloth := fallback_root.get_node_or_null("FallbackCurtainCloth") as MeshInstance3D if fallback_root != null else null
	var fallback_collider := fallback_root.get_node_or_null("FallbackCurtainCollision/CurtainClothCollider") as CollisionShape3D if fallback_root != null else null
	if fallback_collider == null or not (fallback_collider.shape is BoxShape3D):
		_fail("Fallback curtain is missing its moving physical collider")
		return
	var fallback_body := fallback_collider.get_parent() as CollisionObject3D
	if fallback_body == null or fallback_body.collision_layer != 0 or fallback_body.collision_mask != 0:
		_fail("Fallback curtain must not block player movement or the window interaction")
		return
	if fallback_cloth == null or not fallback_cloth.visible:
		_fail("Failure-safe fallback curtain was not created as a visible room-side cloth")
		return
	if not bool(fallback_cloth.get_meta("uses_fabric086_pbr", false)) or not (fallback_cloth.material_override is StandardMaterial3D):
		_fail("Failure-safe curtain must also use the Fabric086 PBR material")
		return
	var fallback_fabric := fallback_cloth.material_override as StandardMaterial3D
	if (
		fallback_fabric.albedo_texture == null
		or fallback_fabric.albedo_texture.resource_path != "res://Fabric086_1K-JPG_Color.jpg"
		or fallback_fabric.normal_texture == null
		or fallback_fabric.normal_texture.resource_path != "res://Fabric086_1K-JPG_NormalGL.jpg"
		or fallback_fabric.roughness_texture == null
		or fallback_fabric.roughness_texture.resource_path != "res://Fabric086_1K-JPG_Roughness.jpg"
		or not fallback_fabric.heightmap_enabled
		or fallback_fabric.heightmap_texture == null
		or fallback_fabric.heightmap_texture.resource_path != "res://Fabric086_1K-JPG_Displacement.jpg"
		or fallback_fabric.roughness_texture_channel != 4
		or fallback_fabric.normal_scale < 0.55
		or fallback_fabric.normal_scale > 0.85
		or fallback_fabric.heightmap_scale <= 0.0
		or fallback_fabric.heightmap_scale > 0.05
		or fallback_fabric.roughness < 0.95
		or absf(fallback_fabric.uv1_scale.x - 3.2) > 0.01
		or absf(fallback_fabric.uv1_scale.y - 2.4) > 0.01
		or fallback_fabric.normal_scale < 0.68
		or fallback_fabric.normal_scale > 0.78
		or fallback_fabric.albedo_color.r < 0.20
		or fallback_fabric.albedo_color.r > 0.28
		or fallback_fabric.albedo_color.g < 0.21
		or fallback_fabric.albedo_color.g > 0.29
		or fallback_fabric.albedo_color.b < 0.24
		or fallback_fabric.albedo_color.b > 0.32
		or not fallback_fabric.emission_enabled
		or fallback_fabric.emission_texture != fallback_fabric.albedo_texture
		or fallback_fabric.emission_energy_multiplier < 0.015
		or fallback_fabric.emission_energy_multiplier > 0.025
	):
		_fail("Failure-safe curtain is missing the complete Fabric086 PBR material or its subtle surface relief")
		return
	var fallback_glass := world.get_node_or_null("BedroomFurniture/Window/Glass") as MeshInstance3D
	var fallback_wall_inner_x := rear_wall_collision.global_position.x + wall_thickness_world * 0.5
	if fallback_glass == null or absf(fallback_glass.global_position.x - fallback_wall_inner_x) > 0.02:
		_fail("Fallback glass remained buried behind the wall instead of sitting at the inner wall face")
		return
	var fallback_area := world.get_node_or_null("BedroomFurniture/WindowInteraction") as Area3D
	var fallback_curtain_area := fallback_root.get_node_or_null("CurtainInteraction") as Area3D if fallback_root != null else null
	if fallback_area == null or fallback_area.global_position.x <= fallback_wall_inner_x + 0.02:
		_fail("Fallback glass interaction volume was not placed on the room side of the pane")
		return
	if fallback_curtain_area == null or not fallback_curtain_area.monitoring or fallback_area.monitoring:
		_fail("Fallback curtain and glass interaction Areas are not separated while lowered")
		return
	world.call("_toggle_window_blind")
	var fallback_raise_tween := world.get("window_blind_tween") as Tween
	if fallback_raise_tween == null:
		_fail("Fallback curtain did not start its raising animation")
		return
	await fallback_raise_tween.finished
	if fallback_cloth.position.distance_to(world.get("window_blind_raised_position")) > 0.01 or fallback_cloth.scale.y >= 0.2:
		_fail("Failure-safe curtain did not visibly raise")
		return
	if (fallback_collider.shape as BoxShape3D).size.y >= 0.2 or fallback_collider.position.distance_to(world.get("window_blind_raised_position")) > 0.01:
		_fail("Raised fallback curtain collider did not shrink and rise with the cloth")
		return
	var fallback_probe_origin := fallback_area.global_position + Vector3(1.0, 0.0, 0.0)
	var fallback_probe_end := Vector3(
		fallback_area.global_position.x - 0.45,
		fallback_cloth.global_position.y,
		fallback_area.global_position.z
	)
	if not bool(world.call("_has_clear_interaction_line", fallback_probe_origin, fallback_probe_end, fallback_area)):
		_fail("Raised fallback curtain collider still blocks the window interaction line")
		return
	var fallback_curtain_area_collision := fallback_curtain_area.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var fallback_curtain_area_box := fallback_curtain_area_collision.shape as BoxShape3D if fallback_curtain_area_collision != null else null
	var fallback_curtain_area_height := fallback_curtain_area_box.size.y * fallback_curtain_area_collision.global_transform.basis.y.length() if fallback_curtain_area_box != null else 0.0
	if not fallback_area.monitoring or not fallback_area.monitorable or absf(fallback_curtain_area_height - 0.30) > 0.02:
		_fail("Fallback glass target did not enable below the stable 30 cm roller hotspot")
		return
	world.call("_toggle_window_blind")
	var fallback_lower_tween := world.get("window_blind_tween") as Tween
	if fallback_lower_tween == null:
		_fail("Fallback curtain did not start its lowering animation")
		return
	await fallback_lower_tween.finished
	if fallback_cloth.position.length() > 0.01 or absf(fallback_cloth.scale.y - 1.0) > 0.01:
		_fail("Failure-safe curtain did not return to its lowered state")
		return
	if fallback_area.monitoring or fallback_area.monitorable:
		_fail("Fallback glass target remained enabled after the curtain was lowered")
		return
	var fallback_lowered_area_box := (fallback_curtain_area.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
	var fallback_full_area_height := float(fallback_curtain_area.get_meta("full_cloth_hitbox_height", 0.0))
	if absf(fallback_lowered_area_box.size.y - fallback_full_area_height) > 0.01:
		_fail("Fallback lowered curtain did not restore its full interaction height")
		return
	print("Window/curtain smoke: imported frame and fallback glass/cloth/interaction paths passed.")
	world.queue_free()
	await process_frame
	print("Imported furniture smoke test passed: computer CRT fit, wardrobe handoff placeholder, visible wall aperture, imported/fallback curtains and original interaction.")
	quit(0)

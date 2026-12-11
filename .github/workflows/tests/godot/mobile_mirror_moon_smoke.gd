extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _fail(message: String) -> void:
	push_error("Mobile mirror / moon smoke failed: " + message)
	quit(1)


func _through_glass(mirror: MeshInstance3D, eye: Vector3, point: Vector3, plane_point: Vector3, normal: Vector3) -> bool:
	var direction := point - eye
	var d := direction.dot(normal)
	if d <= 0.001:
		return false
	var t := (plane_point - eye).dot(normal) / d
	if t <= 0.0 or t >= 1.0:
		return false
	var local := mirror.to_local(eye + t * direction)
	return mirror.get_aabb().grow(0.015).has_point(local)


func _moon_is_clear_of_canopy(exterior: Node3D, eye: Vector3, moon: MeshInstance3D) -> bool:
	var radius := (moon.mesh as SphereMesh).radius * moon.scale.x * 0.82
	var samples := PackedVector3Array([
		Vector3.ZERO, Vector3.RIGHT * radius, Vector3.LEFT * radius,
		Vector3.UP * radius, Vector3.DOWN * radius,
	])
	for child in exterior.get_children():
		if not child is MultiMeshInstance3D or not str(child.name).begins_with("Forest"):
			continue
		var batch := child as MultiMeshInstance3D
		if not ("Canop" in str(batch.name) or "Leaf" in str(batch.name)):
			continue
		var mesh := batch.multimesh.mesh
		var faces := mesh.get_faces()
		var bounds := mesh.get_aabb()
		# Reading the packed transforms also works with the headless renderer.
		var transforms := batch.multimesh.get_buffer()
		for i in range(0, transforms.size(), 12):
			var inverse := (batch.transform * Transform3D(
				Vector3(transforms[i], transforms[i + 4], transforms[i + 8]),
				Vector3(transforms[i + 1], transforms[i + 5], transforms[i + 9]),
				Vector3(transforms[i + 2], transforms[i + 6], transforms[i + 10]),
				Vector3(transforms[i + 3], transforms[i + 7], transforms[i + 11])
			)).affine_inverse()
			var local_eye := inverse * eye
			for sample in samples:
				var local_target := inverse * (moon.position + sample)
				if not bounds.intersects_segment(local_eye, local_target):
					continue
				for triangle in range(0, faces.size(), 3):
					if Geometry3D.segment_intersects_triangle(local_eye, local_target, faces[triangle], faces[triangle + 1], faces[triangle + 2]) != null:
						return false
	return true


func _run() -> void:
	var world := (load("res://main_world.tscn") as PackedScene).instantiate() as Node3D
	world.set("force_mobile_asset_budget_for_tests", true)
	root.add_child(world)
	world.set_process(false)
	world.set_physics_process(false)
	await process_frame

	var camera := world.get_node("Player/Head/Camera3D") as Camera3D
	var original_camera_transform := camera.transform
	var reflected := world.get("mirror_reflection_camera") as Camera3D
	var target := world.get("mirror_reflection_viewport") as SubViewport
	var glass := world.get("mirror_reflection_surface") as MeshInstance3D
	var errors := PackedStringArray()
	if reflected == null or target == null or glass == null:
		_fail("Mirror camera or glass is missing.")
		return
	if target.get_camera_3d() != reflected or target.world_3d != world.get_world_3d():
		_fail("Reflected camera does not draw the player's real room.")
		return
	if target.size.y < 512:
		errors.append("Mobile reflection target is still too small (%s)." % str(target.size))
	if not reflected.get_cull_mask_value(1) or not reflected.get_cull_mask_value(3) or reflected.get_cull_mask_value(2) or reflected.get_cull_mask_value(4):
		errors.append("The render layers do not include the bedroom and hide only the recursive geometry/back wall.")
	var viewport_size := world.get_viewport().get_visible_rect().size
	if absf(float(target.size.x) / target.size.y - viewport_size.x / viewport_size.y) > 0.01:
		errors.append("Sizing has distorted the fixed-lens reflection aspect.")
	var point: Vector3 = world.get("mirror_reflection_plane_point")
	var normal: Vector3 = world.get("mirror_reflection_plane_normal")
	var tangent := Vector3.UP.cross(normal).normalized()
	var candidate_furniture := {}
	for offset in [-1.0, 0.0, 1.0]:
		camera.global_position = point + normal * 3.0 + tangent * float(offset) + Vector3.UP * 0.3
		camera.look_at(point, Vector3.UP)
		world.call("_update_mirror_reflection_camera", 0.05, true)
		for name in ["Bed", "Wardrobe", "Desk", "Bookshelf", "Nightstand", "Window", "WallClock"]:
			var prop := world.get_node_or_null("BedroomFurniture/" + name) as Node3D
			if prop == null:
				continue
			var candidates := prop.find_children("*", "MeshInstance3D", true, false)
			if prop is MeshInstance3D:
				candidates.append(prop)
			for candidate in candidates:
				var mesh := candidate as MeshInstance3D
				if mesh.mesh == null or not mesh.is_visible_in_tree() or (mesh.layers & reflected.cull_mask) == 0:
					continue
				var bounds := mesh.get_aabb()
				for sample in [bounds.get_center(), bounds.get_endpoint(0), bounds.get_endpoint(7)]:
					var world_sample: Vector3 = mesh.to_global(sample)
					if reflected.is_position_in_frustum(world_sample) and _through_glass(glass, reflected.global_position, world_sample, point, normal):
						candidate_furniture[name] = true
						break
				if candidate_furniture.has(name):
					break
	if candidate_furniture.size() < 2:
		errors.append("Fewer than two actual room objects project through the physical glass: %s." % str(candidate_furniture.keys()))

	# Peek at one patch of glass from very close: no corner or center is onscreen
	# but the viewport still needs a fresh image immediately after turning back.
	camera.global_position = point + normal * 0.20 + Vector3.UP * 0.30
	camera.look_at(camera.global_position + normal, Vector3.UP)
	world.call("_update_mirror_reflection_camera", 0.1)
	var before: int = world.get("mirror_reflection_updates_requested")
	camera.look_at(camera.global_position - normal, Vector3.UP)
	if not world.call("_is_mirror_reflection_surface_in_view"):
		errors.append("An onscreen inner patch of glass was rejected because its center and corners are out of frame.")
	if not world.call("_update_mirror_reflection_camera", 0.0) or int(world.get("mirror_reflection_updates_requested")) != before + 1:
		errors.append("The visible mirror did not request a fresh full-room frame on the return tick.")
	var visible_count: int = world.get("mirror_reflection_updates_requested")
	for tick in range(60):
		world.call("_update_mirror_reflection_camera", 1.0 / 60.0)
	var refresh_count := int(world.get("mirror_reflection_updates_requested")) - visible_count
	if refresh_count < 29 or refresh_count > 31:
		errors.append("A stationary mirror did not redraw changing room contents at 30 Hz (%d frames)." % refresh_count)
	camera.look_at(camera.global_position + normal, Vector3.UP)
	var inactive_count: int = world.get("mirror_reflection_updates_requested")
	for tick in range(60):
		world.call("_update_mirror_reflection_camera", 1.0 / 60.0)
	if target.render_target_update_mode != SubViewport.UPDATE_DISABLED or int(world.get("mirror_reflection_updates_requested")) != inactive_count:
		errors.append("The reflection still submits renders when it is offscreen.")

	var exterior := world.get_node("WindowExterior3D") as Node3D
	var moon := exterior.get_node("MoonSphere3D") as MeshInstance3D
	var aperture: AABB = exterior.get("_grass_aperture")
	var aperture_center := aperture.get_center()
	var moon_local := moon.position
	var projected_heights := PackedFloat32Array()
	for distance in [2.2, 3.4, 3.8]:
		var eye := aperture_center + Vector3(0.0, 0.13, -distance)
		var angle := rad_to_deg(atan2(moon_local.y - eye.y, moon_local.z - eye.z))
		if angle < 7.0:
			errors.append("Moon still reads as a low object (%.2f° from normal window viewpoint)." % angle)
		var t := (aperture_center.z - eye.z) / (moon_local.z - eye.z)
		var through := eye.lerp(moon_local, t)
		if not (
			absf(through.x - aperture_center.x) < aperture.size.x * 0.5 - 0.15
			and absf(through.y - aperture_center.y) < aperture.size.y * 0.5 - 0.15
		):
			errors.append("The raised moon is clipped from an ordinary place beside the window (%.2f m away)." % distance)
		projected_heights.append(through.y - aperture_center.y)
	camera.transform = original_camera_transform
	world.call("_e2e_aim_at_target", "BedroomFurniture/WindowInteraction", Vector3.RIGHT)
	for eye in [exterior.to_local(camera.global_position), aperture_center + Vector3(0.0, 0.13, -3.4)]:
		if not _moon_is_clear_of_canopy(exterior, eye, moon):
			errors.append("The raised moon is hidden by rendered tree crowns from local eye %s." % str(eye))
	if not errors.is_empty():
		_fail("\n".join(errors))
		return
	print("Mobile mirror/moon: %s real furniture bounds through glass; target %s; immediate close-edge refresh; moon clears tree crowns and crosses aperture at %s m above center." % [
		str(candidate_furniture.keys()), str(target.size), str(projected_heights)
	])
	world.queue_free()
	await process_frame
	quit(0)

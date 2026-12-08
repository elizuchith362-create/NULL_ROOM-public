extends SceneTree

func _initialize() -> void:
	call_deferred("_run_mirror_reflection_smoke_test")

func _run_mirror_reflection_smoke_test() -> void:
	var packed_scene := load("res://main_world.tscn") as PackedScene
	if packed_scene == null:
		_fail("Unable to load res://main_world.tscn")
		return
	var world := packed_scene.instantiate() as Node3D
	if world == null:
		_fail("Main world scene root is not a Node3D")
		return
	get_root().add_child(world)
	await process_frame

	var mirror_viewport := world.get("mirror_reflection_viewport") as SubViewport
	var mirror_camera := world.get("mirror_reflection_camera") as Camera3D
	var mirror_surface := world.get("mirror_reflection_surface") as MeshInstance3D
	if mirror_viewport == null or mirror_camera == null or mirror_surface == null:
		_fail("Live mirror SubViewport, reflection camera or glass surface was not created")
		return
	if mirror_surface.mesh == null or not bool(mirror_surface.get_meta("uses_live_planar_reflection", false)):
		_fail("Mirror glass is not configured for live planar reflection")
		return
	if mirror_viewport.size.x < 192 or mirror_viewport.size.y < 512:
		_fail("Mirror reflection viewport resolution is below the minimum quality budget: %s" % str(mirror_viewport.size))
		return
	if mirror_viewport.world_3d != world.get_viewport().world_3d:
		_fail("Mirror viewport must render the same live World3D as the player camera")
		return
	if not mirror_camera.current or mirror_viewport.get_camera_3d() != mirror_camera:
		_fail("Mirror reflection camera is not the active camera registered to its SubViewport")
		return
	if mirror_camera.get_cull_mask_value(2) or mirror_camera.get_cull_mask_value(4):
		_fail("Reflection camera must exclude the mirror surface and the backing wall")
		return

	var reflection_material := mirror_surface.material_override as StandardMaterial3D
	if reflection_material == null or not (reflection_material.albedo_texture is ViewportTexture):
		_fail("Mirror material is not sampling its live SubViewport texture")
		return
	if reflection_material.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED or reflection_material.metallic > 0.01:
		_fail("Live mirror texture must not be darkened by the old metallic placeholder material")
		return

	var right_wall := world.get_node_or_null("Room/RightWall/Mesh") as MeshInstance3D
	if right_wall == null or right_wall.layers != 8:
		_fail("Mirror backing wall was not isolated on the reflection-excluded render layer")
		return
	var mirror_root := world.get_node_or_null("BedroomFurniture/FullLengthMirror") as Node3D
	if mirror_root == null:
		_fail("Full-length mirror root is missing")
		return
	var mirror_meshes := mirror_root.find_children("*", "MeshInstance3D", true, false)
	for candidate in mirror_meshes:
		if (candidate as MeshInstance3D).layers != 2:
			_fail("Mirror frame/glass geometry must be excluded from recursive reflection rendering")
			return

	# Aim the live player camera at the mirror and verify the virtual camera's reflected transform.
	var player_camera := world.get_node("Player/Head/Camera3D") as Camera3D
	player_camera.look_at(mirror_surface.global_position, Vector3.UP)
	await process_frame
	var source_position := player_camera.global_position
	var plane_point := mirror_surface.global_position
	var plane_normal := mirror_surface.global_basis.z.normalized()
	var signed_distance := (source_position - plane_point).dot(plane_normal)
	if signed_distance <= 0.05:
		_fail("Test camera is not on the reflective/front side of the mirror")
		return
	var expected_position := source_position - 2.0 * signed_distance * plane_normal
	var expected_forward := (-player_camera.global_basis.z).normalized()
	expected_forward = (expected_forward - 2.0 * plane_normal * expected_forward.dot(plane_normal)).normalized()
	if not bool(world.call("_update_mirror_reflection_camera", 0.05, true)):
		_fail("Mirror reflection camera refused a valid front-facing camera pose")
		return
	if mirror_camera.global_position.distance_to(expected_position) > 0.002:
		_fail("Mirror virtual camera position is not reflected across the glass plane")
		return
	var actual_forward := (-mirror_camera.global_basis.z).normalized()
	if actual_forward.dot(expected_forward) < 0.999:
		_fail("Mirror virtual camera orientation does not match the reflected player camera")
		return
	var mirror_world_height := mirror_surface.get_aabb().size.y * mirror_surface.global_basis.y.length()
	var expected_fov := rad_to_deg(2.0 * atan((mirror_world_height * 0.5) / absf(signed_distance)))
	if absf(mirror_camera.fov - clampf(expected_fov, 8.0, 100.0)) > 0.05:
		_fail("Mirror reflection field of view does not match the physical mirror aperture")
		return

	# Verify the rendered target, not only the camera math and material wiring.
	# A blank/solid clear-color texture must fail instead of passing as a mirror.
	mirror_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for frame_index in range(4):
		await process_frame
	var reflected_image := mirror_viewport.get_texture().get_image()
	if reflected_image == null or reflected_image.is_empty():
		_fail("Mirror SubViewport did not produce a readable rendered image")
		return
	var image_width := reflected_image.get_width()
	var image_height := reflected_image.get_height()
	if image_width < 2 or image_height < 2:
		_fail("Mirror SubViewport image has invalid dimensions")
		return
	var reference_color := reflected_image.get_pixel(image_width / 2, image_height / 2)
	var max_sample_delta := 0.0
	for sample_y in range(1, 8):
		for sample_x in range(1, 8):
			var sample_position := Vector2i(
				int(float(image_width - 1) * float(sample_x) / 8.0),
				int(float(image_height - 1) * float(sample_y) / 8.0)
			)
			var pixel := reflected_image.get_pixel(sample_position.x, sample_position.y)
			var color_delta := absf(pixel.r - reference_color.r) + absf(pixel.g - reference_color.g) + absf(pixel.b - reference_color.b)
			max_sample_delta = maxf(max_sample_delta, color_delta)
	if max_sample_delta < 0.035:
		_fail("Mirror texture is nearly uniform; no room geometry was rendered (max sampled RGB delta=%.5f)" % max_sample_delta)
		return


	print("PASS: live mirror planar reflection, viewport texture, wall exclusion, reflected camera pose and aperture FOV")
	quit(0)

func _fail(message: String) -> void:
	push_error("MIRROR REFLECTION SMOKE TEST FAILED: " + message)
	quit(1)
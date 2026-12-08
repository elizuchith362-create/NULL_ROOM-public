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

	var reflection_material := mirror_surface.material_override as ShaderMaterial
	if reflection_material == null or reflection_material.shader == null:
		_fail("Mirror glass does not use the projective ShaderMaterial")
		return
	if not bool(mirror_surface.get_meta("uses_projective_reflection", false)):
		_fail("Mirror glass did not confirm projective reflection mapping")
		return
	if not (reflection_material.get_shader_parameter("reflection_texture") is ViewportTexture):
		_fail("Projective mirror material is not sampling its live SubViewport texture")
		return
	var shader_code := reflection_material.shader.code
	for required_shader_term in ["MODEL_MATRIX", "reflection_projection", "reflection_view", "reflection_clip_position.xy / reflection_clip_position.w"]:
		if not shader_code.contains(required_shader_term):
			_fail("Projective mirror shader is missing required mapping term: " + required_shader_term)
			return
	if reflection_material.get_shader_parameter("reflection_projection") == null or reflection_material.get_shader_parameter("reflection_view") == null:
		_fail("Projective mirror camera matrices were not passed to the shader")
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
	var expected_forward := plane_normal
	var expected_up := mirror_surface.global_basis.y.normalized()
	if not bool(world.call("_update_mirror_reflection_camera", 0.05, true)):
		_fail("Mirror reflection camera refused a valid front-facing camera pose")
		return
	if mirror_camera.global_position.distance_to(expected_position) > 0.002:
		_fail("Mirror virtual camera position is not reflected across the glass plane")
		return
	var actual_forward := (-mirror_camera.global_basis.z).normalized()
	var actual_up := mirror_camera.global_basis.y.normalized()
	if actual_forward.dot(expected_forward) < 0.999 or actual_up.dot(expected_up) < 0.999:
		_fail("Mirror projector orientation must remain aligned to the fixed mirror frame, not the player's head rotation")
		return
	if mirror_camera.projection != Camera3D.PROJECTION_PERSPECTIVE or mirror_camera.keep_aspect != Camera3D.KEEP_HEIGHT:
		_fail("Mirror projector must use the perspective projection fitted to the mirror aperture")
		return
	if mirror_camera.fov <= 8.0 or mirror_camera.fov >= 150.0:
		_fail("Mirror projector aperture framing produced an invalid FOV")
		return
	var initial_eye_position := player_camera.global_position
	var initial_projector_transform := mirror_camera.global_transform
	var initial_projector_fov := mirror_camera.fov
	player_camera.rotation.y += deg_to_rad(10.0)
	await process_frame
	if not bool(world.call("_update_mirror_reflection_camera", 0.05, true)):
		_fail("Mirror projector stopped updating after a head-only camera rotation")
		return
	if player_camera.global_position.distance_to(initial_eye_position) > 0.001:
		_fail("Head-only mirror regression unexpectedly moved the player's eye position")
		return
	if mirror_camera.global_position.distance_to(initial_projector_transform.origin) > 0.001:
		_fail("Head-only rotation incorrectly moved the reflected camera origin")
		return
	if (-mirror_camera.global_basis.z).normalized().dot((-initial_projector_transform.basis.z).normalized()) < 0.999:
		_fail("Head-only rotation incorrectly rotated the mirror projector")
		return
	if absf(mirror_camera.fov - initial_projector_fov) > 0.01:
		_fail("Head-only camera rotation changed the mirror aperture framing")
		return

	# Actual rendered pixels are validated in the browser/WebGL Playwright test;
	# the headless Dummy renderer cannot read GPU viewport textures.

	print("PASS: projective mirror mapping, live viewport texture, reflected camera pose, stable lens and fixed-eye rotation")
	quit(0)

func _fail(message: String) -> void:
	push_error("MIRROR REFLECTION SMOKE TEST FAILED: " + message)
	quit(1)
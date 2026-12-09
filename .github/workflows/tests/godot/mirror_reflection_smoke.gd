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
	if bool(mirror_surface.get_meta("mirror_horizontal_uv_flip", true)):
		_fail("Mirror glass must not apply a second horizontal UV flip after the reflected camera basis")
		return
	if not bool(mirror_surface.get_meta("mirror_camera_reverses_horizontal_axis", false)):
		_fail("Mirror reflected camera is not marked as the source of the horizontal reversal")
		return
	if not (reflection_material.get_shader_parameter("reflection_texture") is ViewportTexture):
		_fail("Projective mirror material is not sampling its live SubViewport texture")
		return
	var shader_code := reflection_material.shader.code
	for required_shader_term in ["MODEL_MATRIX", "reflection_projection", "reflection_view", "reflection_clip_position.xy / reflection_clip_position.w", "ndc.x * 0.5 + 0.5"]:
		if not shader_code.contains(required_shader_term):
			_fail("Projective mirror shader is missing required mapping term: " + required_shader_term)
			return
	if shader_code.contains("1.0 - (ndc.x * 0.5 + 0.5)"):
		_fail("Projective mirror shader applies an extra U flip that cancels reflected-camera handedness")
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
	var player_proxy := world.get_node_or_null("Player/MirrorPlayerReflectionProxy") as Node3D
	if player_proxy == null or not bool(player_proxy.get_meta("mirror_only_player_reflection", false)):
		_fail("The first-person player has no body geometry for a physical mirror image")
		return
	var proxy_parts := player_proxy.find_children("*", "MeshInstance3D", true, false)
	if proxy_parts.size() < 12:
		_fail("Mirror-only player body is incomplete; expected a head, torso and limbs")
		return
	if player_camera.get_cull_mask_value(5):
		_fail("Mirror-only player body must not appear in the first-person camera")
		return
	if not mirror_camera.get_cull_mask_value(5):
		_fail("Mirror reflection camera cannot see the player's body layer")
		return
	for proxy_part in proxy_parts:
		var body_mesh := proxy_part as MeshInstance3D
		if body_mesh == null or not body_mesh.visible or body_mesh.layers != (1 << 4):
			_fail("Player reflection geometry is not isolated to mirror render layer 5")
			return
	player_camera.look_at(mirror_surface.global_position, Vector3.UP)
	await process_frame
	var source_position := player_camera.global_position
	var plane_point: Vector3 = world.call("_get_mirror_reflection_plane_point")
	var plane_normal: Vector3 = world.call("_get_mirror_reflection_plane_normal")
	if plane_normal.length_squared() < 0.99:
		_fail("Mirror plane normal was not derived from its actual glass mesh")
		return
	var intended_front := mirror_root.global_basis.z.normalized()
	if plane_normal.dot(intended_front) < 0.99:
		_fail("Derived glass normal does not match the mirror's intended front direction")
		return
	var signed_distance := (source_position - plane_point).dot(plane_normal)
	if signed_distance <= 0.05:
		_fail("Test camera is not on the reflective/front side of the mirror")
		return
	var expected_position := source_position - 2.0 * signed_distance * plane_normal
	var source_basis := player_camera.global_basis.orthonormalized()
	var expected_forward := (source_basis.z * -1.0)
	expected_forward = (expected_forward - 2.0 * plane_normal * expected_forward.dot(plane_normal)).normalized()
	var expected_right := -(source_basis.x - 2.0 * plane_normal * source_basis.x.dot(plane_normal)).normalized()
	var expected_up := expected_right.cross(expected_forward).normalized()
	var directly_reflected_right := (source_basis.x - 2.0 * plane_normal * source_basis.x.dot(plane_normal)).normalized()
	if expected_right.dot(directly_reflected_right) > -0.999:
		_fail("Mirror must reverse the horizontal camera axis rather than show an unreversed view")
		return
	var expected_fov := player_camera.fov
	if not bool(world.call("_update_mirror_reflection_camera", 0.05, true)):
		_fail("Mirror reflection camera refused a valid front-facing camera pose")
		return
	if mirror_camera.global_position.distance_to(expected_position) > 0.002:
		_fail("Mirror virtual camera position is not reflected across the glass plane")
		return
	var actual_forward := (-mirror_camera.global_basis.z).normalized()
	var actual_right := mirror_camera.global_basis.x.normalized()
	var actual_up := mirror_camera.global_basis.y.normalized()
	if actual_forward.dot(expected_forward) < 0.999 or actual_up.dot(expected_up) < 0.999:
		_fail("Mirror virtual camera orientation is not the reflected player camera orientation")
		return
	if actual_right.dot(expected_right) < 0.999:
		_fail("Mirror horizontal image is not reversed: the player's right side must appear on the mirror's left")
		return
	var reflected_head_world := player_proxy.global_position + Vector3.UP * 0.48
	if mirror_camera.is_position_behind(reflected_head_world) or not mirror_camera.is_position_in_frustum(reflected_head_world):
		_fail("The reflected view does not frame the player's own head/body in the mirror")
		return
	var player_forward := (-source_basis.z).normalized()
	var right_side_marker := source_position + player_forward * 2.0 + source_basis.x.normalized() * 0.35
	var left_side_marker := source_position + player_forward * 2.0 - source_basis.x.normalized() * 0.35
	var right_marker_screen_x := actual_right.dot(right_side_marker - mirror_camera.global_position)
	var left_marker_screen_x := actual_right.dot(left_side_marker - mirror_camera.global_position)
	var mirror_horizontal_separation := left_marker_screen_x - right_marker_screen_x
	print("Mirror handedness marker projection: right-side x=%.4f, left-side x=%.4f, reversed separation=%.4f" % [
		right_marker_screen_x, left_marker_screen_x, mirror_horizontal_separation
	])
	if mirror_horizontal_separation <= 0.05:
		_fail("Reflected camera must project the player's right-side marker to a smaller screen X than the left-side marker")
		return
	if mirror_camera.projection != player_camera.projection or mirror_camera.keep_aspect != player_camera.keep_aspect:
		_fail("Mirror projector must preserve the player's projection and aspect convention")
		return
	if absf(mirror_camera.fov - expected_fov) > 0.01:
		_fail("Mirror projector must keep the player's FOV instead of zooming to fit the mirror aperture")
		return

	# Rotate the eye without translating it: the virtual camera must rotate by
	# the corresponding reflected amount while remaining at the same reflected origin.
	var initial_eye_position := player_camera.global_position
	var initial_projector_transform := mirror_camera.global_transform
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
	var expected_yawed_forward := -player_camera.global_basis.z.normalized()
	expected_yawed_forward = (expected_yawed_forward - 2.0 * plane_normal * expected_yawed_forward.dot(plane_normal)).normalized()
	var expected_yawed_right := -(player_camera.global_basis.x - 2.0 * plane_normal * player_camera.global_basis.x.dot(plane_normal)).normalized()
	if (-mirror_camera.global_basis.z).normalized().dot(expected_yawed_forward) < 0.999:
		_fail("Mirror projector did not follow the reflected player-camera rotation")
		return
	if mirror_camera.global_basis.x.normalized().dot(expected_yawed_right) < 0.999:
		_fail("Head-only rotation lost the mirror's left/right reversal")
		return
	if absf(mirror_camera.fov - expected_fov) > 0.01:
		_fail("Head-only camera rotation changed the mirror FOV")
		return

	# Moving closer to the glass must move the virtual eye, but must never
	# change the lens FOV. This guards against the distance-driven zoom seen
	# in the browser recording.
	var player := world.get_node("Player") as CharacterBody3D
	player.global_position -= plane_normal * 0.35
	player.force_update_transform()
	player_camera.force_update_transform()
	await process_frame
	if not bool(world.call("_update_mirror_reflection_camera", 0.05, true)):
		_fail("Mirror projector stopped updating while the player approached the glass")
		return
	if absf(mirror_camera.fov - expected_fov) > 0.01:
		_fail("Walking toward the mirror changed the reflection FOV and caused artificial zoom")
		return
	var expected_near_position := player_camera.global_position - 2.0 * ((player_camera.global_position - plane_point).dot(plane_normal)) * plane_normal
	if mirror_camera.global_position.distance_to(expected_near_position) > 0.002:
		_fail("Mirror virtual eye did not track player translation toward the glass")
		return

	# At a strongly oblique viewing angle, verify that the mirror keeps the
	# player's own body in view instead of showing only the room behind them.
	player_camera.rotation.y += deg_to_rad(42.0)
	await process_frame
	if not bool(world.call("_update_mirror_reflection_camera", 0.05, true)):
		_fail("Mirror self-framing stopped updating at an oblique viewing angle")
		return
	var self_focus_point := player_proxy.global_position + Vector3.UP * 0.12
	var direction_to_self := (self_focus_point - mirror_camera.global_position).normalized()
	var self_framed_forward := (-mirror_camera.global_basis.z).normalized()
	if not bool(mirror_camera.get_meta("mirror_self_framing_active", false)):
		_fail("Mirror did not activate player self-framing when the reflected gaze missed the avatar")
		return
	if self_framed_forward.dot(direction_to_self) < 0.999:
		_fail("Oblique mirror view is not aimed at the player's live body reflection")
		return

	# Actual rendered pixels are validated in the browser/WebGL Playwright test;
	# the headless Dummy renderer cannot read GPU viewport textures.

	print("PASS: projective mirror mapping, live viewport texture, reflected camera pose, stable lens and fixed-eye rotation")
	quit(0)

func _fail(message: String) -> void:
	push_error("MIRROR REFLECTION SMOKE TEST FAILED: " + message)
	quit(1)
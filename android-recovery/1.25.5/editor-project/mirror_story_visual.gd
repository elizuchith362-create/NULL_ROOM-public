extends RefCounted


const MOON_BOUNCE_MASK: = 1 << 17

static func put_down(host: Node3D, frame: Node3D, surface: MeshInstance3D, area: Area3D, local_bounds: AABB, floor_y: float) -> void :
	var original: = frame.global_transform
	var footprint_center: = original * local_bounds.get_center()
	var topple: = Basis(Vector3.UP, deg_to_rad(8.0)) * Basis(Vector3.BACK, deg_to_rad(89.0))
	var basis: = topple * original.basis
	var relative_box: = Transform3D(basis, Vector3.ZERO) * local_bounds
	var left_shift: = relative_box.size.x * 0.48
	var location: = Vector3(footprint_center.x - left_shift, floor_y + 0.008 - relative_box.position.y, footprint_center.z - 0.07)
	location.x -= relative_box.get_center().x
	location.z -= relative_box.get_center().z
	frame.global_transform = Transform3D(basis, location)
	if is_instance_valid(surface):
		surface.hide()
	add_backing(frame, surface, local_bounds)

	var box: = BoxShape3D.new()
	box.size = Vector3(relative_box.size.x + 0.33, 0.27, relative_box.size.z + 0.3)
	var target_shape: = area.get_node("CollisionShape3D") as CollisionShape3D
	var impact_center: = location + relative_box.get_center()
	area.global_transform = Transform3D(Basis.IDENTITY, Vector3(impact_center.x, floor_y + 0.13, impact_center.z))
	target_shape.transform = Transform3D.IDENTITY
	target_shape.shape = box
	var debris: = scatter(host, Vector3(impact_center.x, floor_y + 0.018, impact_center.z), relative_box.size)


	for candidate in frame.find_children("*", "MeshInstance3D", true, false):
		var part: = candidate as MeshInstance3D
		if part.visible and part != surface: part.layers |= MOON_BOUNCE_MASK
	debris.layers |= MOON_BOUNCE_MASK
	var bounce: = OmniLight3D.new()
	bounce.name = "FallenMirrorMoonBounce"
	bounce.light_color = Color("#b7c9e2")
	bounce.light_energy = 0.48
	bounce.omni_range = 3.1
	bounce.omni_attenuation = 1.3
	bounce.light_cull_mask = MOON_BOUNCE_MASK
	host.add_child(bounce)
	bounce.global_position = impact_center + Vector3( - 0.62, 1.04, - 0.42)

static func add_backing(frame: Node3D, pane: MeshInstance3D, frame_bounds: AABB) -> void :


	var bounds: = frame_bounds
	if is_instance_valid(pane):
		bounds = (frame.global_transform.affine_inverse() * pane.global_transform) * pane.get_aabb()
	var back: = MeshInstance3D.new()
	back.name = "MirrorExposedBacking"
	var wood: = BoxMesh.new()
	wood.size = Vector3(bounds.size.x * 0.96, bounds.size.y * 0.985, 0.014)
	back.mesh = wood
	var matte: = StandardMaterial3D.new()
	matte.albedo_color = Color("#91877d")
	matte.albedo_texture = load("res://Wood036_2K-JPG_Color.jpg") as Texture2D
	matte.normal_texture = load("res://Wood036_2K-JPG_NormalGL.jpg") as Texture2D
	matte.normal_enabled = matte.normal_texture != null
	matte.normal_scale = 0.45
	matte.uv1_scale = Vector3(1.9, 0.9, 1.0)
	matte.roughness = 0.91
	back.material_override = matte
	frame.add_child(back)
	back.position = Vector3(bounds.get_center().x, bounds.get_center().y, bounds.position.z - 0.011)


static func scatter(host: Node3D, center: Vector3, size: Vector3) -> MeshInstance3D:
	var mesh: = SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng: = RandomNumberGenerator.new()
	rng.seed = 711204
	for i in 58:


		var edge: = 1.0 if rng.randf() < 0.32 else -1.0
		var x: = rng.randf_range( - 0.44, 0.42) * size.x
		var z: = edge * (size.z * 0.46 + pow(rng.randf(), 2.0) * 0.32)
		if i % 3 != 0:
			x = - size.x * 0.46 - pow(rng.randf(), 2.5) * 0.51
			z = rng.randfn(0.05, size.z * 0.36)
		var k: = rng.randf_range(0.008, 0.037)
		if i % 9 == 0: k *= 1.8
		var angle: = rng.randf() * TAU
		var across: = Vector3(cos(angle), 0.0, sin(angle))
		var along: = Vector3( - sin(angle), 0.0, cos(angle))
		var c: = Vector3(x, rng.randf_range( - 0.009, - 0.004), z)
		var a: = c - across * k * 0.42 - along * k * 0.24
		var b: = c + across * k * rng.randf_range(0.52, 1.62) - along * k * 0.07
		var d: = c + across * k * 0.28 + along * k * rng.randf_range(0.15, 0.64) + Vector3.UP * k * 0.12
		var e: = c - across * k * 0.31 + along * k * 0.29
		var color: = Color("#293234").lerp(Color("#8a969a"), pow(rng.randf(), 2.0) * 0.84)
		_face(mesh, a, b, d, color)
		if i % 3 != 0: _face(mesh, d, e, a, color.darkened(0.16))
		var lower_a: = a - Vector3.UP * 0.0018
		var lower_b: = b - Vector3.UP * 0.0018
		var cut: = color.lightened(rng.randf_range(0.08, 0.26))
		_face(mesh, a, lower_a, b, cut)
		_face(mesh, b, lower_a, lower_b, cut)
	var floor_glass: = MeshInstance3D.new()
	floor_glass.name = "MirrorFloorGlass"
	floor_glass.mesh = mesh.commit()
	floor_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.29
	mat.metallic = 0.34
	floor_glass.material_override = mat
	host.add_child(floor_glass)
	floor_glass.global_position = center
	return floor_glass


static func _face(mesh: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void :
	var normal: = (b - a).cross(c - a).normalized()
	if normal.y < 0.0: normal = - normal
	for p in [a, b, c]:
		mesh.set_normal(normal)
		mesh.set_color(tint)
		mesh.add_vertex(p)

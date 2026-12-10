extends Node3D

# Lightweight, real 3D suburban streetscape built beyond the bedroom window.
# The window frame, glass, wall opening and blind remain authored separately.
const ROAD_WIDTH: float = 5.8
const ROAD_DEPTH: float = 34.0
const ROAD_START: float = 0.8
const ROAD_CENTER_X: float = -7.5
const ROAD_CENTER_Z: float = 3.5
const TREE_SEED: int = 20261209
# Explicit preload is required by the Web preset's export_filter="resources".
# Runtime load(path) is not a dependable export dependency for this atlas.
const TREE_CANOPY_ATLAS: Texture2D = preload("res://assets/window_exterior/tree_canopy_atlas.svg")


func configure(
	aperture_width: float,
	aperture_height: float,
	opening_center_world: Vector3,
	outside_wall_face_x: float,
	ground_world_y: float
) -> void:
	if aperture_width <= 0.25 or aperture_height <= 0.25:
		push_error("Window exterior received an invalid aperture.")
		return

	# Window local X runs horizontally across the opening; local +Z looks out
	# through the left wall toward world -X.
	global_position = Vector3(
		outside_wall_face_x - 0.18,
		opening_center_world.y,
		opening_center_world.z
	)
	global_rotation = Vector3(0.0, -PI * 0.5, 0.0)

	var ground_y := ground_world_y - opening_center_world.y
	_build_materials()
	_build_terrain_and_road(ground_y)
	_build_sidewalks(ground_y)
	_build_forest(ground_y)
	_build_street_furniture(ground_y)
	_build_night_sky(ground_y, aperture_width, aperture_height)


var _road_material: StandardMaterial3D
var _grass_material: StandardMaterial3D
var _grass_blade_material: StandardMaterial3D
var _grass_blade_accent_material: StandardMaterial3D
var _gravel_material: StandardMaterial3D
var _pine_material: StandardMaterial3D
var _pine_light_material: StandardMaterial3D
var _oak_material: StandardMaterial3D
var _bark_material: StandardMaterial3D
var _rail_material: StandardMaterial3D
var _sidewalk_material: StandardMaterial3D
var _curb_material: StandardMaterial3D
var _fence_material: StandardMaterial3D
var _house_wall_material: StandardMaterial3D
var _house_wall_alt_material: StandardMaterial3D
var _roof_material: StandardMaterial3D
var _roof_alt_material: StandardMaterial3D
var _house_trim_material: StandardMaterial3D
var _house_door_material: StandardMaterial3D
var _window_frame_material: StandardMaterial3D
var _window_glass_material: StandardMaterial3D
var _window_glow_material: StandardMaterial3D
var _mailbox_material: StandardMaterial3D
var _lamp_metal_material: StandardMaterial3D
var _lamp_glow_material: StandardMaterial3D
var _moon_material: StandardMaterial3D
var _tree_foliage_material: StandardMaterial3D


func _build_materials() -> void:
	var asphalt_noise := FastNoiseLite.new()
	asphalt_noise.seed = TREE_SEED + 3
	asphalt_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	asphalt_noise.frequency = 0.19
	asphalt_noise.fractal_octaves = 3
	var asphalt_texture := NoiseTexture2D.new()
	asphalt_texture.width = 128
	asphalt_texture.height = 128
	asphalt_texture.seamless = true
	asphalt_texture.noise = asphalt_noise

	var grass_noise := FastNoiseLite.new()
	grass_noise.seed = TREE_SEED + 7
	grass_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	grass_noise.frequency = 0.12
	grass_noise.fractal_octaves = 3
	var grass_texture := NoiseTexture2D.new()
	grass_texture.width = 128
	grass_texture.height = 128
	grass_texture.seamless = true
	grass_texture.noise = grass_noise


	var siding_noise := FastNoiseLite.new()
	siding_noise.seed = TREE_SEED + 13
	siding_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	siding_noise.frequency = 0.16
	siding_noise.fractal_octaves = 2
	var siding_texture := NoiseTexture2D.new()
	siding_texture.width = 128
	siding_texture.height = 128
	siding_texture.seamless = true
	siding_texture.noise = siding_noise

	var roof_noise := FastNoiseLite.new()
	roof_noise.seed = TREE_SEED + 19
	roof_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	roof_noise.frequency = 0.30
	roof_noise.fractal_octaves = 2
	var roof_texture := NoiseTexture2D.new()
	roof_texture.width = 128
	roof_texture.height = 128
	roof_texture.seamless = true
	roof_texture.noise = roof_noise

	_road_material = _make_material(Color(0.16, 0.18, 0.20), 0.88, 0.02)
	_road_material.albedo_texture = asphalt_texture
	_road_material.roughness_texture = asphalt_texture
	_road_material.uv1_scale = Vector3(9.0, 9.0, 1.0)

	_grass_material = _make_material(Color(0.09, 0.14, 0.105), 1.0)
	_grass_material.albedo_texture = grass_texture
	_grass_material.uv1_scale = Vector3(5.0, 5.0, 1.0)
	_grass_blade_material = _make_material(Color(0.18, 0.31, 0.12), 0.98)
	_grass_blade_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_grass_blade_accent_material = _make_material(Color(0.27, 0.39, 0.16), 0.98)
	_grass_blade_accent_material.cull_mode = BaseMaterial3D.CULL_DISABLED

	_gravel_material = _make_material(Color(0.20, 0.21, 0.19), 0.98)

	_sidewalk_material = _make_material(Color(0.31, 0.32, 0.31), 0.94)
	_curb_material = _make_material(Color(0.37, 0.38, 0.36), 0.92)
	_fence_material = _make_material(Color(0.27, 0.22, 0.17), 0.96)
	_house_wall_material = _make_material(Color(0.43, 0.39, 0.32), 0.94)
	_house_wall_material.albedo_texture = siding_texture
	_house_wall_material.uv1_scale = Vector3(3.8, 3.8, 1.0)
	_house_wall_alt_material = _make_material(Color(0.36, 0.39, 0.38), 0.96)
	_house_wall_alt_material.albedo_texture = siding_texture
	_house_wall_alt_material.uv1_scale = Vector3(3.8, 3.8, 1.0)
	_roof_material = _make_material(Color(0.22, 0.115, 0.095), 0.92)
	_roof_material.albedo_texture = roof_texture
	_roof_material.uv1_scale = Vector3(6.0, 6.0, 1.0)
	_roof_alt_material = _make_material(Color(0.13, 0.18, 0.21), 0.94)
	_roof_alt_material.albedo_texture = roof_texture
	_roof_alt_material.uv1_scale = Vector3(6.0, 6.0, 1.0)
	_house_trim_material = _make_material(Color(0.61, 0.56, 0.46), 0.90)
	_house_door_material = _make_material(Color(0.22, 0.15, 0.105), 0.88)
	_window_frame_material = _make_material(Color(0.12, 0.105, 0.09), 0.72)
	_window_glass_material = _make_material(Color(0.12, 0.19, 0.25, 0.88), 0.24, 0.18)
	_window_glass_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_window_glow_material = _make_material(Color(0.92, 0.64, 0.31), 0.42)
	_window_glow_material.emission_enabled = true
	_window_glow_material.emission = Color(0.72, 0.34, 0.12)
	_window_glow_material.emission_energy_multiplier = 0.62
	_mailbox_material = _make_material(Color(0.20, 0.24, 0.25), 0.64, 0.35)
	# Night foliage keeps a restrained moonlit edge so the woodland reads through the window.
	_pine_material = _make_material(Color(0.13, 0.22, 0.14), 1.0)
	_pine_material.emission_enabled = true
	_pine_material.emission = Color(0.05, 0.09, 0.055)
	_pine_material.emission_energy_multiplier = 0.85
	_pine_light_material = _make_material(Color(0.18, 0.29, 0.17), 1.0)
	_pine_light_material.emission_enabled = true
	_pine_light_material.emission = Color(0.075, 0.12, 0.065)
	_pine_light_material.emission_energy_multiplier = 0.9
	_oak_material = _make_material(Color(0.15, 0.24, 0.15), 1.0)
	_oak_material.emission_enabled = true
	_oak_material.emission = Color(0.06, 0.10, 0.06)
	_oak_material.emission_energy_multiplier = 0.85
	_bark_material = _make_material(Color(0.18, 0.12, 0.075), 0.98)
	_build_foliage_materials()
	_rail_material = _make_material(Color(0.19, 0.23, 0.25), 0.58, 0.42)
	_lamp_metal_material = _make_material(Color(0.09, 0.105, 0.11), 0.55, 0.58)
	_lamp_glow_material = _make_material(Color(0.82, 0.62, 0.34), 0.35)
	_lamp_glow_material.emission_enabled = true
	_lamp_glow_material.emission = Color(1.0, 0.62, 0.28)
	_lamp_glow_material.emission_energy_multiplier = 1.4

	_moon_material = _make_material(Color(0.74, 0.81, 0.91), 0.82)
	_moon_material.emission_enabled = true
	_moon_material.emission = Color(0.57, 0.69, 0.88)
	_moon_material.emission_energy_multiplier = 0.85
	_moon_material.disable_fog = true
	_moon_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func _make_invisible_foliage_material() -> StandardMaterial3D:
	# Fail closed: a missing texture must never turn each canopy card into a
	# large opaque square. This small RGBA texture is fully transparent.
	var empty_image := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	empty_image.fill(Color(0.0, 0.0, 0.0, 0.0))
	var empty_texture := ImageTexture.create_from_image(empty_image)
	var material := StandardMaterial3D.new()
	material.albedo_texture = empty_texture
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.alpha_scissor_threshold = 0.5
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


func _make_foliage_cutout_material(
	texture_source: Texture2D,
	tint: Color,
	threshold: float
) -> StandardMaterial3D:
	if texture_source == null:
		push_error("Window exterior foliage atlas preload is missing.")
		return _make_invisible_foliage_material()

	# Convert the imported SVG into a runtime RGBA image texture. This makes the
	# alpha channel explicit for WebGL Compatibility instead of relying on an
	# imported SVG texture's backend-specific upload/compression path.
	var atlas_image := texture_source.get_image()
	if atlas_image == null or atlas_image.is_empty():
		push_error("Window exterior foliage atlas imported as an empty image.")
		return _make_invisible_foliage_material()
	if atlas_image.get_width() < 512 or atlas_image.get_height() < 512:
		push_error("Window exterior foliage atlas has an unexpected size: %s x %s." % [
			atlas_image.get_width(),
			atlas_image.get_height()
		])
		return _make_invisible_foliage_material()

	atlas_image.convert(Image.FORMAT_RGBA8)
	var transparent_corner_alpha := atlas_image.get_pixel(0, 0).a
	var canopy_centre_alpha := atlas_image.get_pixel(128, 128).a
	if transparent_corner_alpha > 0.08 or canopy_centre_alpha < 0.15:
		push_error("Window exterior foliage atlas alpha validation failed (corner=%.3f, canopy=%.3f)." % [
			transparent_corner_alpha,
			canopy_centre_alpha
		])
		return _make_invisible_foliage_material()

	if not atlas_image.has_mipmaps():
		atlas_image.generate_mipmaps()
	var rasterized_atlas := ImageTexture.create_from_image(atlas_image)
	if rasterized_atlas == null:
		push_error("Window exterior foliage atlas could not create an RGBA runtime texture.")
		return _make_invisible_foliage_material()

	var material := StandardMaterial3D.new()
	material.albedo_texture = rasterized_atlas
	material.albedo_color = tint
	material.roughness = 1.0
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.alpha_scissor_threshold = threshold
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	material.emission_enabled = true
	material.emission = Color(0.045, 0.070, 0.045)
	material.emission_energy_multiplier = 0.62
	print("Window exterior foliage atlas ready: %dx%d, RGBA alpha preserved (corner=%.2f, canopy=%.2f)." % [
		atlas_image.get_width(),
		atlas_image.get_height(),
		transparent_corner_alpha,
		canopy_centre_alpha
	])
	return material


func _build_foliage_materials() -> void:
	_tree_foliage_material = _make_foliage_cutout_material(
		TREE_CANOPY_ATLAS,
		Color(0.96, 0.98, 0.92, 1.0),
		0.34
	)


func _make_foliage_billboard_mesh(crossed: bool, species_index: int) -> ArrayMesh:
	# Each canopy is an alpha-cutout foliage texture on one or two crossed
	# vertical cards. Two planes preserve useful parallax without leaf geometry.
	var mesh := ArrayMesh.new()
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var atlas_row := floori(float(species_index) / 2.0)
	var atlas_origin := Vector2(float(species_index % 2) * 0.5, float(atlas_row) * 0.5)
	var uv_min := atlas_origin + Vector2(0.006, 0.006)
	var uv_max := atlas_origin + Vector2(0.494, 0.494)
	var uv_points := PackedVector2Array([
		Vector2(uv_min.x, uv_max.y),
		Vector2(uv_max.x, uv_max.y),
		Vector2(uv_max.x, uv_min.y),
		Vector2(uv_min.x, uv_min.y)
	])
	var plane_count := 2 if crossed else 1
	for plane_index in range(plane_count):
		var horizontal_axis := Vector3.RIGHT if plane_index == 0 else Vector3.FORWARD
		var points := PackedVector3Array([
			-horizontal_axis * 0.70 + Vector3.DOWN * 0.50,
			horizontal_axis * 0.70 + Vector3.DOWN * 0.50,
			horizontal_axis * 0.70 + Vector3.UP * 0.50,
			-horizontal_axis * 0.70 + Vector3.UP * 0.50
		])
		var normal := (points[1] - points[0]).cross(points[2] - points[0]).normalized()
		for vertex_index in [0, 1, 2, 0, 2, 3]:
			vertices.append(points[vertex_index])
			normals.append(normal)
			uvs.append(uv_points[vertex_index])
			indices.append(indices.size())
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh





func _make_material(color: Color, roughness_value: float, metallic_value: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness_value
	material.metallic = metallic_value
	return material


func _add_box(
	node_name: String,
	size: Vector3,
	local_position: Vector3,
	material: Material
) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	var box := BoxMesh.new()
	box.size = size
	mesh_instance.mesh = box
	mesh_instance.position = local_position
	mesh_instance.material_override = material
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh_instance)
	return mesh_instance


func _add_mesh(
	node_name: String,
	mesh: Mesh,
	local_position: Vector3,
	material: Material
) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	mesh_instance.mesh = mesh
	mesh_instance.position = local_position
	mesh_instance.material_override = material
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh_instance)
	return mesh_instance


func _scaled_transform(local_position: Vector3, local_scale: Vector3) -> Transform3D:
	return Transform3D(Basis.from_scale(local_scale), local_position)


func _make_grass_tuft_mesh() -> ArrayMesh:
	# Seven broad, curved blades form a compact rosette rather than a spiky star.
	var grass_mesh := ArrayMesh.new()
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()

	for blade_index in range(7):
		var angle := TAU * float(blade_index) / 7.0 + float(blade_index % 2) * 0.16
		var blade_direction := Vector3(cos(angle), 0.0, sin(angle))
		var side_direction := Vector3(-blade_direction.z, 0.0, blade_direction.x)
		var blade_height := 0.24 + float(blade_index % 3) * 0.035
		var blade_width := 0.044 + float(blade_index % 2) * 0.012
		var base_center := Vector3.ZERO
		var middle_center := blade_direction * 0.028 + Vector3.UP * blade_height * 0.52
		var tip_center := blade_direction * 0.075 + Vector3.UP * blade_height
		var base_left := base_center - side_direction * blade_width * 0.42
		var base_right := base_center + side_direction * blade_width * 0.42
		var middle_left := middle_center - side_direction * blade_width * 0.50
		var middle_right := middle_center + side_direction * blade_width * 0.50
		var tip_left := tip_center - side_direction * 0.002
		var tip_right := tip_center + side_direction * 0.002
		var blade_triangles: Array = [
			[base_left, base_right, middle_right],
			[base_left, middle_right, middle_left],
			[middle_left, middle_right, tip_right],
			[middle_left, tip_right, tip_left]
		]
		for triangle_points in blade_triangles:
			for reverse_winding in [false, true]:
				var first_point: Vector3 = triangle_points[0] if not reverse_winding else triangle_points[2]
				var middle_point: Vector3 = triangle_points[1]
				var last_point: Vector3 = triangle_points[2] if not reverse_winding else triangle_points[0]
				var face_normal := (middle_point - first_point).cross(last_point - first_point).normalized()
				var first_vertex := vertices.size()
				vertices.append(first_point)
				vertices.append(middle_point)
				vertices.append(last_point)
				normals.append(face_normal)
				normals.append(face_normal)
				normals.append(face_normal)
				indices.append(first_vertex)
				indices.append(first_vertex + 1)
				indices.append(first_vertex + 2)

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	grass_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return grass_mesh




func _add_multimesh(
	node_name: String,
	mesh: Mesh,
	transforms: Array[Transform3D],
	material: Material
) -> MultiMeshInstance3D:
	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	multimesh.custom_aabb = AABB(Vector3(-28.0, -8.0, -2.0), Vector3(56.0, 22.0, 50.0))
	instance.multimesh = multimesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)

	# Bulk-write the 3D transform buffer instead of calling set_instance_transform
	# for every element. Godot's headless Dummy renderer intentionally leaves the
	# per-instance setter/getter unimplemented; MultiMesh.buffer is supported by
	# both the real renderers and the Dummy backend used by CI.
	var transform_buffer := PackedFloat32Array()
	transform_buffer.resize(transforms.size() * 12)
	for index in range(transforms.size()):
		var instance_transform := transforms[index]
		var offset := index * 12
		# Godot MultiMesh buffers are row-major: each row stores one world axis
		# component followed by the matching origin component.
		transform_buffer[offset] = instance_transform.basis.x.x
		transform_buffer[offset + 1] = instance_transform.basis.y.x
		transform_buffer[offset + 2] = instance_transform.basis.z.x
		transform_buffer[offset + 3] = instance_transform.origin.x
		transform_buffer[offset + 4] = instance_transform.basis.x.y
		transform_buffer[offset + 5] = instance_transform.basis.y.y
		transform_buffer[offset + 6] = instance_transform.basis.z.y
		transform_buffer[offset + 7] = instance_transform.origin.y
		transform_buffer[offset + 8] = instance_transform.basis.x.z
		transform_buffer[offset + 9] = instance_transform.basis.y.z
		transform_buffer[offset + 10] = instance_transform.basis.z.z
		transform_buffer[offset + 11] = instance_transform.origin.z
	multimesh.set_buffer(transform_buffer)

	var stored_buffer := multimesh.get_buffer()
	if stored_buffer.size() != transforms.size() * 12:
		push_error("MultiMesh %s buffer size mismatch: stored=%d expected=%d." % [
			node_name,
			stored_buffer.size(),
			transforms.size() * 12
		])
	return instance


func _build_terrain_and_road(ground_y: float) -> void:
	# Keep a broad forest floor, then place the country road to the right side
	# of the view at a clear distance from the house.
	_add_box(
		"ForestGround",
		Vector3(58.0, 0.22, 54.0),
		Vector3(0.0, ground_y - 0.14, 23.0),
		_grass_material
	)

	var road_center_x := ROAD_CENTER_X
	var road_center_z := ROAD_CENTER_Z
	_add_box(
		"RoadSurface",
		Vector3(28.0, 0.10, ROAD_WIDTH),
		Vector3(road_center_x, ground_y - 0.05, road_center_z),
		_road_material
	)

	for side in [-1.0, 1.0]:
		_add_box(
			"ForestRoadGravelShoulder_" + str(int(side)),
			Vector3(28.0, 0.035, 0.55),
			Vector3(road_center_x, ground_y - 0.006, road_center_z + side * (ROAD_WIDTH * 0.5 + 0.275)),
			_gravel_material
		)

	var line_material := _make_material(Color(0.63, 0.62, 0.53), 0.84)
	var marking_mesh := BoxMesh.new()
	marking_mesh.size = Vector3.ONE
	var edge_transforms: Array[Transform3D] = []
	for side in [-1.0, 1.0]:
		edge_transforms.append(_scaled_transform(
			Vector3(road_center_x, ground_y + 0.009, road_center_z + side * (ROAD_WIDTH * 0.5 - 0.22)),
			Vector3(27.4, 0.012, 0.055)
		))
	_add_multimesh("RoadEdgeMarkings", marking_mesh, edge_transforms, line_material)

	var dash_transforms: Array[Transform3D] = []
	for segment in range(9):
		var dash_x := road_center_x - 12.0 + float(segment) * 3.0
		dash_transforms.append(_scaled_transform(
			Vector3(dash_x, ground_y + 0.012, road_center_z),
			Vector3(1.05, 0.014, 0.075)
		))
	_add_multimesh("RoadCentreDashes", marking_mesh, dash_transforms, line_material)

	var wet_material := _make_material(Color(0.105, 0.13, 0.15), 0.36, 0.06)
	for index in range(5):
		var patch_x := road_center_x - 10.0 + float(index) * 4.5
		var patch_z := road_center_z - 1.15 + float(index % 2) * 2.0
		var patch := _add_box(
			"RoadDampPatch_%02d" % index,
			Vector3(0.55 + float(index % 2) * 0.35, 0.004, 0.34 + float(index % 3) * 0.16),
			Vector3(patch_x, ground_y + 0.006, patch_z),
			wet_material
		)
		patch.rotation.y = float(index % 3) * 0.17


func _build_sidewalks(ground_y: float) -> void:
	# A narrow concrete path follows the road; the road stays separated from the house.
	var road_center_x := ROAD_CENTER_X
	var road_center_z := ROAD_CENTER_Z
	for side in [-1.0, 1.0]:
		var label := "Near" if side < 0.0 else "Far"
		_add_box(
			"ForestRoadCurb" + label,
			Vector3(28.0, 0.13, 0.13),
			Vector3(road_center_x, ground_y + 0.012, road_center_z + side * (ROAD_WIDTH * 0.5 + 0.045)),
			_curb_material
		)
		_add_box(
			"ForestRoadSidewalk" + label,
			Vector3(28.0, 0.10, 0.78),
			Vector3(road_center_x, ground_y - 0.005, road_center_z + side * (ROAD_WIDTH * 0.5 + 0.48)),
			_sidewalk_material
		)


func _build_forest(ground_y: float) -> void:
	# Real tree silhouettes are built from low-poly trunks plus transparent
	# leaf-card impostors. Every visible band remains individual trees: no flat
	# skyline strip, repeated building-like blobs or stacked leaf balls.
	var rng := RandomNumberGenerator.new()
	rng.seed = TREE_SEED + 81
	var shelter_x := -10.8
	var shelter_z := ROAD_CENTER_Z + ROAD_WIDTH * 0.5 + 1.55

	var trunk_transforms: Array[Transform3D] = []
	var branch_transforms: Array[Transform3D] = []
	var near_canopy_groups: Array = []
	var middle_canopy_groups: Array = []
	var far_canopy_groups: Array = []
	var tree_positions: Array[Vector2] = []
	for species_index in range(4):
		var near_group: Array[Transform3D] = []
		var middle_group: Array[Transform3D] = []
		var far_group: Array[Transform3D] = []
		near_canopy_groups.append(near_group)
		middle_canopy_groups.append(middle_group)
		far_canopy_groups.append(far_group)

	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.052
	trunk_mesh.bottom_radius = 0.095
	trunk_mesh.height = 1.0
	trunk_mesh.radial_segments = 9
	var branch_mesh := CylinderMesh.new()
	branch_mesh.top_radius = 0.014
	branch_mesh.bottom_radius = 0.030
	branch_mesh.height = 1.0
	branch_mesh.radial_segments = 6

	var crossed_meshes: Array[ArrayMesh] = []
	var flat_meshes: Array[ArrayMesh] = []
	for species_index in range(4):
		crossed_meshes.append(_make_foliage_billboard_mesh(true, species_index))
		flat_meshes.append(_make_foliage_billboard_mesh(false, species_index))

	# Foreground and middle-distance trunks are spaced so trunks and leaf cards
	# do not collide into a continuous, unnatural wall.
	var tree_count := 0
	var tree_attempts := 0
	while tree_count < 38 and tree_attempts < 16000:
		tree_attempts += 1
		var tree_x := rng.randf_range(-26.0, 26.0)
		var tree_z := rng.randf_range(13.0, 30.0)
		if tree_z < 27.0 and absf(tree_x) < 5.7:
			continue
		if absf(tree_x - shelter_x) < 4.0 and absf(tree_z - shelter_z) < 3.0:
			continue
		var candidate := Vector2(tree_x, tree_z)
		var too_close := false
		for existing_position in tree_positions:
			if candidate.distance_to(existing_position) < 4.35:
				too_close = true
				break
		if too_close:
			continue
		tree_positions.append(candidate)

		var is_near_tree := tree_z < 20.5
		var crown_height := rng.randf_range(2.25, 2.70) if is_near_tree else rng.randf_range(2.10, 2.55)
		var crown_width := rng.randf_range(2.30, 2.95) if is_near_tree else rng.randf_range(2.15, 2.75)
		# The opening is about 2.5 m tall. Place the foliage in the actual window
		# sightline so the camera no longer sees a bare trunk under a hidden crown.
		var crown_center_y := rng.randf_range(1.82, 2.12) if is_near_tree else rng.randf_range(1.88, 2.20)
		var trunk_height := crown_center_y - crown_height * 0.18
		var trunk_width := rng.randf_range(0.82, 1.12)
		trunk_transforms.append(_scaled_transform(
			Vector3(tree_x, ground_y + trunk_height * 0.5, tree_z),
			Vector3(trunk_width, trunk_height, trunk_width)
		))

		# A small number of short limbs connect visibly into the lower crown.
		if is_near_tree:
			for branch_index in range(2):
				var branch_angle := rng.randf_range(0.0, TAU)
				var branch_direction := Vector3(
					cos(branch_angle) * 0.62,
					0.72,
					sin(branch_angle) * 0.62
				).normalized()
				var branch_length := rng.randf_range(0.42, 0.72)
				var branch_start := Vector3(
					tree_x,
					ground_y + trunk_height * rng.randf_range(0.70, 0.84),
					tree_z
				)
				var branch_center := branch_start + branch_direction * branch_length * 0.5
				var branch_x := branch_direction.cross(Vector3.UP).normalized()
				if branch_x.length_squared() < 0.001:
					branch_x = Vector3.RIGHT
				var branch_z := branch_x.cross(branch_direction).normalized()
				var branch_basis := Basis(branch_x, branch_direction, branch_z)
				branch_transforms.append(Transform3D(
					branch_basis.scaled(Vector3(1.0, branch_length, 1.0)),
					branch_center
				))

		var species_index := rng.randi_range(0, 2)
		if rng.randf() < 0.18:
			species_index = 3
		var canopy_basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(
			Vector3(crown_width, crown_height, crown_width)
		)
		var canopy_transform := Transform3D(
			canopy_basis,
			Vector3(tree_x, ground_y + crown_center_y, tree_z)
		)
		var target_group: Array[Transform3D]
		if is_near_tree:
			target_group = near_canopy_groups[species_index]
			target_group.append(canopy_transform)
			near_canopy_groups[species_index] = target_group
		else:
			target_group = middle_canopy_groups[species_index]
			target_group.append(canopy_transform)
			middle_canopy_groups[species_index] = target_group
		tree_count += 1

	_add_multimesh("ForestTreeTrunks", trunk_mesh, trunk_transforms, _bark_material)
	_add_multimesh("ForestTreeBranchesNear", branch_mesh, branch_transforms, _bark_material)
	for species_index in range(4):
		var near_group: Array[Transform3D] = near_canopy_groups[species_index]
		if not near_group.is_empty():
			_add_multimesh(
				"ForestTreeCanopyNear_%02d" % species_index,
				crossed_meshes[species_index],
				near_group,
				_tree_foliage_material
			)
		var middle_group: Array[Transform3D] = middle_canopy_groups[species_index]
		if not middle_group.is_empty():
			_add_multimesh(
				"ForestTreeCanopyMid_%02d" % species_index,
				crossed_meshes[species_index],
				middle_group,
				_tree_foliage_material
			)
	if tree_count < 35:
		push_error("Forest placement failed to create enough separated trees (%d / 38)." % tree_count)

	# Far trees remain individual tree cards instead of a flat image that reads
	# like a row of city buildings. Their narrow trunks still provide depth cues.
	var far_trunk_transforms: Array[Transform3D] = []
	var far_tree_count := 0
	for index in range(16):
		var far_x := -27.0 + float(index) * 3.55 + rng.randf_range(-0.18, 0.18)
		var far_z := rng.randf_range(34.0, 41.0)
		var far_crown_height := rng.randf_range(2.65, 3.35)
		var far_crown_width := rng.randf_range(2.20, 3.10)
		var far_crown_y := rng.randf_range(2.05, 2.36)
		var far_trunk_height := far_crown_y - far_crown_height * 0.16
		far_trunk_transforms.append(_scaled_transform(
			Vector3(far_x, ground_y + far_trunk_height * 0.5, far_z),
			Vector3(0.66, far_trunk_height, 0.66)
		))
		var species_index := rng.randi_range(0, 3)
		var far_basis := Basis(Vector3.UP, rng.randf_range(-0.10, 0.10)).scaled(
			Vector3(far_crown_width, far_crown_height, far_crown_width)
		)
		var far_transform := Transform3D(
			far_basis,
			Vector3(far_x, ground_y + far_crown_y, far_z)
		)
		var far_group: Array[Transform3D] = far_canopy_groups[species_index]
		far_group.append(far_transform)
		far_canopy_groups[species_index] = far_group
		far_tree_count += 1
	_add_multimesh("ForestDistantTreeTrunks", trunk_mesh, far_trunk_transforms, _bark_material)
	for species_index in range(4):
		var far_group: Array[Transform3D] = far_canopy_groups[species_index]
		if not far_group.is_empty():
			_add_multimesh(
				"ForestDistantTreeCanopies_%02d" % species_index,
				flat_meshes[species_index],
				far_group,
				_tree_foliage_material
			)
	if far_tree_count < 15:
		push_error("Distant forest tree-card band was incomplete (%d / 16)." % far_tree_count)

	# Low shrubs are compact crossed cutouts, not overlapping leaf balls.
	var shrub_groups: Array = []
	var shrub_positions: Array[Vector2] = []
	for species_index in range(4):
		var group: Array[Transform3D] = []
		shrub_groups.append(group)
	var shrub_count := 0
	var shrub_attempts := 0
	while shrub_count < 64 and shrub_attempts < 5000:
		shrub_attempts += 1
		var shrub_x := rng.randf_range(-26.0, 26.0)
		var shrub_z := rng.randf_range(9.5, 31.0)
		if absf(shrub_x - shelter_x) < 3.6 and absf(shrub_z - shelter_z) < 2.8:
			continue
		var shrub_position := Vector2(shrub_x, shrub_z)
		var overlaps_tree := false
		for tree_position in tree_positions:
			if shrub_position.distance_to(tree_position) < 2.25:
				overlaps_tree = true
				break
		if overlaps_tree:
			continue
		var overlaps_shrub := false
		for existing_shrub in shrub_positions:
			if shrub_position.distance_to(existing_shrub) < 1.7:
				overlaps_shrub = true
				break
		if overlaps_shrub:
			continue
		shrub_positions.append(shrub_position)
		var shrub_size := rng.randf_range(0.62, 0.88)
		var species_index := rng.randi_range(0, 3)
		var shrub_basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(
			Vector3(shrub_size * 1.18, shrub_size * 0.82, shrub_size * 1.18)
		)
		var shrub_transform := Transform3D(
			shrub_basis,
			Vector3(shrub_x, ground_y + shrub_size * 0.38, shrub_z)
		)
		var shrub_group: Array[Transform3D] = shrub_groups[species_index]
		shrub_group.append(shrub_transform)
		shrub_groups[species_index] = shrub_group
		shrub_count += 1
	for species_index in range(4):
		var shrub_group: Array[Transform3D] = shrub_groups[species_index]
		if not shrub_group.is_empty():
			_add_multimesh(
				"ForestUnderbrushCutout_%02d" % species_index,
				crossed_meshes[species_index],
				shrub_group,
				_tree_foliage_material
			)
	if shrub_count < 58:
		push_error("Forest roadside underbrush placement was incomplete (%d / 64)." % shrub_count)

	# Keep the grass plane, but cut the old dense tuft count to a mobile accent layer.
	var grass_mesh := _make_grass_tuft_mesh()
	var grass_dark: Array[Transform3D] = []
	var grass_light: Array[Transform3D] = []
	for index in range(1000):
		var grass_x := rng.randf_range(-26.0, 26.0)
		var grass_z := rng.randf_range(8.5, 31.0)
		if absf(grass_x - ROAD_CENTER_X) < 14.45 and absf(grass_z - ROAD_CENTER_Z) < 4.0:
			continue
		if absf(grass_x - shelter_x) < 2.15 and absf(grass_z - shelter_z) < 1.7:
			continue
		var width_scale := rng.randf_range(0.72, 1.12)
		var height_scale := rng.randf_range(0.68, 1.18)
		var yaw := rng.randf_range(0.0, TAU)
		var grass_basis := Basis(Vector3.UP, yaw).scaled(Vector3(width_scale, height_scale, width_scale))
		var grass_transform := Transform3D(grass_basis, Vector3(grass_x, ground_y + 0.012, grass_z))
		if index % 5 == 0:
			grass_light.append(grass_transform)
		else:
			grass_dark.append(grass_transform)
	_add_multimesh("ForestGrassTuftsDeep", grass_mesh, grass_dark, _grass_blade_material)
	_add_multimesh("ForestGrassTuftsFresh", grass_mesh, grass_light, _grass_blade_accent_material)

func _build_street_furniture(ground_y: float) -> void:
	var road_center_x := ROAD_CENTER_X
	var road_center_z := ROAD_CENTER_Z
	var lamp_positions := [-1.5, -8.5, -17.0]
	var pole_height := 5.0
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.035
	pole_mesh.bottom_radius = 0.065
	pole_mesh.height = 1.0
	pole_mesh.radial_segments = 9

	for index in range(lamp_positions.size()):
		var lamp_x: float = lamp_positions[index]
		var lamp_z := road_center_z + ROAD_WIDTH * 0.5 + 0.72
		var pole := _add_mesh(
			"ForestRoadStreetLampPole_%02d" % index,
			pole_mesh,
			Vector3(lamp_x, ground_y + pole_height * 0.5, lamp_z),
			_lamp_metal_material
		)
		pole.scale = Vector3(1.0, pole_height, 1.0)
		_add_box(
			"ForestRoadStreetLampArm_%02d" % index,
			Vector3(0.78, 0.055, 0.065),
			Vector3(lamp_x - 0.32, ground_y + pole_height - 0.17, lamp_z),
			_lamp_metal_material
		)
		_add_box(
			"ForestRoadStreetLampHead_%02d" % index,
			Vector3(0.35, 0.12, 0.23),
			Vector3(lamp_x - 0.70, ground_y + pole_height - 0.23, lamp_z),
			_lamp_metal_material
		)
		_add_box(
			"ForestRoadStreetLampEmitter_%02d" % index,
			Vector3(0.25, 0.025, 0.15),
			Vector3(lamp_x - 0.70, ground_y + pole_height - 0.295, lamp_z),
			_lamp_glow_material
		)
		var lamp_light := OmniLight3D.new()
		lamp_light.name = "ForestRoadStreetLampLight_%02d" % index
		lamp_light.position = Vector3(lamp_x - 0.70, ground_y + pole_height - 0.42, lamp_z - 0.15)
		lamp_light.light_color = Color(1.0, 0.75, 0.49)
		lamp_light.light_energy = 0.82
		lamp_light.omni_range = 7.0
		lamp_light.shadow_enabled = false
		add_child(lamp_light)

	# Small roadside bus shelter on the near shoulder, on the right side of the
	# view. It is a real 3D shelter with glass panels, bench and route sign.
	var shelter_x := -10.8
	var shelter_z := road_center_z + ROAD_WIDTH * 0.5 + 1.55
	var shelter_glass := _make_material(Color(0.42, 0.58, 0.63, 0.20), 0.22, 0.12)
	shelter_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shelter_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var shelter_metal := _make_material(Color(0.12, 0.15, 0.16), 0.58, 0.46)
	var bench_material := _make_material(Color(0.22, 0.17, 0.12), 0.86)
	_add_box(
		"BusStopShelterRoof",
		Vector3(3.05, 0.12, 1.42),
		Vector3(shelter_x, ground_y + 2.16, shelter_z),
		shelter_metal
	)
	_add_box(
		"BusStopShelterBackGlass",
		Vector3(2.92, 1.78, 0.045),
		Vector3(shelter_x, ground_y + 1.12, shelter_z + 0.66),
		shelter_glass
	)
	_add_box(
		"BusStopShelterSideGlassLeft",
		Vector3(0.045, 1.72, 1.30),
		Vector3(shelter_x - 1.48, ground_y + 1.10, shelter_z),
		shelter_glass
	)
	_add_box(
		"BusStopShelterSideGlassRight",
		Vector3(0.045, 1.72, 1.30),
		Vector3(shelter_x + 1.48, ground_y + 1.10, shelter_z),
		shelter_glass
	)
	for post_x in [-1.48, 1.48]:
		for post_z in [-0.66, 0.66]:
			var post := CylinderMesh.new()
			post.top_radius = 0.035
			post.bottom_radius = 0.045
			post.height = 2.18
			post.radial_segments = 7
			_add_mesh(
				"BusStopShelterPost_%s_%s" % [str(post_x), str(post_z)],
				post,
				Vector3(shelter_x + post_x, ground_y + 1.09, shelter_z + post_z),
				shelter_metal
			)
	_add_box(
		"BusStopBenchSeat",
		Vector3(2.18, 0.10, 0.40),
		Vector3(shelter_x, ground_y + 0.53, shelter_z + 0.34),
		bench_material
	)
	_add_box(
		"BusStopBenchBack",
		Vector3(2.18, 0.46, 0.09),
		Vector3(shelter_x, ground_y + 0.82, shelter_z + 0.54),
		bench_material
	)
	for support_x in [-0.86, 0.86]:
		_add_box(
			"BusStopBenchSupport_%s" % str(support_x),
			Vector3(0.09, 0.48, 0.30),
			Vector3(shelter_x + support_x, ground_y + 0.28, shelter_z + 0.34),
			shelter_metal
		)

	var sign_x := shelter_x - 1.95
	var sign_z := shelter_z - 0.12
	var sign_post := CylinderMesh.new()
	sign_post.top_radius = 0.035
	sign_post.bottom_radius = 0.045
	sign_post.height = 2.55
	sign_post.radial_segments = 7
	_add_mesh("ForestBusStopSignPost", sign_post, Vector3(sign_x, ground_y + 1.275, sign_z), shelter_metal)
	_add_box(
		"ForestBusStopSignBoard",
		Vector3(0.54, 0.72, 0.10),
		Vector3(sign_x, ground_y + 2.45, sign_z),
		_lamp_metal_material
	)
	_add_box(
		"ForestBusStopSignInset",
		Vector3(0.36, 0.52, 0.018),
		Vector3(sign_x, ground_y + 2.45, sign_z - 0.06),
		_lamp_glow_material
	)




func _build_night_sky(ground_y: float, aperture_width: float, aperture_height: float) -> void:
	var sky_material := _make_material(Color(0.018, 0.035, 0.075), 1.0)
	sky_material.emission_enabled = true
	sky_material.emission = Color(0.012, 0.028, 0.065)
	sky_material.emission_energy_multiplier = 0.48
	sky_material.disable_fog = true
	sky_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_add_box(
		"NightSkyBackdrop",
		Vector3(48.0, 13.0, 0.12),
		Vector3(0.0, ground_y + 4.8, 44.0),
		sky_material
	)

	var cloud_mesh := SphereMesh.new()
	cloud_mesh.radius = 0.5
	cloud_mesh.height = 0.72
	cloud_mesh.radial_segments = 8
	cloud_mesh.rings = 4
	var cloud_material := _make_material(Color(0.035, 0.055, 0.09), 1.0)
	for index in range(7):
		var side := -1.0 if index % 2 == 0 else 1.0
		var cloud := _add_mesh(
			"NightCloud_%02d" % index,
			cloud_mesh,
			Vector3(side * (1.0 + float(index % 3) * 2.1), ground_y + 2.8 + float(index % 2) * 0.48, 42.1 + float(index) * 0.10),
			cloud_material
		)
		cloud.scale = Vector3(2.0 + float(index % 3) * 0.65, 0.42, 0.68)

	var moon_mesh := SphereMesh.new()
	moon_mesh.radius = 0.47
	moon_mesh.height = 0.94
	moon_mesh.radial_segments = 14
	moon_mesh.rings = 8
	var moon := _add_mesh(
		"MoonSphere3D",
		moon_mesh,
		Vector3(aperture_width * 0.22, ground_y + 1.65, 43.25),
		_moon_material
	)
	moon.scale = Vector3.ONE * clampf(aperture_height / 1.8, 0.85, 1.15)

	var star_material := _make_material(Color(0.47, 0.56, 0.72), 1.0)
	star_material.emission_enabled = true
	star_material.emission = Color(0.32, 0.43, 0.67)
	star_material.emission_energy_multiplier = 0.35
	star_material.disable_fog = true
	star_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var star_mesh := SphereMesh.new()
	star_mesh.radius = 0.025
	star_mesh.height = 0.05
	star_mesh.radial_segments = 6
	star_mesh.rings = 3
	for index in range(10):
		var x := -8.0 + float((index * 7) % 16)
		var y := ground_y + 2.0 + float((index * 5) % 4) * 0.54
		var z := 43.40 + float((index * 3) % 3) * 0.10
		_add_mesh("NightStar_%02d" % index, star_mesh, Vector3(x, y, z), star_material)

	var mist_material := _make_material(Color(0.22, 0.27, 0.34, 0.14), 1.0)
	mist_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mist_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add_box(
		"DistantForestNightMist",
		Vector3(38.0, 0.46, 0.025),
		Vector3(0.0, ground_y + 0.82, 42.25),
		mist_material
	)

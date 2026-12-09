extends Node3D

# Lightweight, real 3D suburban streetscape built beyond the bedroom window.
# The window frame, glass, wall opening and blind remain authored separately.
const ROAD_WIDTH: float = 5.8
const ROAD_DEPTH: float = 34.0
const ROAD_START: float = 0.8
const TREE_SEED: int = 20261209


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
	_pine_material = _make_material(Color(0.075, 0.13, 0.095), 1.0)
	_pine_light_material = _make_material(Color(0.10, 0.17, 0.12), 1.0)
	_oak_material = _make_material(Color(0.075, 0.14, 0.105), 1.0)
	_bark_material = _make_material(Color(0.16, 0.105, 0.068), 0.98)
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
	for index in range(transforms.size()):
		multimesh.set_instance_transform(index, transforms[index])
	multimesh.custom_aabb = AABB(Vector3(-28.0, -8.0, -2.0), Vector3(56.0, 20.0, 42.0))
	instance.multimesh = multimesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance


func _build_terrain_and_road(ground_y: float) -> void:
	# Keep a broad forest floor, then place the country road to the right side
	# of the view at a clear distance from the house.
	_add_box(
		"ForestGround",
		Vector3(54.0, 0.22, 42.0),
		Vector3(0.0, ground_y - 0.14, 19.0),
		_grass_material
	)

	var road_center_x := 7.5
	var road_center_z := 17.0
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
	var road_center_x := 7.5
	var road_center_z := 17.0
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
	# The bedroom is on the edge of a wooded suburb: no row of houses, no garden
	# fences. Leave a visual clearing toward the right so the distant road and
	# small bus stop can be read through the window.
	var rng := RandomNumberGenerator.new()
	rng.seed = TREE_SEED + 81

	var trunk_transforms: Array[Transform3D] = []
	var lower_canopy_transforms: Array[Transform3D] = []
	var middle_canopy_transforms: Array[Transform3D] = []
	var upper_canopy_transforms: Array[Transform3D] = []
	for index in range(34):
		var x := 0.0
		var z := 0.0
		if index < 12:
			# Foreground tree clusters sit at the far left and right edges.
			var side := -1.0 if index % 2 == 0 else 1.0
			x = side * rng.randf_range(9.0, 17.0)
			z = rng.randf_range(4.0, 13.5)
		elif index < 26:
			# The rear tree line forms the forest horizon behind the road.
			x = rng.randf_range(-19.0, 25.0)
			z = rng.randf_range(24.0, 38.0)
		else:
			# A few staggered trees deepen the left-hand wooded edge.
			x = rng.randf_range(-20.0, -9.0)
			z = rng.randf_range(13.0, 29.0)

		var tree_height := rng.randf_range(5.1, 8.2)
		var trunk_height := tree_height * rng.randf_range(0.34, 0.43)
		trunk_transforms.append(_scaled_transform(
			Vector3(x, ground_y + trunk_height * 0.5, z),
			Vector3(1.0, trunk_height, 1.0)
		))
		lower_canopy_transforms.append(_scaled_transform(
			Vector3(x, ground_y + trunk_height + tree_height * 0.18, z),
			Vector3(tree_height * 0.68, tree_height * 0.43, tree_height * 0.68)
		))
		middle_canopy_transforms.append(_scaled_transform(
			Vector3(x, ground_y + trunk_height + tree_height * 0.45, z),
			Vector3(tree_height * 0.53, tree_height * 0.39, tree_height * 0.53)
		))
		upper_canopy_transforms.append(_scaled_transform(
			Vector3(x, ground_y + trunk_height + tree_height * 0.68, z),
			Vector3(tree_height * 0.35, tree_height * 0.34, tree_height * 0.35)
		))

	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.055
	trunk_mesh.bottom_radius = 0.095
	trunk_mesh.height = 1.0
	trunk_mesh.radial_segments = 7
	var pine_mesh := ConeMesh.new()
	pine_mesh.top_radius = 0.018
	pine_mesh.bottom_radius = 0.5
	pine_mesh.height = 1.0
	pine_mesh.radial_segments = 7
	pine_mesh.rings = 1
	_add_multimesh("ForestTreeTrunks", trunk_mesh, trunk_transforms, _bark_material)
	_add_multimesh("ForestPineCanopyLower", pine_mesh, lower_canopy_transforms, _pine_material)
	_add_multimesh("ForestPineCanopyMiddle", pine_mesh, middle_canopy_transforms, _pine_light_material)
	_add_multimesh("ForestPineCanopyUpper", pine_mesh, upper_canopy_transforms, _oak_material)

	var shrub_transforms: Array[Transform3D] = []
	var shrub_mesh := SphereMesh.new()
	shrub_mesh.radius = 0.5
	shrub_mesh.height = 0.62
	shrub_mesh.radial_segments = 7
	shrub_mesh.rings = 3
	for index in range(22):
		var side := -1.0 if index % 2 == 0 else 1.0
		var shrub_x := side * rng.randf_range(7.8, 15.0)
		var shrub_z := rng.randf_range(5.0, 12.5) if index < 12 else rng.randf_range(24.0, 36.0)
		var size := rng.randf_range(0.45, 0.95)
		shrub_transforms.append(_scaled_transform(
			Vector3(shrub_x, ground_y + size * 0.36, shrub_z),
			Vector3(size * 1.25, size * 0.72, size)
		))
	_add_multimesh("ForestUnderbrush", shrub_mesh, shrub_transforms, _pine_material)




func _build_residential_houses(ground_y: float) -> void:
	# Four small detached homes, each assembled from actual 3D wall, roof,
	# window, door, porch, fence and driveway meshes. Textured noise materials
	# keep the silhouettes readable without turning the scene into flat cards.
	var house_sides := [-1.0, 1.0, -1.0, 1.0]
	var house_depths := [8.5, 16.8, 25.4, 31.6]
	var house_offsets := [7.7, 7.9, 8.4, 7.5]
	var house_widths := [4.15, 4.35, 3.95, 4.05]
	var house_depth_sizes := [4.55, 4.30, 4.65, 4.20]

	for index in range(house_sides.size()):
		var side: float = house_sides[index]
		var house_depth: float = house_depths[index]
		var house_x: float = side * house_offsets[index]
		var house_width: float = house_widths[index]
		var house_depth_size: float = house_depth_sizes[index]
		var body_height := 2.35
		var wall_material: Material = _house_wall_material if index % 2 == 0 else _house_wall_alt_material
		var roof_material: Material = _roof_material if index % 2 == 0 else _roof_alt_material

		_add_box(
			"SuburbanHomeBody_%02d" % index,
			Vector3(house_width, body_height, house_depth_size),
			Vector3(house_x, ground_y + body_height * 0.5, house_depth),
			wall_material
		)

		# Contrasting corner boards and fascia give each home a readable profile.
		for corner_sign in [-1.0, 1.0]:
			_add_box(
				"SuburbanHomeCorner_%02d_%d" % [index, int(corner_sign)],
				Vector3(0.09, body_height + 0.03, 0.09),
				Vector3(house_x + corner_sign * (house_width * 0.5 - 0.05), ground_y + body_height * 0.5, house_depth - house_depth_size * 0.5 + 0.045),
				_house_trim_material
			)
			_add_box(
				"SuburbanHomeCornerBack_%02d_%d" % [index, int(corner_sign)],
				Vector3(0.09, body_height + 0.03, 0.09),
				Vector3(house_x + corner_sign * (house_width * 0.5 - 0.05), ground_y + body_height * 0.5, house_depth + house_depth_size * 0.5 - 0.045),
				_house_trim_material
			)

		var roof_span := house_width * 0.61
		var roof_center_y := ground_y + body_height + 0.43
		var roof_left := _add_box(
			"SuburbanHomeRoofA_%02d" % index,
			Vector3(roof_span, 0.17, house_depth_size + 0.48),
			Vector3(house_x - house_width * 0.305, roof_center_y, house_depth),
			roof_material
		)
		roof_left.rotation.z = 0.39
		var roof_right := _add_box(
			"SuburbanHomeRoofB_%02d" % index,
			Vector3(roof_span, 0.17, house_depth_size + 0.48),
			Vector3(house_x + house_width * 0.305, roof_center_y, house_depth),
			roof_material
		)
		roof_right.rotation.z = -0.39
		_add_box(
			"SuburbanHomeRidge_%02d" % index,
			Vector3(0.14, 0.13, house_depth_size + 0.56),
			Vector3(house_x, ground_y + body_height + 0.91, house_depth),
			_house_trim_material
		)

		var facade_x := house_x - side * (house_width * 0.5 + 0.025)
		var window_x := facade_x - side * 0.075
		for window_index in range(2):
			var window_z := house_depth + (float(window_index) - 0.5) * 2.05
			_add_box(
				"SuburbanHomeWindowFrame_%02d_%d" % [index, window_index],
				Vector3(0.105, 0.78, 0.82),
				Vector3(window_x, ground_y + 1.53, window_z),
				_window_frame_material
			)
			_add_box(
				"SuburbanHomeWindowGlass_%02d_%d" % [index, window_index],
				Vector3(0.035, 0.61, 0.65),
				Vector3(window_x - side * 0.065, ground_y + 1.53, window_z),
				_window_glow_material if (index + window_index) % 3 != 0 else _window_glass_material
			)
			_add_box(
				"SuburbanHomeWindowSill_%02d_%d" % [index, window_index],
				Vector3(0.14, 0.07, 0.91),
				Vector3(window_x - side * 0.04, ground_y + 1.12, window_z),
				_house_trim_material
			)

		var door_z := house_depth + (0.25 if index % 2 == 0 else -0.25)
		_add_box(
			"SuburbanHomeDoor_%02d" % index,
			Vector3(0.11, 1.75, 0.76),
			Vector3(window_x, ground_y + 0.91, door_z),
			_house_door_material
		)
		_add_box(
			"SuburbanHomeDoorGlass_%02d" % index,
			Vector3(0.035, 0.46, 0.36),
			Vector3(window_x - side * 0.07, ground_y + 1.25, door_z),
			_window_glass_material
		)
		_add_box(
			"SuburbanHomePorchAwning_%02d" % index,
			Vector3(0.62, 0.09, 1.42),
			Vector3(facade_x - side * 0.30, ground_y + 2.02, door_z),
			roof_material
		)
		_add_box(
			"SuburbanHomePorchStep_%02d" % index,
			Vector3(0.34, 0.13, 1.03),
			Vector3(facade_x - side * 0.23, ground_y + 0.07, door_z),
			_sidewalk_material
		)
		_add_box(
			"SuburbanHomePorchLight_%02d" % index,
			Vector3(0.085, 0.16, 0.085),
			Vector3(facade_x - side * 0.11, ground_y + 2.08, door_z - 0.62),
			_lamp_glow_material
		)

		# Driveways run from the footpath to the front door, perpendicular to the road.
		_add_box(
			"SuburbanDriveway_%02d" % index,
			Vector3(2.85, 0.045, 1.34),
			Vector3(side * 4.62, ground_y + 0.014, door_z),
			_sidewalk_material
		)


		var fence_x := side * 4.15
		# Leave a real gate opening aligned with the driveway; the fence must not
		# visually block the path from the footpath to the house.
		var gate_gap := 1.55
		var fence_segment_length := (house_depth_size - gate_gap) * 0.5
		for segment_index in range(2):
			var segment_side := -1.0 if segment_index == 0 else 1.0
			var segment_center_z := house_depth + segment_side * (gate_gap * 0.5 + fence_segment_length * 0.5)
			_add_box(
				"FrontYardFenceRailLow_%02d_%d" % [index, segment_index],
				Vector3(0.10, 0.09, fence_segment_length),
				Vector3(fence_x, ground_y + 0.27, segment_center_z),
				_fence_material
			)
			_add_box(
				"FrontYardFenceRailHigh_%02d_%d" % [index, segment_index],
				Vector3(0.10, 0.09, fence_segment_length),
				Vector3(fence_x, ground_y + 0.62, segment_center_z),
				_fence_material
			)
			for picket_index in range(4):
				var picket_z := segment_center_z - fence_segment_length * 0.5 + 0.12 + float(picket_index) * (fence_segment_length - 0.24) / 3.0
				_add_box(
					"FrontYardFencePicket_%02d_%d_%d" % [index, segment_index, picket_index],
					Vector3(0.075, 0.70, 0.075),
					Vector3(fence_x, ground_y + 0.40, picket_z),
					_fence_material
				)
		var mailbox_post := CylinderMesh.new()
		mailbox_post.top_radius = 0.035
		mailbox_post.bottom_radius = 0.045
		mailbox_post.height = 0.72
		mailbox_post.radial_segments = 7
		_add_mesh(
			"SuburbanMailboxPost_%02d" % index,
			mailbox_post,
			Vector3(side * 3.75, ground_y + 0.36, door_z + 1.45),
			_bark_material
		)
		_add_box(
			"SuburbanMailbox_%02d" % index,
			Vector3(0.32, 0.22, 0.24),
			Vector3(side * 3.75, ground_y + 0.78, door_z + 1.45),
			_mailbox_material
		)

func _build_street_furniture(ground_y: float) -> void:
	var road_center_x := 7.5
	var road_center_z := 17.0
	var lamp_positions := [-1.5, 8.5, 17.0]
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
	var shelter_x := 10.8
	var shelter_z := road_center_z - ROAD_WIDTH * 0.5 - 1.55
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

	var sign_x := shelter_x + 1.95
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
		Vector3(0.0, ground_y + 4.8, 34.5),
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
			Vector3(side * (1.0 + float(index % 3) * 2.1), ground_y + 2.8 + float(index % 2) * 0.48, 25.0 + float(index) * 1.1),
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
		Vector3(aperture_width * 0.22, ground_y + 1.65, 28.5),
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
		var z := 27.0 + float((index * 3) % 7)
		_add_mesh("NightStar_%02d" % index, star_mesh, Vector3(x, y, z), star_material)

	var mist_material := _make_material(Color(0.22, 0.27, 0.34, 0.14), 1.0)
	mist_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mist_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add_box(
		"LowResidentialNightHaze",
		Vector3(28.0, 0.46, 0.025),
		Vector3(0.0, ground_y + 0.82, 19.5),
		mist_material
	)

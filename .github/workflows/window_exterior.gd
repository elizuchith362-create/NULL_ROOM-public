extends Node3D

# Lightweight, real 3D roadside environment built beyond the bedroom window.
# The window frame, glass, wall opening and blind remain authored separately.
const ROAD_WIDTH: float = 6.2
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
	_build_guardrails(ground_y)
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

	_road_material = _make_material(Color(0.16, 0.18, 0.20), 0.88, 0.02)
	_road_material.albedo_texture = asphalt_texture
	_road_material.roughness_texture = asphalt_texture
	_road_material.uv1_scale = Vector3(9.0, 9.0, 1.0)

	_grass_material = _make_material(Color(0.09, 0.14, 0.105), 1.0)
	_grass_material.albedo_texture = grass_texture
	_grass_material.uv1_scale = Vector3(5.0, 5.0, 1.0)

	_gravel_material = _make_material(Color(0.20, 0.21, 0.19), 0.98)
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
	# A continuous terrain slab makes the road feel connected to the forest,
	# rather than like a floating strip pasted behind the glass.
	_add_box(
		"ForestGround",
		Vector3(48.0, 0.22, ROAD_DEPTH + 4.0),
		Vector3(0.0, ground_y - 0.14, ROAD_DEPTH * 0.5 + 1.0),
		_grass_material
	)

	var road_center_z := ROAD_START + ROAD_DEPTH * 0.5
	_add_box(
		"RoadSurface",
		Vector3(ROAD_WIDTH, 0.10, ROAD_DEPTH),
		Vector3(0.0, ground_y - 0.05, road_center_z),
		_road_material
	)

	for side in [-1.0, 1.0]:
		_add_box(
			"GravelShoulder_" + str(int(side)),
			Vector3(0.62, 0.035, ROAD_DEPTH),
			Vector3(side * (ROAD_WIDTH * 0.5 + 0.31), ground_y - 0.006, road_center_z),
			_gravel_material
		)

	var line_material := _make_material(Color(0.48, 0.50, 0.48), 0.82)
	var edge_transforms: Array[Transform3D] = []
	for side in [-1.0, 1.0]:
		edge_transforms.append(_scaled_transform(
			Vector3(side * (ROAD_WIDTH * 0.5 - 0.24), ground_y + 0.009, road_center_z),
			Vector3(0.055, 0.012, ROAD_DEPTH - 0.5)
		))
	var edge_mesh := BoxMesh.new()
	edge_mesh.size = Vector3(1.0, 1.0, 1.0)
	_add_multimesh("RoadEdgeMarkings", edge_mesh, edge_transforms, line_material)

	var dash_transforms: Array[Transform3D] = []
	for segment in range(11):
		var dash_z := ROAD_START + 1.2 + float(segment) * 2.75
		dash_transforms.append(_scaled_transform(
			Vector3(0.0, ground_y + 0.012, dash_z),
			Vector3(0.075, 0.014, 1.05)
		))
	_add_multimesh("RoadCentreDashes", edge_mesh, dash_transforms, line_material)

	# A few low, irregular damp patches catch the lamp without turning the
	# country road into a glossy mirror.
	var wet_material := _make_material(Color(0.105, 0.13, 0.15), 0.34, 0.08)
	for index in range(6):
		var patch_x := -2.2 + float((index * 7) % 5) * 0.88
		var patch_z := 3.2 + float(index) * 4.4
		var patch := _add_box(
			"RoadDampPatch_%02d" % index,
			Vector3(0.34 + float(index % 3) * 0.18, 0.004, 0.52 + float(index % 2) * 0.42),
			Vector3(patch_x, ground_y + 0.006, patch_z),
			wet_material
		)
		patch.rotation.y = float(index % 3) * 0.17


func _build_guardrails(ground_y: float) -> void:
	var post_mesh := BoxMesh.new()
	post_mesh.size = Vector3(0.085, 0.72, 0.085)
	var post_transforms: Array[Transform3D] = []
	for side in [-1.0, 1.0]:
		var rail_x := side * (ROAD_WIDTH * 0.5 + 1.06)
		for index in range(13):
			var z := 4.0 + float(index) * 1.82
			post_transforms.append(_scaled_transform(
				Vector3(rail_x, ground_y + 0.34, z),
				Vector3.ONE
			))
		_add_box(
			"Guardrail_" + str(int(side)),
			Vector3(0.10, 0.12, 23.4),
			Vector3(rail_x, ground_y + 0.69, 14.9),
			_rail_material
		)
	_add_multimesh("GuardrailPosts", post_mesh, post_transforms, _rail_material)

	var reflector_material := _make_material(Color(0.58, 0.57, 0.48), 0.5, 0.12)
	for index in range(8):
		var z := 5.0 + float(index) * 2.65
		for side in [-1.0, 1.0]:
			_add_box(
				"GuardrailReflector_%02d_%d" % [index, int(side)],
				Vector3(0.035, 0.10, 0.045),
				Vector3(side * (ROAD_WIDTH * 0.5 + 1.06), ground_y + 0.72, z),
				reflector_material
			)


func _build_forest(ground_y: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = TREE_SEED

	var trunk_transforms: Array[Transform3D] = []
	var pine_lower_transforms: Array[Transform3D] = []
	var pine_middle_transforms: Array[Transform3D] = []
	var pine_upper_transforms: Array[Transform3D] = []

	# Trees beside the road, then a second distant row that closes the horizon.
	for index in range(34):
		var side := -1.0 if index % 2 == 0 else 1.0
		var pair_index := int(index / 2)
		var depth := 3.0 + float(pair_index % 14) * 1.95 + rng.randf_range(-0.65, 0.65)
		var lateral := side * rng.randf_range(4.3, 8.8)
		if pair_index >= 10:
			depth = 25.0 + rng.randf_range(-1.5, 5.0)
			lateral = rng.randf_range(-15.0, 15.0)
		var tree_height := rng.randf_range(4.1, 6.4)
		var trunk_height := tree_height * rng.randf_range(0.31, 0.39)
		trunk_transforms.append(_scaled_transform(
			Vector3(lateral, ground_y + trunk_height * 0.5, depth),
			Vector3(1.0, trunk_height, 1.0)
		))

		var tier_bases := [
			trunk_height - 0.18,
			trunk_height + tree_height * 0.15,
			trunk_height + tree_height * 0.34
		]
		var tier_heights := [
			tree_height * 0.54,
			tree_height * 0.46,
			tree_height * 0.38
		]
		var tier_radii := [
			tree_height * 0.28,
			tree_height * 0.215,
			tree_height * 0.15
		]
		for tier in range(3):
			var cone_height: float = tier_heights[tier]
			var radius: float = tier_radii[tier] * rng.randf_range(0.92, 1.08)
			var local_position := Vector3(
				lateral,
				ground_y + float(tier_bases[tier]) + cone_height * 0.5,
				depth
			)
			var transform := _scaled_transform(
				local_position,
				Vector3(radius * 2.0, cone_height, radius * 2.0)
			)
			if tier == 0:
				pine_lower_transforms.append(transform)
			elif tier == 1:
				pine_middle_transforms.append(transform)
			else:
				pine_upper_transforms.append(transform)

	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.055
	trunk_mesh.bottom_radius = 0.085
	trunk_mesh.height = 1.0
	trunk_mesh.radial_segments = 7
	var pine_mesh := ConeMesh.new()
	pine_mesh.top_radius = 0.025
	pine_mesh.bottom_radius = 0.5
	pine_mesh.height = 1.0
	pine_mesh.radial_segments = 7
	_add_multimesh("PineTrunkInstances", trunk_mesh, trunk_transforms, _bark_material)
	_add_multimesh("PineFoliageLower", pine_mesh, pine_lower_transforms, _pine_material)
	_add_multimesh("PineFoliageMiddle", pine_mesh, pine_middle_transforms, _pine_light_material)
	_add_multimesh("PineFoliageUpper", pine_mesh, pine_upper_transforms, _pine_material)

	var oak_trunks: Array[Transform3D] = []
	var oak_canopies: Array[Transform3D] = []
	var oak_side_canopies: Array[Transform3D] = []
	for index in range(16):
		var side := -1.0 if index % 2 == 0 else 1.0
		var lateral := side * rng.randf_range(5.4, 13.5)
		var depth := rng.randf_range(6.0, 29.0)
		var tree_height := rng.randf_range(3.2, 5.2)
		var trunk_height := tree_height * 0.46
		oak_trunks.append(_scaled_transform(
			Vector3(lateral, ground_y + trunk_height * 0.5, depth),
			Vector3(1.0, trunk_height, 1.0)
		))
		oak_canopies.append(_scaled_transform(
			Vector3(lateral, ground_y + trunk_height + tree_height * 0.23, depth),
			Vector3(tree_height * 0.56, tree_height * 0.42, tree_height * 0.52)
		))
		oak_side_canopies.append(_scaled_transform(
			Vector3(lateral + side * tree_height * 0.22, ground_y + trunk_height + tree_height * 0.18, depth + 0.22),
			Vector3(tree_height * 0.34, tree_height * 0.30, tree_height * 0.34)
		))

	var oak_mesh := SphereMesh.new()
	oak_mesh.radius = 0.5
	oak_mesh.height = 1.0
	oak_mesh.radial_segments = 7
	oak_mesh.rings = 4
	_add_multimesh("OakTrunkInstances", trunk_mesh, oak_trunks, _bark_material)
	_add_multimesh("OakCanopyMain", oak_mesh, oak_canopies, _oak_material)
	_add_multimesh("OakCanopySide", oak_mesh, oak_side_canopies, _pine_light_material)

	var shrub_transforms: Array[Transform3D] = []
	var shrub_mesh := SphereMesh.new()
	shrub_mesh.radius = 0.5
	shrub_mesh.height = 0.55
	shrub_mesh.radial_segments = 6
	shrub_mesh.rings = 3
	for index in range(34):
		var side := -1.0 if index % 2 == 0 else 1.0
		var lateral := side * rng.randf_range(3.8, 8.5)
		var depth := rng.randf_range(2.0, 30.0)
		var size := rng.randf_range(0.42, 0.90)
		shrub_transforms.append(_scaled_transform(
			Vector3(lateral, ground_y + 0.22, depth),
			Vector3(size * 1.5, size, size)
		))
	_add_multimesh("RoadsideShrubInstances", shrub_mesh, shrub_transforms, _oak_material)


func _build_street_furniture(ground_y: float) -> void:
	var lamp_x := -3.65
	var lamp_z := 5.0
	var pole_height := 4.65
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.035
	pole_mesh.bottom_radius = 0.065
	pole_mesh.height = pole_height
	pole_mesh.radial_segments = 9
	_add_mesh(
		"StreetLampPole",
		pole_mesh,
		Vector3(lamp_x, ground_y + pole_height * 0.5, lamp_z),
		_lamp_metal_material
	)
	_add_box(
		"StreetLampArm",
		Vector3(0.80, 0.055, 0.065),
		Vector3(lamp_x + 0.34, ground_y + pole_height - 0.16, lamp_z),
		_lamp_metal_material
	)
	_add_box(
		"StreetLampHead",
		Vector3(0.36, 0.11, 0.22),
		Vector3(lamp_x + 0.70, ground_y + pole_height - 0.22, lamp_z),
		_lamp_metal_material
	)
	_add_box(
		"StreetLampEmitter",
		Vector3(0.25, 0.025, 0.15),
		Vector3(lamp_x + 0.70, ground_y + pole_height - 0.285, lamp_z),
		_lamp_glow_material
	)

	var lamp_light := OmniLight3D.new()
	lamp_light.name = "StreetLampLight"
	lamp_light.position = Vector3(lamp_x + 0.70, ground_y + pole_height - 0.40, lamp_z + 0.25)
	lamp_light.light_color = Color(1.0, 0.73, 0.46)
	lamp_light.light_energy = 1.05
	lamp_light.omni_range = 8.5
	lamp_light.shadow_enabled = false
	add_child(lamp_light)

	# A single old roadside utility pole and three restrained overhead cables
	# establish the rural location without adding buildings or urban clutter.
	var power_x := 3.55
	var power_z := 12.0
	var power_height := 5.1
	var power_pole := CylinderMesh.new()
	power_pole.top_radius = 0.055
	power_pole.bottom_radius = 0.09
	power_pole.height = power_height
	power_pole.radial_segments = 8
	_add_mesh(
		"RuralUtilityPole",
		power_pole,
		Vector3(power_x, ground_y + power_height * 0.5, power_z),
		_bark_material
	)
	_add_box(
		"UtilityCrossArm",
		Vector3(1.05, 0.075, 0.075),
		Vector3(power_x, ground_y + power_height - 0.28, power_z),
		_lamp_metal_material
	)
	var cable_mesh := CylinderMesh.new()
	cable_mesh.top_radius = 0.012
	cable_mesh.bottom_radius = 0.012
	cable_mesh.height = 18.0
	cable_mesh.radial_segments = 5
	var cable_material := _make_material(Color(0.035, 0.045, 0.05), 0.74, 0.12)
	for index in range(3):
		var cable := _add_mesh(
			"OverheadCable_%d" % index,
			cable_mesh,
			Vector3(power_x + (float(index) - 1.0) * 0.32, ground_y + power_height - 0.20, 21.0),
			cable_material
		)
		cable.rotation.x = PI * 0.5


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
		"LowForestMist",
		Vector3(28.0, 0.46, 0.025),
		Vector3(0.0, ground_y + 0.82, 19.5),
		mist_material
	)

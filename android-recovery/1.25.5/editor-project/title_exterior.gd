extends "res://window_exterior.gd"



const Traffic = preload("res://title_traffic.gd")
const SkyLook = preload("res://title_longroad_sky.gdshader")
const LightCone = preload("res://title_longroad_beam.gdshader")
const RoadMist = preload("res://title_horizon_mist.gdshader")
const Finish = preload("res://title_longroad_finish.gdshader")
const Grain = preload("res://assets/ui/dialogue_grain.png")
enum Surface{ASPHALT, PAINT, CURB, WINDOW, BRICK, SIDING, SLATS, IRON, ENAMEL, IVORY, TRIM, LEAVES, GROUND}
var _materials: Dictionary = {}
const CAMERA_ORIGIN: = Vector3(13.24, 1.56, 3.64)
const LOOK_TO: = Vector3(-44.0, 2.72, 10.61)
var _camera: = Camera3D.new()
var _sky: = ShaderMaterial.new()
var _road_haze: = ShaderMaterial.new()
var _traffic: = Traffic.new()
var _main_lamp: OmniLight3D
var _time: = 0.0
var _seed: = RandomNumberGenerator.new()

func _ready() -> void :
	_seed.seed = TREE_SEED + 139
	_build_materials()
	_make_view()
	_long_road()
	_place_shared_shelter()
	_place_shared_trees()
	_house_edge()
	_power_lines()
	_sky_and_hills()
	_finish_street()
	_foreground_depth()
	_traffic.name = "TitleTraffic"
	_traffic.position = Vector3(-10.0, 0.0, ROAD_CENTER_Z)
	add_child(_traffic)

func _make_view() -> void :
	var env: = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#111a2b")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.34, 0.4, 0.56)
	env.ambient_light_energy = 0.66
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true
	env.fog_light_color = Color(0.085, 0.11, 0.18)
	env.fog_density = 0.02
	env.fog_aerial_perspective = 0.0
	_camera.name = "AlongTheRoad"
	_camera.environment = env
	_camera.fov = 49.0
	_camera.near = 0.08
	_camera.far = 180.0
	add_child(_camera)
	_camera.position = CAMERA_ORIGIN
	_camera.look_at(LOOK_TO)
	_camera.make_current()
	var sky_fill: = DirectionalLight3D.new()
	sky_fill.name = "ColdOvercast"
	sky_fill.rotation_degrees = Vector3(-34.0, -42.0, 0.0)
	sky_fill.light_color = Color(0.58, 0.68, 0.91)
	sky_fill.light_energy = 0.62
	sky_fill.shadow_enabled = false
	add_child(sky_fill)

func _long_road() -> void :
	_road_material.uv1_triplanar = true
	_road_material.uv1_world_triplanar = true
	_road_material.uv1_scale = Vector3(0.59, 0.59, 0.59)
	_build_terrain_and_road(0.0)
	_build_sidewalks(0.0)
	var floor_mesh: = get_node("ForestGround") as MeshInstance3D
	floor_mesh.mesh = (floor_mesh.mesh as BoxMesh).duplicate()
	(floor_mesh.mesh as BoxMesh).size = Vector3(139.0, 0.22, 87.0)
	floor_mesh.position = Vector3(-30.0, - 0.14, 3.0)
	for node in get_children():
		if not node is MeshInstance3D: continue
		if node.name == "RoadSurface" or str(node.name).begins_with("ForestRoadGravelShoulder") or str(node.name).begins_with("ForestRoadCurb") or str(node.name).begins_with("ForestRoadSidewalk"):
			node.mesh = (node.mesh as BoxMesh).duplicate()
			var road_box: = node.mesh as BoxMesh
			road_box.size.x = 103.0
			node.position.x = -31.0
	for label in ["RoadEdgeMarkings", "RoadCentreDashes"]:
		var old: = get_node(label) as MultiMeshInstance3D
		remove_child(old)
		old.queue_free()
	var marking: = BoxMesh.new()
	marking.size = Vector3.ONE
	var marks: Array[Transform3D] = []
	for side in [-1.0, 1.0]:
		marks.append(_scaled_transform(Vector3(-31.0, 0.012, ROAD_CENTER_Z + side * (ROAD_WIDTH * 0.5 - 0.22)), Vector3(103.0, 0.012, 0.052)))
	for i in range(27):
		marks.append(_scaled_transform(Vector3(18.0 - 3.6 * i, 0.012, ROAD_CENTER_Z), Vector3(1.36, 0.012, 0.07)))
	_add_multimesh("TitleRoadMarkings", marking, marks, _make_material(Color(0.43, 0.45, 0.43), 0.94), AABB(Vector3(-83.0, - 0.1, 0.0), Vector3(104.0, 0.22, 7.0)))

func _place_shared_shelter() -> void :
	_build_street_furniture(0.0)


	var old_center: = Vector3(-10.8, 0.0, ROAD_CENTER_Z + ROAD_WIDTH * 0.5 + 1.55)
	var new_center: = Vector3(2.4, 0.052, ROAD_CENTER_Z - 3.86)
	var face_road: = Basis(Vector3.UP, PI)
	for child in get_children():
		var label: = str(child.name)
		if label.begins_with("BusStop") or label.begins_with("ForestBusStop"):
			var item: = child as Node3D
			var delta: = item.position - old_center
			item.position = new_center + face_road * delta
			item.rotate_y(PI)
		elif label.begins_with("ForestRoadStreetLamp"):
			remove_child(child)
			child.queue_free()


	_add_box("ShelterApron", Vector3(4.09, 0.145, 1.85), Vector3(2.4, - 0.0205, - 0.471), _finish(Surface.CURB))
	for foot in find_children("BusStopBenchSupport_*", "MeshInstance3D", false, false):
		var leg: = foot as MeshInstance3D
		leg.position.y -= 0.021
		(leg.mesh as BoxMesh).size.y += 0.038
	var roof: = get_node("BusStopShelterRoof") as MeshInstance3D
	roof.hide()
	for side in [-1.0, 1.0]:
		var gable: = _add_box("ShelterRoofSlope", Vector3(3.19, 0.084, 1.06), new_center + Vector3(0.0, 2.27, float(side) * 0.47), roof.material_override)
		gable.rotation.x = float(side) * 0.27
	for child in get_children():
		if str(child.name).begins_with("ForestBusStopSign"):
			child.hide()
	var sign_z: = ROAD_CENTER_Z - 4.16
	var sign_x: = 4.11
	_pipe(Vector3(sign_x, 0.0, sign_z), Vector3(sign_x, 2.61, sign_z), 0.032, 0.026, _lamp_metal_material, "StopSignPost")
	var round_sign: = CylinderMesh.new()
	round_sign.top_radius = 0.231;round_sign.bottom_radius = 0.231;round_sign.height = 0.062;round_sign.radial_segments = 16
	var board: = _add_mesh("RoundBusSign", round_sign, Vector3(sign_x, 2.53, sign_z), _make_material(Color(0.31, 0.18, 0.17), 0.92))
	board.rotation.z = - PI * 0.5

	var mark: = _finish(Surface.IVORY)
	var cutout: = _finish(Surface.ENAMEL)
	_add_box("BusSignBody", Vector3(0.021, 0.139, 0.235), Vector3(sign_x + 0.042, 2.55, sign_z), mark)
	_add_box("BusSignWindow", Vector3(0.014, 0.055, 0.169), Vector3(sign_x + 0.059, 2.573, sign_z), cutout)
	for pair in [-1.0, 1.0]:
		_add_box("BusSignWheel", Vector3(0.023, 0.037, 0.042), Vector3(sign_x + 0.048, 2.471, sign_z + 0.074 * pair), mark)
	_add_box("BusTimetable", Vector3(0.079, 0.89, 0.27), Vector3(sign_x, 1.82, sign_z), _sidewalk_material)
	for i in range(8):
		_add_box("TimetableLine", Vector3(0.013, 0.011, 0.17), Vector3(sign_x + 0.046, 1.98 - i * 0.075, sign_z), _curb_material)
	for k in range(10):
		var lx: = 1.0 - 4.0 * k

		var rail_start: = lx - 1.98
		var rail_end: = minf(lx + 1.98, new_center.x - 1.68)
		if rail_end <= rail_start: continue
		_add_box("RoadsideGuardrail", Vector3(rail_end - rail_start, 0.105, 0.084), Vector3((rail_start + rail_end) * 0.5, 0.52, ROAD_CENTER_Z - 3.62), _curb_material)
		if k % 2 == 0: _add_box("GuardrailStanchion", Vector3(0.08, 0.54, 0.12), Vector3(lx - 1.1, 0.27, ROAD_CENTER_Z - 3.66), _lamp_metal_material)


	var braces: Array[Transform3D] = []
	for side in [-1.0, 1.0]:
		for y in [0.271, 2.122]:
			braces.append(_scaled_transform(Vector3(2.4 + 1.48 * side, y, - 0.36), Vector3(0.067, 0.062, 1.34)))
		braces.append(_scaled_transform(Vector3(2.4, 2.17, - 0.36 + 0.66 * side), Vector3(3.055, 0.102, 0.082)))
		braces.append(_scaled_transform(Vector3(2.4 + 1.48 * side, 2.337, - 0.36), Vector3(0.072, 0.25, 0.072)))
	braces.append(_scaled_transform(Vector3(2.4, 0.27, -1.02), Vector3(3.06, 0.06, 0.058)))
	_add_multimesh("ShelterStructure", BoxMesh.new(), braces, _finish(Surface.IRON), AABB(Vector3(0.72, 0.19, -1.12), Vector3(3.33, 2.33, 1.67)))
	var glass: = get_node("BusStopShelterBackGlass") as MeshInstance3D
	glass.material_override = (glass.material_override as StandardMaterial3D).duplicate()
	(glass.material_override as StandardMaterial3D).albedo_color.a = 0.11
	var lens: = SphereMesh.new()
	lens.radius = 0.195;lens.height = 0.073;lens.radial_segments = 16;lens.rings = 4
	var cap: = CylinderMesh.new()
	cap.top_radius = 0.188;cap.bottom_radius = 0.208;cap.height = 0.086;cap.radial_segments = 16

	var x: = 4.1
	var z: = ROAD_CENTER_Z + 3.38
	var shade: = Vector3(x - 0.04, 3.51, z - 0.77)
	_pipe(Vector3(x, 0.0, z), Vector3(x, 8.1, z), 0.09, 0.071, _lamp_metal_material, "MainPole")
	var a: = Vector3(x, 3.11, z)
	for i in range(1, 9):
		var t: = float(i) / 8.0
		var b: = Vector3(x - 0.04 * t, 3.11 + 0.49 * sin(t * PI * 0.5), z - 0.78 * t)
		_pipe(a, b, 0.027, 0.024, _lamp_metal_material, "LampArm")
		a = b
	_add_mesh("StreetLampCap", cap, shade, _lamp_metal_material)
	_add_mesh("WarmStreetEmitter", lens, shade - Vector3.UP * 0.042, _lamp_glow_material)
	_main_lamp = OmniLight3D.new()
	_main_lamp.name = "WarmStreetPool"
	_main_lamp.position = shade - Vector3.UP * 0.16
	_main_lamp.light_color = Color(1.0, 0.76, 0.52)
	_main_lamp.light_energy = 1.68
	_main_lamp.omni_range = 8.2
	_main_lamp.omni_attenuation = 1.43
	add_child(_main_lamp)
	var mat: = ShaderMaterial.new()
	mat.shader = LightCone
	mat.set_shader_parameter("grain", Grain)
	var face: = QuadMesh.new()
	face.size = Vector2(4.85, 4.7)
	var beam: = _add_mesh("ThinLampMist", face, shade - Vector3.UP * 1.63 + Vector3(0.06, 0.0, - 0.19), mat)
	beam.rotation.y = PI * 0.47

func _pipe(a: Vector3, b: Vector3, r0: float, r1: float, mat: Material, n: String) -> void :
	if a.distance_squared_to(b) < 0.0001: return
	var mesh: = CylinderMesh.new()
	mesh.top_radius = r1;mesh.bottom_radius = r0;mesh.height = a.distance_to(b);mesh.radial_segments = 7
	var item: = _add_mesh(n, mesh, (a + b) * 0.5, mat)
	item.quaternion = Quaternion(Vector3.UP, (b - a).normalized())




func _place_shared_trees() -> void :
	var wood: Array[Transform3D] = []
	var near: Array[Transform3D] = []
	var far: Array[Transform3D] = []
	var low: Array[Transform3D] = []
	var area: = AABB(Vector3(-107.0, -2.0, -49.0), Vector3(123.0, 26.0, 105.0))
	for side: float in [-1.0, 1.0]:

		for band in 2:
			var x: = 0.25 if side < 0.0 else -3.8
			x -= 3.3 * band
			while x > -78.0:
				var offset: = _seed.randf_range(5.6, 8.0) + 6.7 * band
				var h: = _seed.randf_range(4.5, 8.9) + 3.0 * band
				if side < 0.0 and x > -13.0: h *= 0.56
				if side > 0.0 and x > -8.0: h *= 0.6
				var base: = Vector3(x, - 0.08, ROAD_CENTER_Z + side * offset)
				_tree(base, h, wood, near if x > -11.0 and band == 0 else far)
				x -= _seed.randf_range(3.65, 6.8) + 1.7 * band
		for i in 54:
			var x: = _seed.randf_range(-41.0, 2.0)
			var z: = ROAD_CENTER_Z + side * _seed.randf_range(4.44, 7.58)
			if side < 0.0 and x > - 0.3: continue
			var h: = _seed.randf_range(0.39, 1.23)
			var p: = Vector3(x, h * 0.34, z)
			low.append(Transform3D(Basis(Vector3.UP, _seed.randf() * TAU).scaled(Vector3(2.9, 1.7, 2.4) * h), p))


	_tree(Vector3(3.5, - 0.08, -3.11), 4.86, wood, near)
	_tree(Vector3(2.3, - 0.08, 11.45), 5.65, wood, near)
	var limb: = CylinderMesh.new()
	limb.bottom_radius = 1.0
	limb.top_radius = 0.49
	limb.height = 1.0
	limb.radial_segments = 6
	limb.cap_top = false
	limb.cap_bottom = false
	_add_multimesh("WoodlandTrunks", limb, wood, _bark_material, area)
	_add_multimesh("WoodlandCanopy", _crown_mesh(true), near, _finish(Surface.LEAVES), area)
	_add_multimesh("WoodlandDistance", _crown_mesh(false), far, _finish(Surface.LEAVES), area)
	_add_multimesh("WoodlandUnderstory", _make_leaf_cluster_mesh(), low, _finish(Surface.LEAVES), area)
	var grass_mesh: = _make_grass_tuft_mesh()
	var grass: Array[Transform3D] = []
	for i in range(340):
		var side: float = 1.0 if i % 2 == 0 else -1.0
		var at: = Vector3(_seed.randf_range(-29.0, 14.0), 0.011, ROAD_CENTER_Z + side * _seed.randf_range(3.72, 6.2))
		if at.x > 0.0 and at.x < 5.0 and side < 0.0: continue
		if at.x > 2.0 and at.x < 8.6 and side > 0.0: continue
		var scale_: = _seed.randf_range(0.62, 1.11)
		grass.append(Transform3D(Basis(Vector3.UP, _seed.randf_range(0.0, TAU)).scaled(Vector3.ONE * scale_), at))
	_add_multimesh("RoadsideGrassFromWindowSet", grass_mesh, grass, _grass_blade_material, AABB(Vector3(-32.0, - 0.1, -5.0), Vector3(50.0, 1.5, 18.0)))

func _house_edge() -> void :


	var p: = Vector3(5.69, 1.44, 9.46)
	_add_box("CroppedHouse", Vector3(5.45, 2.88, 4.2), p, _house_wall_material)
	_add_box("HouseFoundation", Vector3(5.57, 0.33, 4.32), Vector3(p.x, 0.16, p.z), _house_trim_material)
	var roof_near: = _add_box("EavesByRoad", Vector3(6.12, 0.14, 2.55), Vector3(p.x, 3.3, 8.38), _roof_material)
	roof_near.rotation.x = - 0.4
	var roof_far: = _add_box("EavesFar", Vector3(6.12, 0.14, 2.55), Vector3(p.x, 3.3, 10.69), _roof_material)
	roof_far.rotation.x = 0.4
	var w: = Vector3(5.1, 1.82, 7.34)
	_add_box("HouseWindowRecess", Vector3(1.45, 1.17, 0.07), w, _window_frame_material)
	_add_box("DimWarmWindow", Vector3(1.32, 1.05, 0.034), w + Vector3.FORWARD * 0.055, _window_glow_material)
	for j in [ - 0.64, 0.0, 0.64]:
		_add_box("WindowMullion", Vector3(0.046, 1.08, 0.052), w + Vector3(j, 0.0, - 0.091), _window_frame_material)
	for j in [ - 0.51, 0.51]:
		_add_box("WindowRail", Vector3(1.35, 0.055, 0.054), w + Vector3(0.0, j, - 0.091), _window_frame_material)
	_add_box("LeftYardBoundary", Vector3(6.0, 1.07, 0.24), Vector3(5.1, 0.53, 7.08), _house_trim_material)

func _power_lines() -> void :
	var poles: Array[Vector3] = []
	var spans: Array[Transform3D] = []
	for k in range(5):
		var x: = 4.1 - float(k) * 16.5
		var z: = ROAD_CENTER_Z + 3.38
		poles.append(Vector3(x, 7.67, z))
		if k != 0:
			_pipe(Vector3(x, 0, z), Vector3(x, 7.86, z), 0.09, 0.068, _lamp_metal_material, "DistantPole")
		_pipe(Vector3(x, 7.59, z - 0.52), Vector3(x, 7.59, z + 0.63), 0.037, 0.033, _lamp_metal_material, "Crossbar")
	for i in range(poles.size() - 1):
		for off in [ - 0.43, 0.02, 0.54]:
			var a: = poles[i] + Vector3.BACK * float(off)
			var b: = poles[i + 1] + Vector3.BACK * float(off)
			var prev: = a
			for seg in range(1, 7):
				var t: = float(seg) / 6.0
				var pt: = a.lerp(b, t) - Vector3.UP * sin(t * PI) * 0.82
				spans.append(_segment(prev, pt, 0.012))
				prev = pt
	var wire: = CylinderMesh.new()
	wire.height = 1.0
	wire.top_radius = 1.0
	wire.bottom_radius = 1.0
	wire.cap_top = false
	wire.cap_bottom = false
	wire.radial_segments = 5
	_add_multimesh("PowerCables", wire, spans, _lamp_metal_material, AABB(Vector3(-64.0, 6.0, 6.0), Vector3(69.0, 2.0, 2.0)))

func _sky_and_hills() -> void :
	_sky.shader = SkyLook
	_sky.set_shader_parameter("grain", Grain)
	var bg: = QuadMesh.new()
	bg.size = Vector2(392.0, 168.0)
	var card: = _add_mesh("LayeredNightClouds", bg, Vector3(-112.0, 22.0, 3.5), _sky)
	card.rotation.y = PI * 0.5
	_build_roadside_relief()
	_road_haze.shader = RoadMist
	_road_haze.set_shader_parameter("grain", Grain)
	var mist_card: = QuadMesh.new()
	mist_card.size = Vector2(53.0, 10.4)
	var haze: = _add_mesh("SlowMistAcrossRoad", mist_card, Vector3(-41.0, 1.21, 3.7), _road_haze)
	haze.rotation.y = PI * 0.5

func _process(dt: float) -> void :
	_time += dt
	_camera.position = CAMERA_ORIGIN + Vector3(0.12 * sin(_time * 0.42), 0.026 * sin(_time * 0.61), 0.22 * sin(_time * 0.33))
	_camera.look_at(LOOK_TO)
	_sky.set_shader_parameter("drift", _time * 0.009)
	_road_haze.set_shader_parameter("slow_time", _time)
	_main_lamp.light_energy = 1.68 + 0.048 * sin(_time * 0.88)


func _finish(kind: int) -> ShaderMaterial:
	if not _materials.has(kind):
		var mat: = ShaderMaterial.new()
		mat.shader = Finish
		mat.set_shader_parameter("surface_kind", kind)
		mat.set_shader_parameter("grain", Grain)
		_materials[kind] = mat
	return _materials[kind]

func _finish_street() -> void :
	for child in get_children():
		if not child is GeometryInstance3D: continue
		var label: = str(child.name)
		var kind: = -1
		if label == "RoadSurface": kind = Surface.ASPHALT
		elif label == "ForestGround": kind = Surface.GROUND
		elif label == "TitleRoadMarkings": kind = Surface.PAINT
		elif label.begins_with("RoadDampPatch"): child.hide()
		elif label.begins_with("ForestRoadCurb") or label.begins_with("ForestRoadSidewalk") or label.begins_with("ForestRoadGravel"): kind = Surface.CURB
		elif label == "DimWarmWindow": kind = Surface.WINDOW
		elif label == "LeftYardBoundary": kind = Surface.BRICK
		elif label == "CroppedHouse": kind = Surface.SIDING
		elif label.begins_with("BusStopBenchSupport"): kind = Surface.IRON
		elif label.begins_with("BusStopBench"): kind = Surface.SLATS
		elif label.begins_with("BusStopShelterPost") or label.begins_with("Guardrail") or label.begins_with("RoadsideGuardrail") or label in ["MainPole", "StopSignPost"]: kind = Surface.IRON
		elif label == "RoundBusSign": kind = Surface.ENAMEL
		elif label in ["BusSignBand", "BusTimetable"]: kind = Surface.IVORY
		elif label.begins_with("TimetableLine") or label.begins_with("ShelterRoofSlope") or label.begins_with("Window"): kind = Surface.TRIM
		if kind >= 0: child.material_override = _finish(kind)

	var back: = get_node("BusStopBenchBack") as MeshInstance3D
	var seat: = get_node("BusStopBenchSeat") as MeshInstance3D
	back.hide()
	seat.hide()
	for i in 4:
		_add_box("BackSlat", Vector3(2.16, 0.09, 0.074), back.position + Vector3(0.0, - 0.17 + 0.116 * i, 0.0), _finish(Surface.SLATS))
		_add_box("SeatSlat", Vector3(2.16, 0.064, 0.086), seat.position + Vector3(0.0, 0.0, - 0.15 + 0.1 * i), _finish(Surface.SLATS))
	for side in [-1.0, 1.0]:
		_add_box("BenchBracket", Vector3(0.064, 0.55, 0.053), back.position + Vector3(0.86 * side, - 0.055, 0.058), _finish(Surface.IRON))
		_add_box("EavesLip", Vector3(3.27, 0.068, 0.058), Vector3(2.4, 2.18, - 0.36 + 0.97 * side), _finish(Surface.IRON))
		for wing in [-1.0, 1.0]:
			var lip: = _add_box("GableLip", Vector3(0.055, 0.066, 1.06), Vector3(2.4 + 1.6 * side, 2.31, - 0.36 + 0.47 * wing), _finish(Surface.IRON))
			lip.rotation.x = 0.27 * wing
	_add_box("RidgeCap", Vector3(3.29, 0.071, 0.106), Vector3(2.4, 2.49, - 0.36), _finish(Surface.IRON))
	_add_box("BoundaryCoping", Vector3(6.1, 0.049, 0.305), Vector3(5.1, 1.08, 7.08), _finish(Surface.IRON))
	_add_box("TimberSill", Vector3(1.65, 0.079, 0.239), Vector3(5.1, 1.211, 7.252), _finish(Surface.IRON))
	_add_box("Fascia", Vector3(6.17, 0.096, 0.137), Vector3(5.69, 2.78, 7.18), _finish(Surface.TRIM))
	_pipe(Vector3(3.13, 0.06, 7.265), Vector3(3.13, 2.81, 7.265), 0.047, 0.047, _finish(Surface.IRON), "Downpipe")
	for i in 3:
		_pipe(Vector3(4.1, 0.55 + 1.17 * i, 6.88), Vector3(4.1, 0.62 + 1.17 * i, 6.88), 0.104, 0.104, _finish(Surface.TRIM), "PoleCollar")



func _segment(a: Vector3, b: Vector3, radius: float) -> Transform3D:
	var axis: = b - a
	var basis: = Basis(Quaternion(Vector3.UP, axis.normalized()))
	return Transform3D(basis.scaled_local(Vector3(radius, axis.length(), radius)), a.lerp(b, 0.5))

func _tree(base: Vector3, h: float, wood: Array[Transform3D], leaves: Array[Transform3D]) -> void :
	var phase: = _seed.randf() * TAU
	var lean: = Vector3(cos(phase), 0.0, sin(phase)) * 0.081 * h
	var fork: = base + Vector3.UP * (h * 0.424) + lean * 0.41
	var tip: = base + Vector3.UP * (h * 0.862) + lean
	wood.append(_segment(base, fork, 0.029 * h))
	wood.append(_segment(fork, tip, 0.016 * h))
	leaves.append(Transform3D(Basis(Vector3.UP, phase).scaled(Vector3(0.3, 0.233, 0.315) * h), tip))
	var n: = 6 if base.x > -12.0 else 4
	for j in n:
		var t: = float(j) / n
		var angle: = phase + 2.4 * j
		var direction: = Vector3(cos(angle), 0.0, sin(angle))
		var shoulder: = fork.lerp(tip, t * 0.68)
		var v: = direction * _seed.randf_range(0.25, 0.36) * (1.0 - 0.36 * t)
		var elbow: = shoulder + (v * 0.62 + Vector3.UP * 0.043) * h
		var end: = shoulder + (v + Vector3.UP * _seed.randf_range(0.123, 0.204)) * h
		wood.append(_segment(shoulder, elbow, 0.011 * h))
		wood.append(_segment(elbow, end, 0.006 * h))
		var size: = Vector3(0.213, 0.142, 0.2) * h * _seed.randf_range(0.81, 1.17)
		leaves.append(Transform3D(Basis(Vector3.UP, angle).scaled(size), end))

func _crown_mesh(close: bool) -> ArrayMesh:


	var rng: = RandomNumberGenerator.new()
	rng.seed = TREE_SEED + 18
	var tuft: = SphereMesh.new()
	tuft.radius = 1.0
	tuft.height = 2.0
	tuft.radial_segments = 5
	tuft.rings = 2
	var source: = tuft.get_mesh_arrays()
	var faces: PackedInt32Array = source[Mesh.ARRAY_INDEX]
	var points: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var vertices: = PackedVector3Array()
	var normals: = PackedVector3Array()
	var indices: = PackedInt32Array()
	var n: = 29 if close else 7
	for j in n:
		var y: = float(j) * 2.0 / float(n) - 1.0
		var angle: = j * 2.39996323
		var r: = sqrt(maxf(0.0, 1.0 - y * y))
		var direction: = Vector3(r * cos(angle), y, r * sin(angle))
		var reach: = rng.randf_range(0.56, 0.83) if close else 0.64
		var size: = Vector3(0.421, 0.45, 0.375) * rng.randf_range(0.72, 1.17) if close else Vector3(0.61, 0.63, 0.59)
		var centre: = direction * reach
		if j == 0:
			size = Vector3(0.8, 0.78, 0.77)
			centre = Vector3.ZERO
		var base: = vertices.size()

		var turn: = Basis.from_euler(Vector3(angle * 0.34, angle, - angle * 0.51))
		for local in points:
			var p: Vector3 = turn * local
			var shape: = 0.955 + 0.14 * sin(p.x * 5.0 + 3.1 * p.z + angle) * cos(p.y * 2.3 + angle)
			vertices.append(centre + p * size * shape)
			normals.append((0.61 * p + centre).normalized())
		for i in faces:
			indices.append(i + base)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh: = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _build_roadside_relief() -> void :
	for side in [-1.0, 1.0]:
		var surface: = SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var tiles: = 23
		for i in range(tiles):
			for j in range(18):
				var a: = _relief_point(i, j, side)
				var b: = _relief_point(i + 1, j, side)
				var c: = _relief_point(i, j + 1, side)
				var d: = _relief_point(i + 1, j + 1, side)
				for p in ([a, c, b, b, c, d] if side < 0.0 else [a, b, c, b, d, c]):
					surface.add_vertex(p)
		surface.generate_normals()
		var mat: = _make_material(Color("#192627") if side < 0.0 else Color("#151d25"), 1.0)
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_add_mesh("RoadsideRelief" if side < 0.0 else "FarRoadsideRelief", surface.commit(), Vector3.ZERO, mat)

func _relief_point(i: int, j: int, side: float) -> Vector3:
	var x: = 8.0 - 4.75 * i
	var distance_from_road: = 7.1 + 3.1 * j
	var bump: = 0.58 + 0.2 * sin(i * 0.49) + 0.13 * sin(i * 0.92 + j * 0.47)
	var elevation: = pow(clampf(float(j) / 12.0, 0.0, 1.0), 0.85) * bump * (26.0 if side < 0.0 else 15.0)
	elevation *= 0.41 + 0.59 * smoothstep(0.0, 7.0, float(i))
	return Vector3(x, elevation - 0.12, ROAD_CENTER_Z + side * distance_from_road)



func _foreground_depth() -> void :
	var layer: = Node3D.new()
	layer.name = "ForegroundDepth"
	add_child(layer)
	var seam: = BoxMesh.new()
	seam.size = Vector3(0.021, 0.003, 0.75)
	var joints: Array[Transform3D] = []
	for side in [-1.0, 1.0]:
		for i in range(29):
			var x: = 13.0 - float(i) * 1.24
			joints.append(Transform3D(Basis.IDENTITY, Vector3(x, 0.0468, ROAD_CENTER_Z + float(side) * 3.38)))
	_add_multimesh("PavementJoints", seam, joints, _finish(Surface.TRIM), AABB(Vector3(-24.0, 0.0, - 0.4), Vector3(38.0, 1.0, 8.0))).reparent(layer)
	for i in range(2):
		var x: = 4.92 + float(i) * 2.25
		var z: = ROAD_CENTER_Z - 3.02
		var post: = _add_box("NearBarrierPost", Vector3(0.093, 0.63, 0.095), Vector3(x, 0.315, z), _finish(Surface.IRON))
		post.reparent(layer)
	var rail: = _add_box("NearRoadBarrier", Vector3(4.92, 0.121, 0.094), Vector3(7.04, 0.6, ROAD_CENTER_Z - 3.02), _finish(Surface.IRON))
	rail.reparent(layer)

	var grass: = _make_grass_tuft_mesh()
	var tufts: Array[Transform3D] = []
	for i in range(66):
		var x: = _seed.randf_range(6.3, 13.7)
		var z: = ROAD_CENTER_Z - _seed.randf_range(3.8, 4.7)
		var f: = _seed.randf_range(0.85, 1.54)
		tufts.append(Transform3D(Basis(Vector3.UP, _seed.randf_range(0.0, TAU)).scaled(Vector3.ONE * f), Vector3(x, 0.012, z)))
	_add_multimesh("CloseGrass", grass, tufts, _grass_blade_material, AABB(Vector3(6.0, - 0.15, -1.4), Vector3(9.0, 2.0, 3.0))).reparent(layer)

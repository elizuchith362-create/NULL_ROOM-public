extends Node3D


const BEDSIDE_ON_ENERGY: = 1.28
const BULB_ON_ENERGY: = 1.24
const BEDSIDE_YELLOW: = Color("#ffe397")
const BED_LIGHT: = 1 << 10
const OBJECT_LIGHT: = 1 << 11
const WINDOW_SHADOW_LAYER: = 1 << 18
const WARDROBE_EDGE_LAYER: = 1 << 19
const GROUND_Y: = 0.157
const FOOTPRINTS: = [
	["BedroomFurniture/Bed/OptimizedBedModel", Vector2(0.9, 0.91), 0.39], 
	["BedroomFurniture/OptimizedNightstandModel", Vector2(0.95, 0.95), 0.4], 
	["BedroomFurniture/Wardrobe/OptimizedWardrobeModel", Vector2(0.88, 0.95), 0.47], 
	["BedroomFurniture/Desk", Vector2(0.97, 0.88), 0.33], 
]
const SHADE: = "\nshader_type spatial;\nrender_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;\nvoid fragment() {\n\tvec2 d = abs(UV * 2.0 - 1.0);\n\tvec2 q = d * d;\n\tfloat box = max(q.x,q.y) + min(q.x,q.y)*0.34;\n\tALBEDO = vec3(0.0);\n\tALPHA = COLOR.a * (1.0 - smoothstep(0.22, 0.93, box));\n}\n"











func _paint_footprint(surface: SurfaceTool, center: Vector3, extent: Vector2, strength: float) -> void :
	if extent.x < 0.1 or extent.y < 0.1:
		return
	for uv in [Vector2(0, 0), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Vector2(0, 1), Vector2(1, 1)]:
		var p: Vector2 = (uv - Vector2(0.5, 0.5)) * extent
		surface.set_uv(uv)
		surface.set_color(Color(1, 1, 1, strength))
		surface.add_vertex(Vector3(center.x + p.x, GROUND_Y, center.z + p.y))



func _shadow_box(owner: Node3D, bounds: AABB, center: Vector3, fraction: Vector3) -> void :
	var box: = BoxMesh.new()
	box.size = bounds.size * fraction
	var caster: = MeshInstance3D.new()
	caster.name = "WindowShadowShape"
	caster.mesh = box
	caster.layers = WINDOW_SHADOW_LAYER
	caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	caster.position = bounds.position + bounds.size * center
	owner.add_child(caster)

func _shadow_bounds(world: Node3D, prop: Node3D, owner: Node3D) -> AABB:
	if prop == null:
		return AABB()
	var roots: Array[Node3D] = [prop]
	return world.call("_compute_visible_mesh_bounds_in_space", roots, owner)

func _install_window_shadow_shapes(world: Node3D) -> void :
	var bed: = _shadow_bounds(world, world.get_node_or_null(FOOTPRINTS[0][0]), self)
	if bed.has_volume():
		_shadow_box(self, bed, Vector3(0.5, 0.34, 0.53), Vector3(0.96, 0.55, 0.92))
		_shadow_box(self, bed, Vector3(0.5, 0.52, 0.1), Vector3(0.91, 0.94, 0.13))
	var table: = _shadow_bounds(world, world.get_node_or_null(FOOTPRINTS[1][0]), self)
	if table.has_volume():
		_shadow_box(self, table, Vector3(0.5, 0.54, 0.5), Vector3(0.95, 0.88, 0.94))
	var wardrobe: = _shadow_bounds(world, world.get_node_or_null(FOOTPRINTS[2][0]), self)
	if wardrobe.has_volume():
		_shadow_box(self, wardrobe, Vector3(0.5, 0.5, 0.5), Vector3(0.89, 0.96, 0.9))
	var desk_root: = world.get_node_or_null("BedroomFurniture/Desk/ImportedDeskChairSet") as Node3D
	if desk_root != null:

		var desk: = _shadow_bounds(world, desk_root, self)
		if desk.has_volume():
			_shadow_box(self, desk, Vector3(0.5, 0.94, 0.5), Vector3(0.98, 0.1, 0.93))
			for x: float in [0.16, 0.84]:
				_shadow_box(self, desk, Vector3(x, 0.47, 0.51), Vector3(0.27, 0.84, 0.87))
	var chair: = world.get("computer_chair_visual") as Node3D
	var rig: = world.get("computer_chair_motion_root") as Node3D
	if is_instance_valid(chair) and is_instance_valid(rig):
		var b: = _shadow_bounds(world, chair, rig)
		if b.has_volume():
			_shadow_box(rig, b, Vector3(0.5, 0.48, 0.51), Vector3(0.82, 0.11, 0.76))
			_shadow_box(rig, b, Vector3(0.5, 0.76, 0.78), Vector3(0.8, 0.46, 0.2))



func _tag_light_receivers(root: Node, mask: int) -> void :
	if root == null:
		return
	if root is MeshInstance3D:
		root.layers |= mask
	for mesh in root.find_children("*", "MeshInstance3D", true, false):
		mesh.layers |= mask

func _finish_bedroom(world: Node3D) -> void :
	for name in ["BackWallLeft", "BackWallRight", "DoorHeader", "LeftWall", "LeftWallFront", "LeftWallSill", "LeftWallHeader", "RightWall", "FrontWall"]:
		var mesh: = world.get_node_or_null("Room/" + name + "/Mesh") as MeshInstance3D
		if mesh != null and mesh.material_override is StandardMaterial3D:
			var matte: = mesh.material_override.duplicate() as StandardMaterial3D
			var c: = matte.albedo_color
			matte.albedo_color = Color(c.r * 0.68, c.g * 0.68, c.b * 0.68, c.a)
			matte.metallic_specular = 0.08
			mesh.material_override = matte

			if name.begins_with("LeftWall") or name == "BackWallLeft":
				mesh.layers |= BED_LIGHT

	var floor_mesh: = world.get_node_or_null("Room/Floor/DetailedWoodPlanks") as MeshInstance3D
	if floor_mesh != null:
		var source: = floor_mesh.get_active_material(0) as StandardMaterial3D
		if source != null:
			var mat: = source.duplicate() as StandardMaterial3D
			mat.metallic_specular = 0.17
			mat.roughness = 1.0
			floor_mesh.material_override = mat
		_tag_light_receivers(world.get_node("Room/Floor"), BED_LIGHT)
	for name in ["Bed", "OptimizedNightstandModel", "ImportedBedsideLampModel", "BedsideBook", "Rug", "Curtains", "ComputerChairMotionRoot", "Desk/ImportedDeskChairSet"]:
		_tag_light_receivers(world.get_node_or_null("BedroomFurniture/" + name), BED_LIGHT)
	for tissue_node in world.find_children("*Tissue*", "Node3D", true, false):
		_tag_light_receivers(tissue_node, BED_LIGHT)
	for name in ["Desk", "Bookshelf", "OptimizedNightstandModel", "Bed", "Wardrobe", "ComputerChairMotionRoot"]:
		_tag_light_receivers(world.get_node_or_null("BedroomFurniture/" + name), OBJECT_LIGHT)

func install(world: Node3D) -> void :
	var environment_node: = world.get_node("WorldEnvironment") as WorldEnvironment
	environment_node.environment = environment_node.environment.duplicate() as Environment
	var env: = environment_node.environment
	env.ambient_light_color = Color(0.397, 0.438, 0.481)


	env.ambient_light_energy = 0.225
	env.adjustment_saturation = 0.65
	env.adjustment_contrast = 1.025
	env.glow_enabled = false



	var key: = world.get_node("WindowMoonFillLight") as SpotLight3D
	key.position = Vector3(-3.69, 2.04, -1.12)
	key.look_at(world.to_global(Vector3(0.12, 0.36, -0.45)), Vector3.UP)
	key.light_energy = 0.82
	key.light_color = Color(0.7, 0.79, 0.88)
	key.spot_angle = 37.0
	key.spot_range = 8.45
	key.spot_attenuation = 0.66
	key.spot_angle_attenuation = 1.16
	key.light_specular = 0.115
	var high_quality: = int(world.get("graphics_quality")) == 2
	key.shadow_enabled = high_quality
	key.shadow_bias = 0.075
	key.shadow_normal_bias = 0.85
	key.shadow_opacity = 0.71
	key.light_cull_mask = 1 | 4 | 8 | WINDOW_SHADOW_LAYER
	key.shadow_caster_mask = WINDOW_SHADOW_LAYER | 4
	if high_quality:
		_install_window_shadow_shapes(world)

	var room_fill: = world.get_node("BedroomFurniture/Window/WindowMoonlightFill") as OmniLight3D
	room_fill.light_energy = 0.0
	room_fill.hide()

	_finish_bedroom(world)

	var lamp: = world.get_node("BedsideLampLight") as OmniLight3D
	var is_on: = bool(world.get("bedside_lamp_is_on"))
	lamp.shadow_enabled = false
	lamp.light_color = BEDSIDE_YELLOW
	lamp.light_energy = BEDSIDE_ON_ENERGY if is_on else 0.0
	lamp.light_cull_mask = BED_LIGHT | 4
	lamp.omni_range = 3.64
	lamp.omni_attenuation = 0.95
	lamp.light_specular = 0.065
	var bulb: = world.find_child("BedsideLampBulbGlow", true, false) as MeshInstance3D
	if bulb != null and bulb.material_override is StandardMaterial3D:
		var bulb_finish: = bulb.material_override as StandardMaterial3D
		bulb_finish.emission = BEDSIDE_YELLOW
		bulb_finish.albedo_color = Color("#f7db94")
		bulb_finish.emission_energy_multiplier = BULB_ON_ENERGY if is_on else 0.0
		bulb.layers |= BED_LIGHT
	var model: = world.get_node_or_null("BedroomFurniture/ImportedBedsideLampModel")
	if model:
		for part in model.find_children("*", "MeshInstance3D", true, false):
			var finish: = part.get_active_material(0) as BaseMaterial3D
			if finish != null:
				finish.backlight_enabled = true
				finish.backlight = Color(0.4, 0.34, 0.26)
	var old_shade: = world.get("lamp_shade_material") as StandardMaterial3D
	if old_shade != null:
		old_shade.emission = BEDSIDE_YELLOW
		old_shade.emission_energy_multiplier = BULB_ON_ENERGY if is_on else 0.0

	var bounce: = SpotLight3D.new()
	bounce.name = "BedroomWallBounce"
	add_child(bounce)
	bounce.position = Vector3(0.56, 1.65, -1.11)
	bounce.look_at(world.to_global(Vector3(-0.19, 0.8, -2.8)), Vector3.UP)
	bounce.light_color = Color(0.71, 0.77, 0.86)
	bounce.light_energy = 0.25
	bounce.spot_range = 4.3
	bounce.spot_angle = 43.0
	bounce.spot_attenuation = 0.67
	bounce.spot_angle_attenuation = 0.98
	bounce.light_specular = 0.09
	bounce.light_cull_mask = OBJECT_LIGHT
	bounce.shadow_enabled = false



	var cabinet: = world.get_node_or_null(FOOTPRINTS[2][0]) as Node3D
	if cabinet != null:
		for n in cabinet.find_children("*", "MeshInstance3D", true, false):
			n.layers |= WARDROBE_EDGE_LAYER
		var edge: = SpotLight3D.new()
		edge.name = "WardrobeEdge"
		add_child(edge)
		edge.position = Vector3(1.12, 1.78, -2.02)
		edge.look_at(world.to_global(Vector3(3.3, 1.03, -2.61)), Vector3.UP)
		edge.light_color = Color(0.74, 0.79, 0.87)
		edge.light_energy = 0.23
		edge.spot_range = 3.35
		edge.spot_attenuation = 0.49
		edge.spot_angle = 37.0
		edge.spot_angle_attenuation = 0.82
		edge.light_specular = 0.075
		edge.light_cull_mask = WARDROBE_EDGE_LAYER
		edge.shadow_enabled = false

	var ceiling: = world.get_node("Room/Ceiling") as MeshInstance3D
	if ceiling.material_override is StandardMaterial3D:
		var finish: = ceiling.material_override.duplicate() as StandardMaterial3D
		finish.roughness = 1.0
		finish.roughness_texture = null
		finish.metallic_specular = 0.08
		finish.normal_scale = 0.4
		ceiling.material_override = finish

	var surface: = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count: = 0
	var cast_count: = 0
	for footprint in FOOTPRINTS:
		var prop: = world.get_node_or_null(footprint[0]) as Node3D
		if prop == null:
			continue
		var nodes: Array[Node3D] = [prop]
		var bounds: AABB = world.call("_compute_visible_mesh_bounds_in_space", nodes, world)
		if not bounds.has_volume():
			continue
		var size: Vector2 = Vector2(bounds.size.x, bounds.size.z) * footprint[1] + Vector2(0.44, 0.48)
		var center: = bounds.get_center()
		_paint_footprint(surface, center, size, footprint[2])
		if not high_quality:



			var away: = Vector2(center.x - key.position.x, center.z - key.position.z).normalized()
			var reach: = minf(bounds.size.y * 0.75, 0.85)
			var extension: = Vector3(away.x, 0.0, away.y) * reach
			_paint_footprint(surface, center + extension, Vector2(size.x * 1.16, size.y * 1.08), float(footprint[2]) * 0.51)
			cast_count += 1
		count += 1
	if count == 0:
		return
	var shadows: = MeshInstance3D.new()
	shadows.name = "FurnitureContactShade"
	shadows.mesh = surface.commit()
	var shader: = Shader.new()
	shader.code = SHADE
	var m: = ShaderMaterial.new()
	m.shader = shader
	shadows.material_override = m
	shadows.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadows.set_meta("footprint_count", count)
	shadows.set_meta("projected_count", cast_count)
	add_child(shadows)

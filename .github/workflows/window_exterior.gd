extends Node3D

# Lightweight, real 3D suburban streetscape built beyond the bedroom window.
# The window frame, glass, wall opening and blind remain authored separately.
const ROAD_WIDTH: float = 5.8
const ROAD_DEPTH: float = 34.0
const ROAD_START: float = 0.8
const ROAD_CENTER_X: float = -7.5
const ROAD_CENTER_Z: float = 3.5
const TREE_SEED: int = 20261209
const GRASS_CULL_CELL_SIZE: float = 15.0
const GRASS_APERTURE_MARGIN: float = 0.12

var _grass_cells: Array[MultiMeshInstance3D] = []
var _grass_aperture := AABB()
var _grass_aperture_world_corners: PackedVector3Array = PackedVector3Array()
var _grass_visibility_initialized := false
var _grass_last_camera_pose := Transform3D.IDENTITY
var _grass_last_mirror_pose := Transform3D.IDENTITY
var _grass_last_viewport_size := Vector2.ZERO
var _grass_last_mirror_valid := false


func configure(
	aperture_width: float,
	aperture_height: float,
	opening_center_world: Vector3,
	outside_wall_face_x: float,
	ground_world_y: float,
	use_mobile_grass_batches: bool = false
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
	if use_mobile_grass_batches:
		var aperture_center := to_local(opening_center_world)
		var aperture_size := Vector3(
			aperture_width + GRASS_APERTURE_MARGIN * 2.0,
			aperture_height + GRASS_APERTURE_MARGIN * 2.0,
			0.16
		)
		_grass_aperture = AABB(aperture_center - aperture_size * 0.5, aperture_size)
		for index in range(8):
			_grass_aperture_world_corners.append(to_global(_grass_aperture.get_endpoint(index)))

	var ground_y := ground_world_y - opening_center_world.y
	_build_materials()
	_build_terrain_and_road(ground_y)
	_build_sidewalks(ground_y)
	_build_forest(ground_y, use_mobile_grass_batches)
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

	_road_material = _make_material(Color(0.095, 0.108, 0.125), 0.94, 0.01)
	_road_material.albedo_texture = asphalt_texture
	_road_material.roughness_texture = asphalt_texture
	_road_material.uv1_scale = Vector3(9.0, 9.0, 1.0)

	_grass_material = _make_material(Color(0.045, 0.072, 0.056), 1.0)
	_grass_material.albedo_texture = grass_texture
	_grass_material.uv1_scale = Vector3(5.0, 5.0, 1.0)
	_grass_blade_material = _make_material(Color(0.065, 0.108, 0.066), 0.98)
	_grass_blade_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_grass_blade_accent_material = _make_material(Color(0.095, 0.145, 0.085), 0.98)
	_grass_blade_accent_material.cull_mode = BaseMaterial3D.CULL_DISABLED

	_gravel_material = _make_material(Color(0.10, 0.112, 0.105), 0.99)

	_sidewalk_material = _make_material(Color(0.17, 0.18, 0.18), 0.98)
	_curb_material = _make_material(Color(0.22, 0.23, 0.22), 0.97)
	_fence_material = _make_material(Color(0.27, 0.22, 0.17), 0.96)
	_house_wall_material = _make_material(Color(0.22, 0.20, 0.17), 0.98)
	_house_wall_material.albedo_texture = siding_texture
	_house_wall_material.uv1_scale = Vector3(3.8, 3.8, 1.0)
	_house_wall_alt_material = _make_material(Color(0.16, 0.18, 0.19), 0.99)
	_house_wall_alt_material.albedo_texture = siding_texture
	_house_wall_alt_material.uv1_scale = Vector3(3.8, 3.8, 1.0)
	_roof_material = _make_material(Color(0.22, 0.115, 0.095), 0.92)
	_roof_material.albedo_texture = roof_texture
	_roof_material.uv1_scale = Vector3(6.0, 6.0, 1.0)
	_roof_alt_material = _make_material(Color(0.13, 0.18, 0.21), 0.94)
	_roof_alt_material.albedo_texture = roof_texture
	_roof_alt_material.uv1_scale = Vector3(6.0, 6.0, 1.0)
	_house_trim_material = _make_material(Color(0.32, 0.29, 0.23), 0.96)
	_house_door_material = _make_material(Color(0.22, 0.15, 0.105), 0.88)
	_window_frame_material = _make_material(Color(0.12, 0.105, 0.09), 0.72)
	_window_glass_material = _make_material(Color(0.12, 0.19, 0.25, 0.88), 0.24, 0.18)
	_window_glass_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_window_glow_material = _make_material(Color(0.92, 0.64, 0.31), 0.42)
	_window_glow_material.emission_enabled = true
	_window_glow_material.emission = Color(0.72, 0.34, 0.12)
	_window_glow_material.emission_energy_multiplier = 0.42
	_mailbox_material = _make_material(Color(0.20, 0.24, 0.25), 0.64, 0.35)
	# Night foliage keeps a restrained moonlit edge so the woodland reads through the window.
	# Keep foliage readable only where moonlight or street lamps reach it; remove the old self-lit green wash.
	_pine_material = _make_material(Color(0.085, 0.132, 0.078), 1.0)
	_pine_material.emission_enabled = true
	_pine_material.emission = Color(0.018, 0.030, 0.014)
	_pine_material.emission_energy_multiplier = 0.48
	_pine_light_material = _make_material(Color(0.135, 0.190, 0.105), 1.0)
	_pine_light_material.emission_enabled = true
	_pine_light_material.emission = Color(0.030, 0.045, 0.020)
	_pine_light_material.emission_energy_multiplier = 0.45
	_oak_material = _make_material(Color(0.105, 0.150, 0.085), 1.0)
	_oak_material.emission_enabled = true
	_oak_material.emission = Color(0.016, 0.025, 0.012)
	_oak_material.emission_energy_multiplier = 0.35
	_bark_material = _make_material(Color(0.095, 0.066, 0.043), 0.99)
	_rail_material = _make_material(Color(0.19, 0.23, 0.25), 0.58, 0.42)
	_lamp_metal_material = _make_material(Color(0.09, 0.105, 0.11), 0.55, 0.58)
	_lamp_glow_material = _make_material(Color(0.82, 0.62, 0.34), 0.35)
	_lamp_glow_material.emission_enabled = true
	_lamp_glow_material.emission = Color(1.0, 0.62, 0.28)
	_lamp_glow_material.emission_energy_multiplier = 0.92

	_moon_material = _make_material(Color(0.74, 0.81, 0.91), 0.82)
	_moon_material.emission_enabled = true
	_moon_material.emission = Color(0.34, 0.42, 0.58)
	_moon_material.emission_energy_multiplier = 0.52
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


func _make_leaf_cluster_mesh() -> ArrayMesh:
	# A compact foliage core with short leaves laid along its surface. Leaves
	# overlap like real foliage instead of radiating outward like needles.
	var cluster_mesh := ArrayMesh.new()
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()

	# The inner volume prevents visible holes between the small leaf blades.
	var core := SphereMesh.new()
	core.radius = 0.5
	core.height = 0.92
	core.radial_segments = 10
	core.rings = 6
	var core_arrays := core.get_mesh_arrays()
	var core_vertices: PackedVector3Array = core_arrays[Mesh.ARRAY_VERTEX]
	var core_normals: PackedVector3Array = core_arrays[Mesh.ARRAY_NORMAL]
	var core_indices: PackedInt32Array = core_arrays[Mesh.ARRAY_INDEX]
	var core_scale := Vector3(0.68, 0.56, 0.68)
	for vertex_index in range(core_vertices.size()):
		var core_vertex := core_vertices[vertex_index]
		vertices.append(Vector3(
			core_vertex.x * core_scale.x,
			core_vertex.y * core_scale.y,
			core_vertex.z * core_scale.z
		))
		var core_normal := core_normals[vertex_index]
		normals.append(Vector3(
			core_normal.x / core_scale.x,
			core_normal.y / core_scale.y,
			core_normal.z / core_scale.z
		).normalized())
	for core_index in core_indices:
		indices.append(core_index)

	var leaf_count := 72
	for leaf_index in range(leaf_count):
		# Evenly distribute small leaves over the crown surface.
		var vertical := 1.0 - 2.0 * (float(leaf_index) + 0.5) / float(leaf_count)
		var ring_radius := sqrt(maxf(0.0, 1.0 - vertical * vertical))
		var azimuth := float(leaf_index) * 2.399963229728653
		var outward := Vector3(
			cos(azimuth) * ring_radius,
			vertical,
			sin(azimuth) * ring_radius
		).normalized()

		# Leaf length follows the tangent of the crown rather than pointing away
		# from the tree. This is the main change that removes the "spiky" look.
		var reference_axis := Vector3.UP
		if absf(outward.dot(reference_axis)) > 0.92:
			reference_axis = Vector3.FORWARD
		var tangent := reference_axis.cross(outward).normalized()
		var vertical_tangent := outward.cross(tangent).normalized()
		var roll := sin(float(leaf_index) * 1.6180339) * 0.42
		var leaf_axis := (tangent * cos(roll) + vertical_tangent * sin(roll)).normalized()
		var side_axis := outward.cross(leaf_axis).normalized()
		var leaf_origin := Vector3(outward.x * 0.315, outward.y * 0.255, outward.z * 0.315)
		var leaf_length := 0.082 + float(leaf_index % 3) * 0.012
		var leaf_width := 0.78 + float(leaf_index % 5) * 0.045

		# Broad, softly pointed leaves have a narrow stem and rounded shoulders.
		var base_left := leaf_origin - side_axis * 0.012 * leaf_width
		var base_right := leaf_origin + side_axis * 0.012 * leaf_width
		var middle_center := leaf_origin + leaf_axis * leaf_length * 0.52
		var middle_left := middle_center - side_axis * 0.033 * leaf_width + outward * 0.004
		var middle_right := middle_center + side_axis * 0.033 * leaf_width + outward * 0.004
		var leaf_tip := leaf_origin + leaf_axis * leaf_length
		var leaf_triangles: Array = [
			[base_left, base_right, middle_right],
			[base_left, middle_right, middle_left],
			[middle_left, middle_right, leaf_tip]
		]
		for triangle_points in leaf_triangles:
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
	cluster_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return cluster_mesh

func _make_grass_tuft_mesh() -> ArrayMesh:
	# Seven curved, tapering blades make a soft clump instead of straight spikes.
	var grass_mesh := ArrayMesh.new()
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for blade_index in range(7):
		var angle := TAU * float(blade_index) / 7.0
		var blade_direction := Vector3(cos(angle), 0.0, sin(angle))
		var side_direction := Vector3(-blade_direction.z, 0.0, blade_direction.x)
		var blade_height := 0.22 + float(blade_index % 4) * 0.035
		var blade_width := 0.030 + float(blade_index % 3) * 0.006
		var bend_amount := 0.045 + float(blade_index % 3) * 0.018
		var left_foot := -side_direction * blade_width
		var right_foot := side_direction * blade_width
		var middle_center := blade_direction * bend_amount * 0.48 + Vector3.UP * blade_height * 0.56
		var middle_left := middle_center - side_direction * blade_width * 0.62
		var middle_right := middle_center + side_direction * blade_width * 0.62
		var blade_tip := blade_direction * bend_amount + Vector3.UP * blade_height
		var triangles: Array = [
			[left_foot, right_foot, middle_right],
			[left_foot, middle_right, middle_left],
			[middle_left, middle_right, blade_tip]
		]
		for triangle_points in triangles:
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
	material: Material,
	custom_bounds: AABB = AABB(),
	parent_node: Node3D = null
) -> MultiMeshInstance3D:
	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	multimesh.custom_aabb = custom_bounds if custom_bounds.has_volume() else AABB(
		Vector3(-28.0, -8.0, -2.0), Vector3(56.0, 20.0, 46.0)
	)
	instance.multimesh = multimesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if parent_node == null:
		add_child(instance)
	else:
		parent_node.add_child(instance)

	# Bulk-write the 3D transform buffer instead of calling set_instance_transform
	# for every element. Godot's headless Dummy renderer intentionally leaves the
	# per-instance setter/getter unimplemented; MultiMesh.buffer is supported by
	# both the real renderers and the Dummy backend used by CI.
	var transform_buffer := PackedFloat32Array()
	transform_buffer.resize(transforms.size() * 12)
	for index in range(transforms.size()):
		var instance_transform := transforms[index]
		var offset := index * 12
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

	return instance


func _add_grass_batches(
	node_name: String,
	mesh: Mesh,
	transforms: Array[Transform3D],
	material: Material,
	use_mobile_batches: bool
) -> void:
	if not use_mobile_batches:
		_add_multimesh(node_name, mesh, transforms, material)
		return

	# Godot culls a MultiMesh as one draw, not its instances individually.
	# Group the original grass transforms into moderate-size, shadow-free cells
	# so turns away from the window don't keep submitting the whole forest.
	var cells: Dictionary = {}
	for pose in transforms:
		var coord := Vector2i(
			floori(pose.origin.x / GRASS_CULL_CELL_SIZE),
			floori(pose.origin.z / GRASS_CULL_CELL_SIZE)
		)
		if not cells.has(coord):
			var new_cell: Array[Transform3D] = []
			cells[coord] = new_cell
		var cell: Array[Transform3D] = cells[coord]
		cell.append(pose)

	var group := Node3D.new()
	group.name = node_name
	add_child(group)
	var mesh_bounds := mesh.get_aabb()
	for coord: Vector2i in cells:
		var cell: Array[Transform3D] = cells[coord]
		var bounds: AABB = cell[0] * mesh_bounds
		for i in range(1, cell.size()):
			bounds = bounds.merge(cell[i] * mesh_bounds)
		var grass_cell := _add_multimesh(
			"Cell_%d_%d" % [coord.x, coord.y], mesh, cell, material,
			bounds.grow(0.02), group
		)
		_grass_cells.append(grass_cell)


func _grass_viewpoint(camera: Camera3D) -> Vector3:
	if camera == null:
		return Vector3.INF
	var local_eye := to_local(camera.global_position)
	# Keep a conservative fallback at the window and for any outside camera.
	# Their near clip plane can cut the aperture without hiding the exterior.
	if local_eye.z >= _grass_aperture.position.z - maxf(camera.near * 2.0, 0.18):
		return local_eye
	for plane in camera.get_frustum():
		var outside := true
		for corner in _grass_aperture_world_corners:
			if plane.distance_to(corner) <= 0.0:
				outside = false
				break
		if outside:
			return Vector3.INF
	return local_eye


func _grass_cell_visible_through_window(bounds: AABB, eye: Vector3) -> bool:
	if not eye.is_finite():
		return false
	# Project the complete cell bounds onto the aperture plane. Projected
	# extrema lie at the near/far depths, and either depth can be the widest
	# depending on which side of the viewpoint the cell is on.
	var aperture_z := _grass_aperture.get_center().z
	if eye.z >= _grass_aperture.position.z - 0.18 or bounds.position.z <= aperture_z:
		return true
	var near_factor := (aperture_z - eye.z) / (bounds.position.z - eye.z)
	var far_factor := (aperture_z - eye.z) / (bounds.end.z - eye.z)
	var from_x := bounds.position.x - eye.x
	var to_x := bounds.end.x - eye.x
	var min_x := eye.x + minf(from_x * near_factor, from_x * far_factor)
	var max_x := eye.x + maxf(to_x * near_factor, to_x * far_factor)
	if max_x < _grass_aperture.position.x or min_x > _grass_aperture.end.x:
		return false
	var from_y := bounds.position.y - eye.y
	var to_y := bounds.end.y - eye.y
	var min_y := eye.y + minf(from_y * near_factor, from_y * far_factor)
	var max_y := eye.y + maxf(to_y * near_factor, to_y * far_factor)
	return max_y >= _grass_aperture.position.y and min_y <= _grass_aperture.end.y


func update_mobile_grass_visibility(camera: Camera3D, mirror_camera: Camera3D = null) -> void:
	if _grass_cells.is_empty() or camera == null:
		return
	var main_pose := camera.global_transform
	var has_mirror := mirror_camera != null
	var mirror_pose := mirror_camera.global_transform if has_mirror else Transform3D.IDENTITY
	var viewport_size := camera.get_viewport().get_visible_rect().size
	if (
		_grass_visibility_initialized
		and viewport_size == _grass_last_viewport_size
		and has_mirror == _grass_last_mirror_valid
		and main_pose.is_equal_approx(_grass_last_camera_pose)
		and mirror_pose.is_equal_approx(_grass_last_mirror_pose)
	):
		return
	_grass_visibility_initialized = true
	_grass_last_camera_pose = main_pose
	_grass_last_mirror_pose = mirror_pose
	_grass_last_viewport_size = viewport_size
	_grass_last_mirror_valid = has_mirror
	var direct_eye := _grass_viewpoint(camera)
	var reflected_eye := _grass_viewpoint(mirror_camera)
	for cell in _grass_cells:
		var bounds := cell.multimesh.custom_aabb
		cell.visible = (
			_grass_cell_visible_through_window(bounds, direct_eye)
			or _grass_cell_visible_through_window(bounds, reflected_eye)
		)


func _build_terrain_and_road(ground_y: float) -> void:
	# Keep a broad forest floor, then place the country road to the right side
	# of the view at a clear distance from the house.
	# Local +Z points away from the bedroom (world -X). Keep the full
	# forest floor outside the wall: with a 54 m depth its near edge must
	# remain at least 0.5 m beyond the exterior root, not cross back into the room.
	_add_box(
		"ForestGround",
		Vector3(58.0, 0.22, 54.0),
		Vector3(0.0, ground_y - 0.14, 27.5),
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


func _build_forest(ground_y: float, use_mobile_grass_batches: bool) -> void:
	# Layered roadside woodland with visible gaps between individual crowns.
	var rng := RandomNumberGenerator.new()
	rng.seed = TREE_SEED + 81
	var shelter_x := -10.8
	var shelter_z := ROAD_CENTER_Z + ROAD_WIDTH * 0.5 + 1.55
	var trunk_transforms: Array[Transform3D] = []
	var branch_transforms: Array[Transform3D] = []
	var pine_lower_transforms: Array[Transform3D] = []
	var pine_middle_transforms: Array[Transform3D] = []
	var pine_upper_transforms: Array[Transform3D] = []
	var broadleaf_transforms: Array[Transform3D] = []
	var broadleaf_highlight_transforms: Array[Transform3D] = []
	var tree_positions: Array[Vector2] = []

	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.065
	trunk_mesh.bottom_radius = 0.12
	trunk_mesh.height = 1.0
	trunk_mesh.radial_segments = 9
	var branch_mesh := CylinderMesh.new()
	branch_mesh.top_radius = 0.024
	branch_mesh.bottom_radius = 0.055
	branch_mesh.height = 1.0
	branch_mesh.radial_segments = 7
	var pine_mesh := CylinderMesh.new()
	pine_mesh.top_radius = 0.0
	pine_mesh.bottom_radius = 0.5
	pine_mesh.height = 1.0
	pine_mesh.radial_segments = 8
	var leaf_cluster_mesh := _make_leaf_cluster_mesh()

	var tree_count := 0
	var tree_attempts := 0
	while tree_count < 130 and tree_attempts < 18000:
		tree_attempts += 1
		var tree_x := rng.randf_range(-27.0, 27.0)
		if rng.randf() < 0.78:
			tree_x = rng.randf_range(-14.5, 14.5)
		var depth_roll := rng.randf()
		var tree_z := 0.0
		if depth_roll < 0.28:
			tree_z = rng.randf_range(8.0, 15.5)
		elif depth_roll < 0.72:
			tree_z = rng.randf_range(13.0, 27.5)
		else:
			tree_z = rng.randf_range(24.0, 41.0)
		if absf(tree_x - shelter_x) < 4.2 and absf(tree_z - shelter_z) < 3.3:
			continue
		if tree_z < 20.0 and absf(tree_x) < 2.8 and rng.randf() < 0.68:
			var frame_side := -1.0 if rng.randf() < 0.5 else 1.0
			tree_x = frame_side * rng.randf_range(3.2, 5.8)

		var candidate_position := Vector2(tree_x, tree_z)
		var overlaps_trunk := false
		for placed_position in tree_positions:
			if candidate_position.distance_to(placed_position) < 2.05:
				overlaps_trunk = true
				break
		if overlaps_trunk:
			continue
		tree_positions.append(candidate_position)

		var is_near_tree := tree_z < 16.0
		var tree_height := rng.randf_range(4.9, 6.7) if is_near_tree else rng.randf_range(5.8, 8.4)
		var trunk_height := tree_height * rng.randf_range(0.39, 0.46)
		var trunk_thickness := rng.randf_range(0.92, 1.42)
		trunk_transforms.append(_scaled_transform(
			Vector3(tree_x, ground_y + trunk_height * 0.5, tree_z),
			Vector3(trunk_thickness, trunk_height, trunk_thickness)
		))

		# Two angled limbs visibly connect the crown to the trunk.
		for branch_index in range(3):
			var branch_angle := rng.randf_range(0.0, TAU)
			var branch_direction := Vector3(
				cos(branch_angle) * 0.58, 0.82, sin(branch_angle) * 0.58
			).normalized()
			var branch_length := tree_height * rng.randf_range(0.18, 0.25)
			var branch_start := Vector3(tree_x, ground_y + trunk_height * rng.randf_range(0.64, 0.82), tree_z)
			var branch_center := branch_start + branch_direction * branch_length * 0.5
			var branch_x := branch_direction.cross(Vector3.UP).normalized()
			var branch_z := branch_x.cross(branch_direction).normalized()
			var branch_basis := Basis(branch_x, branch_direction, branch_z)
			branch_transforms.append(Transform3D(
				branch_basis.scaled(Vector3(1.0, branch_length, 1.0)), branch_center
			))

		if tree_count % 3 == 0:
			# Conifers have three distinct, softer tiers instead of a single giant cone.
			pine_lower_transforms.append(_scaled_transform(
					Vector3(tree_x, ground_y + trunk_height + tree_height * 0.17, tree_z),
				Vector3(tree_height * 0.42, tree_height * 0.34, tree_height * 0.42)
			))
			pine_middle_transforms.append(_scaled_transform(
				Vector3(tree_x, ground_y + trunk_height + tree_height * 0.39, tree_z),
				Vector3(tree_height * 0.32, tree_height * 0.34, tree_height * 0.32)
			))
			pine_upper_transforms.append(_scaled_transform(
				Vector3(tree_x, ground_y + trunk_height + tree_height * 0.62, tree_z),
				Vector3(tree_height * 0.23, tree_height * 0.32, tree_height * 0.23)
			))
		else:
			# Broadleaf crowns use multiple leaf masses with a smaller moonlit clump.
			var crown_center := Vector3(
				tree_x, ground_y + trunk_height + tree_height * 0.11, tree_z
			)
			var crown_scale := Vector3(
				tree_height * 0.49, tree_height * 0.43, tree_height * 0.49
			)
			var crown_basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(crown_scale)
			broadleaf_transforms.append(Transform3D(crown_basis, crown_center))
			if tree_count % 2 == 0:
				# Small color variation sits inside the crown, not as a second
				# floating tuft above it.
				var accent_angle := rng.randf_range(0.0, TAU)
				var accent_offset := Vector3(
					cos(accent_angle) * tree_height * 0.055,
					tree_height * 0.045,
					sin(accent_angle) * tree_height * 0.055
				)
				var accent_scale := crown_scale * Vector3(0.43, 0.46, 0.43)
				var accent_basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(accent_scale)
				broadleaf_highlight_transforms.append(Transform3D(
					accent_basis, crown_center + accent_offset
				))
		tree_count += 1

	# Tree trunks, connector branches and the lower canopy layers cast shadows from the nearest lamp.
	var tree_trunks := _add_multimesh("ForestTreeTrunks", trunk_mesh, trunk_transforms, _bark_material)
	tree_trunks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var tree_branches := _add_multimesh("ForestTreeBranches", branch_mesh, branch_transforms, _bark_material)
	tree_branches.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if OS.has_feature("web") or OS.has_feature("mobile") else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var pine_lower := _add_multimesh("ForestPineCanopyLower", pine_mesh, pine_lower_transforms, _pine_material)
	pine_lower.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var pine_middle := _add_multimesh("ForestPineCanopyMiddle", pine_mesh, pine_middle_transforms, _pine_light_material)
	pine_middle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if OS.has_feature("web") or OS.has_feature("mobile") else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var pine_upper := _add_multimesh("ForestPineCanopyUpper", pine_mesh, pine_upper_transforms, _oak_material)
	pine_upper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if OS.has_feature("web") or OS.has_feature("mobile") else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var broadleaf_canopies := _add_multimesh("ForestBroadleafCanopies", leaf_cluster_mesh, broadleaf_transforms, _pine_material)
	broadleaf_canopies.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_add_multimesh("ForestBroadleafLeafHighlights", leaf_cluster_mesh, broadleaf_highlight_transforms, _pine_light_material)
	if tree_count < 120:
		push_error("Forest placement failed to create the required tree line (%d / 130)." % tree_count)

	# Underbrush consists of separate, irregular foliage clumps rather than spheres.
	var shrub_dark_transforms: Array[Transform3D] = []
	var shrub_light_transforms: Array[Transform3D] = []
	var shrub_count := 0
	var shrub_attempts := 0
	while shrub_count < 260 and shrub_attempts < 10000:
		shrub_attempts += 1
		var shrub_x := rng.randf_range(-27.2, 27.2)
		if rng.randf() < 0.78:
			shrub_x = rng.randf_range(-14.0, 14.0)
		var shrub_z := rng.randf_range(8.0, 42.0)
		if absf(shrub_x - shelter_x) < 3.8 and absf(shrub_z - shelter_z) < 3.1:
			continue
		var shrub_size := rng.randf_range(0.48, 0.92)
		var shrub_scale := Vector3(shrub_size * 1.18, shrub_size * 0.88, shrub_size * 1.16)
		var shrub_basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(shrub_scale)
		var shrub_transform := Transform3D(
			shrub_basis, Vector3(shrub_x, ground_y + shrub_size * 0.20, shrub_z)
		)
		if shrub_count % 5 == 0:
			shrub_light_transforms.append(shrub_transform)
		else:
			shrub_dark_transforms.append(shrub_transform)
		shrub_count += 1
	_add_multimesh("ForestUnderbrushDark", leaf_cluster_mesh, shrub_dark_transforms, _pine_material)
	_add_multimesh("ForestUnderbrushLight", leaf_cluster_mesh, shrub_light_transforms, _pine_light_material)
	if shrub_count < 240:
		push_error("Forest roadside underbrush placement was incomplete (%d / 260)." % shrub_count)

	# The understory is smaller and deliberately patchy, leaving gaps between plants.
	var understory_dark_transforms: Array[Transform3D] = []
	var understory_light_transforms: Array[Transform3D] = []
	var understory_count := 0
	var understory_attempts := 0
	while understory_count < 145 and understory_attempts < 7000:
		understory_attempts += 1
		var understory_x := rng.randf_range(-22.0, 22.0)
		if rng.randf() < 0.76:
			understory_x = rng.randf_range(-12.5, 12.5)
		var understory_z := rng.randf_range(9.0, 25.0)
		if absf(understory_x - shelter_x) < 4.2 and absf(understory_z - shelter_z) < 3.3:
			continue
		var understory_size := rng.randf_range(0.72, 1.10)
		var understory_scale := Vector3(understory_size * 1.12, understory_size * 0.92, understory_size * 1.12)
		var understory_basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(understory_scale)
		var understory_transform := Transform3D(
			understory_basis,
			Vector3(understory_x, ground_y + understory_size * 0.28, understory_z)
		)
		if understory_count % 4 == 0:
			understory_light_transforms.append(understory_transform)
		else:
			understory_dark_transforms.append(understory_transform)
		understory_count += 1
	_add_multimesh("ForestWindowUnderstoryDark", leaf_cluster_mesh, understory_dark_transforms, _pine_material)
	_add_multimesh("ForestWindowUnderstoryLight", leaf_cluster_mesh, understory_light_transforms, _pine_light_material)
	if understory_count < 130:
		push_error("Window-height forest understory placement was incomplete (%d / 145)." % understory_count)

	# Curved grass ribbons create natural, softly bent tufts with more space between them.
	var grass_mesh := _make_grass_tuft_mesh()
	var grass_dark: Array[Transform3D] = []
	var grass_light: Array[Transform3D] = []
	for index in range(10500):
		var grass_x := rng.randf_range(-27.0, 27.0)
		if rng.randf() < 0.76:
			grass_x = rng.randf_range(-21.0, 21.0)
		var grass_z := rng.randf_range(8.0, 42.5)
		if absf(grass_x - ROAD_CENTER_X) < 14.45 and absf(grass_z - ROAD_CENTER_Z) < 4.0:
			continue
		if absf(grass_x - shelter_x) < 2.15 and absf(grass_z - shelter_z) < 1.7:
			continue
		var width_scale := rng.randf_range(0.88, 1.42)
		var height_scale := rng.randf_range(0.82, 1.42)
		var yaw := rng.randf_range(0.0, TAU)
		var grass_basis := Basis(Vector3.UP, yaw).scaled(Vector3(width_scale, height_scale, width_scale))
		var grass_transform := Transform3D(grass_basis, Vector3(grass_x, ground_y + 0.012, grass_z))
		if index % 5 == 0:
			grass_light.append(grass_transform)
		else:
			grass_dark.append(grass_transform)
	_add_grass_batches("ForestGrassTuftsDeep", grass_mesh, grass_dark, _grass_blade_material, use_mobile_grass_batches)
	_add_grass_batches("ForestGrassTuftsFresh", grass_mesh, grass_light, _grass_blade_accent_material, use_mobile_grass_batches)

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
		lamp_light.light_color = Color(1.0, 0.70, 0.43)
		lamp_light.light_energy = 0.38 if index == 1 else 0.24
		lamp_light.omni_range = 5.6 if index == 1 else 4.5
		# One nearby lamp gives the woodland a readable pool of warm light and real cast shadows.
		lamp_light.shadow_enabled = index == 1
		lamp_light.shadow_bias = 0.075
		lamp_light.shadow_normal_bias = 1.0
		lamp_light.light_specular = 0.16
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
	sky_material.emission_energy_multiplier = 0.30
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
	# Put the disc in the upper gap between crowns, not behind the
	# middle of the forest canopy when viewed from the bedroom.
	var moon := _add_mesh(
		"MoonSphere3D",
		moon_mesh,
		Vector3(-5.6, ground_y + 7.25, 29.5),
		_moon_material
	)
	moon.scale = Vector3.ONE * clampf(aperture_height / 1.8, 0.85, 1.15)

	var star_material := _make_material(Color(0.47, 0.56, 0.72), 1.0)
	star_material.emission_enabled = true
	star_material.emission = Color(0.32, 0.43, 0.67)
	star_material.emission_energy_multiplier = 0.24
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

	var mist_material := _make_material(Color(0.10, 0.13, 0.18, 0.08), 1.0)
	mist_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mist_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add_box(
		"DistantForestNightMist",
		Vector3(28.0, 0.46, 0.025),
		Vector3(0.0, ground_y + 0.82, 19.5),
		mist_material
	)

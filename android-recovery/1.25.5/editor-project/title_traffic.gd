extends Node3D



signal pass_started(direction: int, duration: float)
signal pass_ended()

const ROAD_END: = 30.0
const LANE: = 1.65
const TIRE_RADIUS: = 0.318
const PAINT: = Color("#6a7778")
const LOWER: = Color("#454c4d")
const RUBBER: = Color("#101418")
const TRIM: = Color("#242a2d")
const GLASS: = Color("#1a2732")
const CHROME: = Color("#9ba3a2")

var _rng: = RandomNumberGenerator.new()
var _enabled: = true
var _passing: = false
var _wait: = 0.0
var _direction: = 1
var _progress: = 0.0
var _speed: = 8.0
var _sedan: = Node3D.new()
var _wheels: Array[MeshInstance3D] = []

func _ready() -> void :
	_rng.randomize()
	_sedan.name = "Sedan"
	_sedan.hide()
	add_child(_sedan)
	_build_car()
	visibility_changed.connect(_visibility)
	_visibility()

func set_active(enabled: bool) -> void :
	if _enabled == enabled:
		return
	_enabled = enabled
	if is_node_ready():
		_visibility()

func _visibility() -> void :
	var live: = _enabled and is_visible_in_tree()
	set_process(live)
	if _passing:
		_end_pass()
	_wait = _rng.randf_range(8.0, 13.0) if live else 0.0

func _process(delta: float) -> void :
	advance(delta)

func advance(delta: float) -> void :
	if delta <= 0.0 or not _enabled or not is_visible_in_tree():
		return
	if not _passing:
		_wait -= delta
		if _wait > 0.0:
			return
		delta = - _wait
		_start(0.0, 1 if _rng.randf() < 0.5 else -1, _rng.randf_range(7.0, 9.0))
	_progress += delta * _speed / (ROAD_END * 2.0)
	if _progress >= 1.0:
		_end_pass()
	else:
		_place_car()


func preview_pass(progress: float = 0.0, direction: int = 1) -> void :
	if not _enabled or not is_visible_in_tree():
		return
	if _passing:
		_end_pass()
	_start(clampf(progress, 0.0, 1.0), -1 if direction < 0 else 1, 8.0)

func get_state() -> Dictionary:
	return {"active": _enabled and is_visible_in_tree(), "passing": _passing, 
		"progress": _progress, "direction": _direction, "x": _sedan.position.x, 
		"z": _sedan.position.z, "speed": _speed, "wait": _wait}

func _start(progress: float, direction: int, speed: float) -> void :
	_direction = direction
	_progress = progress
	_speed = speed
	_wait = 0.0
	_passing = true
	_sedan.rotation.y = 0.0 if direction > 0 else PI
	_place_car()
	_sedan.show()
	pass_started.emit(direction, ROAD_END * 2.0 / speed)

func _place_car() -> void :
	var distance: = _progress * ROAD_END * 2.0
	_sedan.position = Vector3((distance - ROAD_END) * _direction, 0.0, LANE * _direction)
	for wheel in _wheels:

		wheel.rotation.z = - signf(wheel.position.z) * distance / TIRE_RADIUS

func _end_pass() -> void :
	_passing = false
	_sedan.hide()
	_progress = 0.0
	_wait = _rng.randf_range(22.0, 36.0)
	pass_ended.emit()



func _build_car() -> void :
	var shell: = Coachwork.new()
	_build_shell(shell)
	_mount("Saloon", shell.finish())
	var wheel_mesh: = _build_wheel()
	for side in [-1.0, 1.0]:
		for x in [-1.32, 1.3]:
			var wheel: = _mount("Wheel%d" % _wheels.size(), wheel_mesh)
			wheel.position = Vector3(x, TIRE_RADIUS, side * 0.797)
			if side < 0:
				wheel.rotation.y = PI
			_wheels.append(wheel)
	var lights: = Coachwork.new()
	for side in [-1.0, 1.0]:
		lights.box(Vector3(2.111, 0.648, side * 0.543), Vector3(0.055, 0.126, 0.358), Color("#f6e5be"))
		lights.box(Vector3(2.084, 0.638, side * 0.753), Vector3(0.09, 0.102, 0.072), Color("#cd8243"))
		lights.box(Vector3(2.106, 0.65, side * 0.787), Vector3(0.061, 0.093, 0.008), Color("#edd4a3"))
		lights.box(Vector3(2.142, 0.664, side * 0.53), Vector3(0.009, 0.066, 0.14), Color("#fff9e8"))
		lights.box(Vector3(-2.09, 0.705, side * 0.554), Vector3(0.056, 0.119, 0.394), Color("#a4201c"))
		lights.box(Vector3(-2.056, 0.713, side * 0.786), Vector3(0.153, 0.099, 0.047), Color("#8a1711"))
		lights.box(Vector3(-2.12, 0.705, side * 0.625), Vector3(0.012, 0.065, 0.17), Color("#ed3c27"))
	_mount("RunningLamps", lights.finish(true))
	_build_road_spill()

func _mount(label: String, surface: Mesh) -> MeshInstance3D:
	var slot: = MeshInstance3D.new()
	slot.name = label
	slot.mesh = surface
	slot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sedan.add_child(slot)
	return slot

func _build_shell(g: Coachwork) -> void :

	var stations: = [
		Vector3(-2.095, 0.803, 0.782), Vector3(-1.93, 0.878, 0.834), 
		Vector3(-1.51, 0.902, 0.85), Vector3(-0.72, 0.894, 0.85), 
		Vector3(0.947, 0.852, 0.85), Vector3(1.63, 0.809, 0.84), 
		Vector3(1.983, 0.768, 0.805), Vector3(2.112, 0.728, 0.766)]
	var previous: Array[Vector3] = []
	for v: Vector3 in stations:
		var section: Array[Vector3] = []
		for s in [-1, 1]:
			section.append_array([Vector3(v.x, 0.19, s * (v.z - 0.09)), 
				Vector3(v.x, 0.3, s * (v.z - 0.018)), 
				Vector3(v.x, 0.49, s * v.z), 
				Vector3(v.x, v.y - 0.074, s * (v.z - 0.012)), 
				Vector3(v.x, v.y - 0.016, s * (v.z - 0.058)), 
				Vector3(v.x, v.y, s * (v.z - 0.115))])
		if not previous.is_empty():
			for offset in [0, 6]:
				var outside: = Vector3.BACK if offset else Vector3.FORWARD
				for j in range(5):
					var k: int = j + offset
					g.quad(previous[k], section[k], section[k + 1], previous[k + 1], 
						[TRIM, LOWER, PAINT, Color("#788485"), PAINT][j], outside)
			g.quad(previous[5], section[5], section[11], previous[11], PAINT, Vector3.UP)
			g.quad(previous[0], section[0], section[6], previous[6], RUBBER, Vector3.DOWN)
		if v == stations.front() or v == stations.back():
			for k in range(5):
				g.quad(section[k], section[k + 6], section[k + 7], section[k + 1], 
					LOWER if k < 2 else PAINT, Vector3.RIGHT * signf(v.x))
		previous = section

	var cabin: = [Vector3(-1.52, 0.894, 0.742), Vector3(-0.893, 1.344, 0.641), 
		Vector3(-0.678, 1.41, 0.639), Vector3(-0.152, 1.431, 0.629), 
		Vector3(0.316, 1.394, 0.632), Vector3(0.442, 1.341, 0.639), 
		Vector3(1.098, 0.846, 0.749)]
	for i in range(cabin.size() - 1):
		var a: Vector3 = cabin[i]
		var b: Vector3 = cabin[i + 1]
		var glass: = i == 0 or i == 5
		var mirror: = Vector3(1, 1, -1)
		g.quad(a, b, b * mirror, a * mirror, GLASS if glass else PAINT, Vector3.UP)
		for s in [-1, 1]:
			var side: = Vector3(1, 1, s)
			var inner: = Vector3(1, 1, s * 0.947)
			if glass:
				g.quad(a * side, b * side, b * inner + Vector3.UP * 0.004, a * inner + Vector3.UP * 0.004, PAINT, Vector3.UP)
			g.quad(a * side, b * side, Vector3(b.x, 0.806, s * 0.774), 
				Vector3(a.x, 0.806, s * 0.774), PAINT, Vector3.BACK * s)
	for s in [-1, 1]:
		var normal: Vector3 = Vector3.BACK * s
		g.quad(Vector3(-1.317, 0.943, 0.763 * s), Vector3( - 0.832, 1.301, 0.674 * s), 
			Vector3( - 0.218, 1.337, 0.657 * s), Vector3( - 0.219, 0.926, 0.759 * s), GLASS, normal)
		g.quad(Vector3( - 0.151, 0.924, 0.759 * s), Vector3( - 0.147, 1.337, 0.657 * s), 
			Vector3(0.352, 1.312, 0.671 * s), Vector3(0.971, 0.899, 0.765 * s), GLASS, normal)
		g.quad(Vector3(-1.295, 0.958, 0.767 * s), Vector3( - 0.818, 1.292, 0.679 * s), 
			Vector3( - 0.703, 1.295, 0.679 * s), Vector3(-1.11, 0.956, 0.769 * s), Color("#293944"), normal)
		g.quad(Vector3(0.503, 1.193, 0.706 * s), Vector3(0.345, 1.307, 0.678 * s), 
			Vector3(0.135, 1.321, 0.673 * s), Vector3(0.948, 0.905, 0.768 * s), Color("#263640"), normal)
		g.box(Vector3( - 0.071, 0.466, s * 0.847), Vector3(1.84, 0.049, 0.022), TRIM)

		g.box(Vector3( - 0.06, 0.269, s * 0.828), Vector3(1.819, 0.054, 0.017), Color("#555349"))
		for k in range(12):
			var x0: = - 0.93 + 0.15 * k
			var x1: = x0 + 0.15
			var y0: = 0.313 + 0.017 * cos(5.17 * k) + 0.009 * sin(1.53 * k)
			var y1: = 0.313 + 0.017 * cos(5.17 * (k + 1)) + 0.009 * sin(1.53 * (k + 1))
			g.quad(Vector3(x0, 0.286, s * 0.835), Vector3(x1, 0.286, s * 0.835), 
				Vector3(x1, y1, s * 0.838), Vector3(x0, y0, s * 0.838), Color("#504f47"), normal)
		g.tri(Vector3( - 0.859, 0.404, s * 0.847), Vector3( - 0.586, 0.41, s * 0.847), 
			Vector3( - 0.756, 0.397, s * 0.847), Color("#7f7c70"), normal)
		g.box(Vector3( - 0.189, 0.662, s * 0.841), Vector3(0.014, 0.379, 0.02), LOWER)
		for x in [ - 0.841, - 0.046]:
			g.box(Vector3(x, 0.763, s * 0.849), Vector3(0.143, 0.032, 0.025), CHROME)
		g.box(Vector3(0.826, 0.94, s * 0.827), Vector3(0.061, 0.045, 0.157), TRIM)
		g.box(Vector3(0.809, 0.992, s * 0.925), Vector3(0.125, 0.091, 0.173), LOWER)
		for x in [-1.32, 1.3]:

			for i in range(12):
				var p: = Vector3(cos(PI * i / 12.0), sin(PI * i / 12.0), 0.0)
				var q: = Vector3(cos(PI * (i + 1) / 12.0), sin(PI * (i + 1) / 12.0), 0.0)
				var hub: = Vector3(x, TIRE_RADIUS, s * 0.853)
				g.quad(hub + p * 0.352, hub + q * 0.352, hub + q * 0.374, hub + p * 0.374, LOWER, normal)
				g.tri(hub, hub + p * 0.352, hub + q * 0.352, RUBBER, normal)
			g.box(Vector3(x, 0.255, 0.852 * s), Vector3(0.689, 0.129, 0.012), RUBBER)
	g.box(Vector3(2.109, 0.437, 0), Vector3(0.151, 0.117, 1.589), TRIM)
	g.box(Vector3(2.121, 0.625, 0), Vector3(0.02, 0.132, 0.681), RUBBER)
	g.box(Vector3(2.133, 0.689, 0), Vector3(0.024, 0.014, 0.681), CHROME)
	g.box(Vector3(2.16, 0.455, 0), Vector3(0.061, 0.117, 0.428), Color("#aeaa91"))
	g.box(Vector3(-2.088, 0.427, 0), Vector3(0.161, 0.119, 1.612), TRIM)
	g.box(Vector3(-2.101, 0.627, 0), Vector3(0.022, 0.139, 0.417), Color("#8e8e80"))

func _build_wheel() -> ArrayMesh:
	var g: = Coachwork.new()
	var profile: = [Vector2(0.282, - 0.092), Vector2(TIRE_RADIUS, - 0.06), 
		Vector2(TIRE_RADIUS, 0.051), Vector2(0.285, 0.086), Vector2(0.192, 0.091), 
		Vector2(0.178, 0.096), Vector2(0.163, 0.085), Vector2(0.068, 0.095), Vector2(0.0, 0.1)]
	for i in range(20):
		var a: = Vector3(cos(TAU * i / 20), sin(TAU * i / 20), 0.0)
		var b: = Vector3(cos(TAU * (i + 1) / 20), sin(TAU * (i + 1) / 20), 0.0)
		for j in range(profile.size() - 1):
			var p: Vector2 = profile[j]
			var q: Vector2 = profile[j + 1]
			var c: = RUBBER
			if j == 4 or j == 5:
				c = CHROME
			elif j >= 6:
				c = TRIM if j == 6 and i % 2 == 1 else Color("#727b7d")
			var outer: = a * p.x + Vector3.BACK * p.y
			var next: = b * p.x + Vector3.BACK * p.y
			var inner: = a * q.x + Vector3.BACK * q.y
			var normal: = a + b if j < 3 else Vector3.BACK
			if q.x > 0:
				g.quad(outer, next, b * q.x + Vector3.BACK * q.y, inner, c, normal)
			else:
				g.tri(outer, next, inner, c, normal)
	return g.finish()

func _build_road_spill() -> void :
	var road: = PlaneMesh.new()
	road.size = Vector2(15.0, 4.5)
	var shader: = Shader.new()
	shader.code = "\nshader_type spatial;\nrender_mode unshaded, depth_draw_never, cull_disabled, fog_disabled;\nvoid fragment(){\n\tvec2 p = (UV - vec2(0.30, 0.5)) * vec2(15.0, 4.5);\n\tfloat shadow = 0.74 * (1.0 - smoothstep(0.66,1.05,length(p/vec2(2.54,1.21))));\n\tfloat d = max(p.x-2.1,0.);\n\tfloat w = .22 + .165*d;\n\tfloat cone = smoothstep(0.0,1.6,d)*(1.-smoothstep(1.8,8.25,d));\n\tfloat r = (abs(p.y)-.54)/w;\n\tfloat beam = exp(-r*r) * cone * .215 * (1.-smoothstep(1.48,2.18,abs(p.y)));\n\tfloat tail = exp(-4.5*abs(p.x+2.18) - 12.0*abs(abs(p.y)-.60)) * .18;\n\tfloat sum = shadow+beam+tail;\n\tALBEDO = (vec3(.68,.576,.431)*beam + vec3(.57,.026,.012)*tail) / max(sum,.0001);\n\tALPHA = sum;\n}\n"
















	var material: = ShaderMaterial.new()
	material.shader = shader
	road.material = material
	_mount("SoftRoadLight", road).position = Vector3(3.0, 0.016, 0.0)



class Coachwork:
	var tool: = SurfaceTool.new()

	func _init() -> void :
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)

	func tri(a: Vector3, b: Vector3, c: Vector3, tint: Color, outside: Vector3) -> void :
		var n: = (c - a).cross(b - a)
		if n.length_squared() < 1e-11:
			return
		var reverse: = n.dot(outside) < 0.0
		tool.set_normal(n.normalized() * (-1 if reverse else 1))
		tool.set_color(tint)
		tool.add_vertex(a)
		tool.add_vertex(c if reverse else b)
		tool.add_vertex(b if reverse else c)

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color, outside: Vector3) -> void :
		tri(a, b, c, tint, outside)
		tri(c, d, a, tint, outside)

	func box(center: Vector3, dimensions: Vector3, tint: Color) -> void :
		var half: = dimensions * 0.5
		for axes in [[Vector3.RIGHT, Vector3.UP, Vector3.BACK], 
					[Vector3.UP, Vector3.BACK, Vector3.RIGHT], 
					[Vector3.BACK, Vector3.RIGHT, Vector3.UP]]:
			var across: Vector3 = axes[1] * half
			var along: Vector3 = axes[2] * half
			for s in [-1, 1]:
				var normal: Vector3 = axes[0] * s
				var p: = center + normal * half
				quad(p - across - along, p + across - along, p + across + along, p - across + along, tint, normal)

	func finish(unlit: = false) -> ArrayMesh:
		var material: = StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.roughness = 0.55
		material.metallic = 0.08
		if unlit:
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tool.set_material(material)
		tool.index()
		return tool.commit()

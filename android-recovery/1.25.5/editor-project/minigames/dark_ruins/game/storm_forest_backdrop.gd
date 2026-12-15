extends "res://minigames/dark_ruins/game/windwood_art.gd"


var storm_wind: ShaderMaterial

func setup(d: Dictionary) -> void :
	super.setup(d)
	pollen.hide()
	storm_wind = ShaderMaterial.new()
	storm_wind.shader = Shader.new()


	storm_wind.shader.code = "\nshader_type spatial;\nrender_mode unshaded, cull_disabled, shadows_disabled;\nuniform float storm_clock=0.;\nvoid vertex(){\n\tfloat y=VERTEX.y;\n\tfloat wind=storm_clock*2.56+VERTEX.x*.55;\n\tfloat bend=smoothstep(-1.72,3.65,y);\n\tfloat pulse=.35+.34*sin(wind)+.19*sin(1.73*wind+.81)+.12*sin(storm_clock*6.1+VERTEX.x);\n\tVERTEX.x-=bend*(.28)*pulse;\n\tVERTEX.y-=.042*bend*pulse;\n}\nvoid fragment(){\n\tALBEDO=OUTPUT_IS_SRGB?COLOR.rgb:pow(COLOR.rgb,vec3(2.2));\n}\n"















	for layer in [1, 2, 3]:
		for node: MeshInstance3D in planes[layer].draw:
			node.material_override = storm_wind
			node.extra_cull_margin = 0.36

func _make_sky() -> void :
	super._make_sky()
	sky_mat.shader.code = "\nshader_type spatial;\nrender_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;\nuniform float drift=0.;\nuniform float canopy=0.;\nuniform float storm_clock=0.;\nvoid fragment(){\n\tvec2 p=UV;\n\tfloat x=p.x*8.+drift+storm_clock*.045;\n\tfloat bank=p.y+.034*sin(x*2.38)+.025*sin(x*4.06+.32)+.009*sin(11.5*x);\n\tfloat thin=sin(p.y*101.+3.1*sin(2.2*x)+x*4.)*.021;\n\tvec3 col=mix(vec3(.075,.145,.19),vec3(.46,.575,.594),smoothstep(.24,.56,bank+thin));\n\tcol+=vec3(.095,.103,.09)*exp(-pow(abs((p.y-.52)*7.1),2.));\n\tcol+=.025*canopy;\n\tALBEDO=OUTPUT_IS_SRGB?col:pow(col,vec3(2.2));\n}\n"

















func _make_shafts() -> void :
	super._make_shafts()

	shaft_mat.shader.code = "\nshader_type spatial;\nrender_mode unshaded,cull_disabled,depth_draw_never,shadows_disabled;\nuniform float drift=0.;\nuniform float time_tick=0.;\nvoid fragment(){\n\tvec2 p=UV;\n\tfloat x=p.x*12.+drift*3.1+time_tick*.94;\n\tfloat low=p.y-.565+.024*sin(x*2.8)+.013*sin(4.62*x);\n\tfloat band=1.-smoothstep(.006,.112,abs(low));\n\tvec3 fog=vec3(.48,.65,.70);\n\tALBEDO=OUTPUT_IS_SRGB?fog:pow(fog,vec3(2.2));\n\tALPHA=band*(.083+.048*sin(x*2.2));\n}\n"















func paint(cx: float, cy: float, tick: int, platforms: Array, lane: int = 0) -> void :
	super.paint(cx, cy, tick, platforms, lane)
	var sec: = float(tick) / 60.0
	storm_wind.set_shader_parameter("storm_clock", sec)
	sky_mat.set_shader_parameter("storm_clock", sec)


	var retreat: = smoothstep(4340.0, 5150.0, cx)
	if retreat > 0.0:
		for layer in [0, 1, 2]:
			var dz: float = [-1.37, -2.54, -4.76][layer] * retreat
			for node: MeshInstance3D in planes[layer].draw:
				node.position += Vector3(0.0, dz * TILT, dz)

func _spray(b: Ink, a: Vector3, end: Vector3, tint: Color, scale: float) -> void :
	var ridge: = a.lerp(end, 0.42) + Vector3(0, 0.084 * scale, 0.06)
	var base: = a.lerp(end, 0.59) - Vector3(0.06, 0.19 * scale, 0.025)
	b.tri(a, ridge, base, tint)
	b.tri(base, ridge, end, tint.lightened(0.038))

	for j in 6:
		var u: = float(j) / 6.0
		var mid: = a.lerp(end, u)
		var tip: = mid + Vector3( - (0.08 + 0.025 * (j % 3)), ( - 0.13 - 0.041 * ((j + 1) % 3)) * scale, 0.029)
		b.tri(mid, a.lerp(end, u + 0.22), tip, tint.darkened(0.054 * float(j % 3)))
		if j % 2 == 0:
			b.tri(ridge, mid, tip + Vector3( - 0.14, 0.047, 0.022), tint.lightened(0.032))

func _storm_pine(b: Ink, r: RandomNumberGenerator, o: Vector3, h: float, w: float, far: bool, snapped: bool) -> void :
	var dark: = Color("#38555e").lerp(Color("#48676c"), r.randf()) if far else Color("#1c3035").lerp(Color("#283b40"), r.randf())
	var green: = Color("#3d6269").lerp(Color("#537375"), r.randf()) if far else Color("#163b3f").lerp(Color("#285450"), r.randf())
	var lean: = r.randf_range(0.14, 0.32) * h
	var knee: = o + Vector3( - lean * 0.17, h * 0.36, 0.015)
	var fork: = o + Vector3( - lean * 0.5, h * 0.7, - 0.03)
	var top: = o + Vector3( - lean, h, 0.025)
	b.limb(o, knee, w * 1.3, w * 0.83, dark, 6)
	b.limb(knee, fork, w * 0.84, w * 0.44, dark, 6)
	if not far:
		var rim: = dark.lerp(Color("#789391"), 0.35)
		for side in [ - 0.47, 0.47]:
			var u: = o + Vector3(w * side, 0, w * 0.94)
			var v: = knee + Vector3(w * side * 0.73, 0, w * 0.82)
			b.tri(u, v, v + Vector3(0.024, 0.02, 0.017), rim)
			b.tri(v, fork + Vector3(w * side * 0.38, 0, w * 0.47), v + Vector3(0.018, 0.04, 0.014), rim)
		for side in [-1.0, 1.0]:
			b.limb(o + Vector3(0, 0.44, 0), o + Vector3(side * 0.74, 0.018, 0.15), w * 0.65, 0.025, dark, 5)
	if snapped:
		for j in 4:
			var stump: = fork + Vector3((j - 1.5) * w * 0.2, - 0.12, 0)
			b.limb(stump, stump + Vector3( - 0.07, r.randf_range(0.16, 0.51), 0.04), w * 0.16, 0.006, Color("#837663"), 4)
		b.limb(fork, fork + Vector3(-1.12, - 0.81, 0.085), w * 0.35, w * 0.09, dark, 5)
		b.limb(fork + Vector3( - 0.63, - 0.48, 0.05), fork + Vector3(-1.18, - 0.32, 0.01), 0.056, 0.009, dark, 4)
		return
	b.limb(fork, top, w * 0.45, w * 0.043, dark, 5)
	var layers: = 6 if far else 10
	for j in layers:
		var t: = 0.33 + 0.62 * float(j) / layers
		var start: = knee.lerp(fork, (t - 0.36) / 0.34) if t < 0.7 else fork.lerp(top, (t - 0.7) / 0.3)
		var lee: = j % 2 == 0
		var dx: float = (-1.0 if lee else 0.61) * h * r.randf_range(0.16, 0.27) * (1.18 - t * 0.68)
		var elbow: = start + Vector3(dx * 0.51, h * 0.027, 0.04)
		var end: = start + Vector3(dx, h * r.randf_range( - 0.064, 0.015), 0.088)
		b.limb(start, elbow, w * 0.27, w * 0.17, dark, 4)
		b.limb(elbow, end, w * 0.18, 0.008, dark, 4)
		if j == 1 or (j == 3 and r.randf() < 0.56): continue
		var tone: = green.lightened(0.014 * float(j % 3))
		_spray(b, elbow.lerp(start, 0.56), end + Vector3( - 0.16, - 0.05, 0.08), tone, h * 0.182)
		if not far:
			_spray(b, elbow + Vector3(0.03, 0.03, 0.009), end + Vector3( - 0.24, 0.095, 0.04), tone.darkened(0.1), h * 0.144)
	_spray(b, fork.lerp(top, 0.82), top + Vector3( - 0.47, 0.03, 0.04), green.lightened(0.065), 1.0)

func _reed(b: Ink, o: Vector3, size: float, tint: Color) -> void :
	for j in 8:
		var mid: = o + Vector3( - 0.08 + 0.021 * j, 0.08 + 0.033 * (j % 4), 0.012 * j) * size
		var tip: = mid + Vector3( - 0.22 - 0.052 * (j % 3), 0.017 + 0.081 * cos(float(j) * 1.7), 0.031) * size
		b.tri(o + Vector3(float(j) * 0.013, 0.0, 0), mid, tip, tint.lightened(float(j % 3) * 0.043))
		b.tri(mid, mid + Vector3(0.031, - 0.035, 0.015), tip, tint)

func _make_back_chunk(b: Ink, layer: int, id: int, r: RandomNumberGenerator) -> void :
	if layer == 0:

		for j in 24:
			var x: float = float(j) * 0.43 + r.randf_range( - 0.14, 0.13)
			var h: = r.randf_range(1.4, 3.51) + 0.37 * sin(x * 0.83 + id)
			var c: = Color("#546f79").lerp(Color("#6a8589"), r.randf())
			var base: = Vector3(x, -1.82, r.randf_range( - 0.21, 0.16))
			for k in 4:
				var corner: = base + Vector3( - k * 0.086, k * h * 0.17, 0)
				var width: = h * (0.174 - 0.026 * k)
				b.tri(corner + Vector3( - width, 0.03, 0.0), corner + Vector3( - 0.23, h * 0.49, 0.01), corner + Vector3(width, 0.15, 0.0), c)
		return
	if layer in [1, 2]:
		var far: = layer == 1
		var count: = 6 if far else 3
		for j in count:
			var x: float = (float(j) + r.randf_range(0.05, 0.65)) * 10.0 / float(count)
			var p: = Vector3(x, -1.8 if far else -1.69, r.randf_range( - 0.22, 0.21))
			var snapped: bool = not far and (id + j) % 3 == 0
			_storm_pine(b, r, p, r.randf_range(3.3, 5.05) if far else (r.randf_range(2.92, 3.63) if snapped else r.randf_range(4.39, 6.83)), r.randf_range(0.071, 0.13) if far else r.randf_range(0.18, 0.31), far, snapped)
		if far:
			b.box(Vector3(0, -5, - 0.66), Vector3(10, -1.62, - 0.55), Color("#3e5a63"))
		else:

			b.quad(Vector3(0, -2.82, 0.05), Vector3(10, -2.82, 0.05), Vector3(10, -1.21, 0.04), Vector3(0, -1.21, 0.04), Color("#2d4d52"))
			for k in 38:
				var a: = Vector3(r.randf_range(0.0, 9.88), r.randf_range(-2.34, -1.22), 0.081)
				b.tri(a, a + Vector3(0.026, 0.017, 0.003), a + Vector3(r.randf_range(0.12, 0.79), 0.013, 0.005), Color("#76999b").darkened(0.15 * r.randf()))
			for k in 5:
				var a: = Vector3(float(k) * 2.0 + 0.35, -1.37, 0.27)
				b.hull(a, Vector3(0.55, 0.24, 0.29), Color("#284345"), k + id, 6)
				_reed(b, a + Vector3(0, 0.12, 0.06), 1.4, Color("#3b625c"))
		return

	var high: = Vector3(r.randf_range(1.0, 9.0), 3.58, - 0.15)
	var branch: = high + Vector3(-1.9, - 0.68, 0.04)
	b.limb(high, branch, 0.145, 0.037, Color("#142b30"), 5)
	for j in 5:
		var a: = high.lerp(branch, 0.17 * j)
		_spray(b, a, a + Vector3( - 0.83, - 0.35, 0.11), Color("#1b3939"), 1.28)
	for i in 4:
		_reed(b, Vector3(2.5 * i + r.randf(), -1.77, 0.1), r.randf_range(0.98, 1.75), Color("#193435"))

func _landmark(b: Ink, x: float, y: float, kind: int, mini: bool = false) -> void :
	if x > 5300.0: return
	var origin: = Vector3(x * U, - y * U - 0.27, -1.78)
	if mini or kind % 2 == 0:

		var tip: = origin + Vector3(-2.6, 0.5, - 0.3)
		b.limb(origin + Vector3(0.58, 0.18, 0), tip, 0.26, 0.13, Color("#3d4140"), 6)
		b.limb(origin + Vector3( - 0.39, 0.29, 0.11), tip + Vector3(0.28, 0.15, 0.09), 0.039, 0.012, Color("#81715c"), 4)
		b.limb(origin + Vector3(-1.21, 0.38, - 0.02), origin + Vector3(-1.58, 0.96, 0.06), 0.066, 0.013, Color("#484637"), 5)
	else:
		var r: = RandomNumberGenerator.new();r.seed = 125 + roundi(x * 3.0)
		_storm_pine(b, r, origin, 3.1, 0.36, false, true)
	for j in 4: _reed(b, origin + Vector3(0.54 * j - 0.88, 0.14, 0.48), 1.63, Color("#314d44"))

func _platform(b: Ink, x0: float, x1: float, y: float, kind: String, cap0: bool, cap1: bool, idx: int) -> void :
	var at: = b.c.size()
	super._platform(b, x0, x1, y, kind, cap0, cap1, idx)
	if kind != "floor": return

	for i in range(at, b.c.size()):
		var c: = b.c[i]
		b.c[i] = Color(c.r * 0.66 + 0.014, c.g * 0.84 + 0.036, c.b * 0.98 + 0.093, c.a)
	var r: = RandomNumberGenerator.new()
	r.seed = roundi(x0 * 1251.0) + idx * 4321
	var length: = (x1 - x0) * U
	for j in range(floori(length / 0.64)):
		var root: = Vector3(x0 * U + 0.3 + j * 0.64, - y * U + 0.009, - 0.4)
		if j % 3 == 0: _reed(b, root, 0.78, Color("#395a4e"))
		var start: = root + Vector3(r.randf_range( - 0.22, - 0.08), 0, r.randf_range(0.24, 0.53))
		var end: = start + Vector3(r.randf_range(0.16, 0.47), 0, 0.01)
		b.quad(start, start.lerp(end, 0.34) + Vector3(0.026, 0, - 0.084), end, start.lerp(end, 0.7) + Vector3( - 0.04, 0, 0.064), Color("#8ba4a2"))
		if j % 4 == 0 and x0 < 5300.0:
			var front: = root + Vector3(0.13, - 0.18, 1.05)
			b.tri(front, front + Vector3(0.034, - 0.01, 0), front + Vector3( - 0.05, - 0.32, 0.014), Color("#6a8987"))

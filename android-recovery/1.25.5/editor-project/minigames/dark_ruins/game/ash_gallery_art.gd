extends "res://minigames/dark_ruins/game/forest_art.gd"
const Arrows = preload("res://minigames/dark_ruins/game/arrow_gallery.gd")
const STONE: = Color("#4c5042")
const CAP: = Color("#a2a77a")
const COPPER: = Color("#a86547")
const DEEP_STONE: = Color("#242d27")
var gallery: Array[Dictionary] = []
var spent_arrows: Dictionary = {}
var arrow_mesh: ArrayMesh
var flare_mesh: ArrayMesh

func setup(d: Dictionary) -> void :
	super.setup(d)
	for child in get_children():
		if child is WorldEnvironment:
			child.environment.background_color = Color("#263b30")
			child.environment.ambient_light_color = Color("#c9d8ad")
			child.environment.ambient_light_energy = 0.8
	active_sun.rotation_degrees = Vector3(-38.0, -145.0, 0.0)
	active_sun.light_energy = 0.81
	var a: = Ink.new()
	a.limb(Vector3(0.0, 0.295, 0.0), Vector3.ZERO, 0.02, 0.015, Color("#d9aa68"), 5)
	a.hull(Vector3(0.0, 0.027, 0.0), Vector3(0.057, 0.081, 0.04), Color("#f4cdab"), 0, 5)
	a.hull(Vector3(0.0, 0.29, 0.0), Vector3(0.047, 0.062, 0.045), Color("#ad7669"), 1, 5)
	arrow_mesh = a.to_mesh(unlit)
	var fire: = Ink.new()
	fire.hull(Vector3.ZERO, Vector3(0.067, 0.091, 0.035), Color("#ff926d"), 1, 6)
	flare_mesh = fire.to_mesh(unlit)
	for spec in data.traps:
		var o: = Vector3(spec.x * U, - spec.head * U, 0.06)
		var piece: = Ink.new()
		piece.limb(o + Vector3( - 0.86, 0.57, -1.18), o + Vector3(0.36, 0.25, 0.18), 0.123, 0.074, Color("#5b432e"), 6)
		piece.limb(o + Vector3( - 0.02, 0.29, 0.11), o + Vector3(0.12, 0.21, - 0.16), 0.039, 0.037, Color("#bb955a"), 5)
		piece.box(o + Vector3( - 0.2, - 0.01, - 0.13), o + Vector3(0.2, 0.21, 0.204), COPPER.darkened(0.29))
		piece.box(o + Vector3( - 0.14, 0.018, 0.207), o + Vector3(0.14, 0.13, 0.22), DEEP_STONE)
		for x in [ - 0.16, 0.16]:
			piece.hull(o + Vector3(x, 0.12, 0.23), Vector3(0.023, 0.023, 0.017), CAP, 0, 5)
		var f: = Vector3(spec.x * U, - spec.y * U + 0.017, 0.4)
		for dir in [-1.0, 1.0]:
			piece.quad(f + Vector3(dir * 0.26, 0, 0.15), f + Vector3(dir * 0.063, 0, 0), f + Vector3(dir * 0.26, 0, - 0.15), f + Vector3(dir * 0.22, 0, 0), COPPER.lightened(0.19))
		var shell: = attach_mesh(self, piece.to_mesh(mat))
		var flare: = attach_mesh(self, flare_mesh, o + Vector3(0, 0.077, 0.237))
		var arrow: = attach_mesh(self, arrow_mesh)
		gallery.append({"spec": spec, "shell": shell, "flare": flare, "arrow": arrow})

func _make_sky() -> void :
	var sh: = Shader.new()
	sh.code = "\nshader_type spatial;\nrender_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;\nuniform float drift=0.;\nuniform float canopy=0.;\nvoid fragment() {\n\tvec2 q=UV;\n\tfloat g=exp(-dot((q-vec2(.43,.59))*vec2(2.9,3.3),(q-vec2(.43,.59))*vec2(2.9,3.3)));\n\tvec3 dark=mix(vec3(.084,.167,.158),vec3(.075,.133,.131),canopy);\n\tvec3 dust=mix(vec3(.77,.75,.50),vec3(.62,.70,.44),canopy);\n\tvec3 c=mix(dark,dust,g*.91);\n\tfloat line=.005*sin(q.x*31.+drift*12.);\n\tc=mix(c,dust,smoothstep(.94,1.,sin((q.y+line)*29.))*.036);\n\tALBEDO=OUTPUT_IS_SRGB?c:pow(c,vec3(2.2));\n}\n"















	sky_mat = ShaderMaterial.new()
	sky_mat.shader = sh
	var q: = QuadMesh.new()
	q.size = Vector2(28, 13)
	q.material = sky_mat
	sky_plane = attach_mesh(self, q)

func _make_shafts() -> void :
	var sh: = Shader.new()
	sh.code = "\nshader_type spatial;\nrender_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;\nuniform float drift=0.;\nuniform float time_tick=0.;\nvoid fragment() {\n\tvec2 q=UV;\n\tfloat track=q.x+q.y*.37+drift*.25;\n\tfloat beam=pow(max(0.,sin(track*41.+sin(track*13.)*.38)),11.);\n\tfloat lower=exp(-pow((q.y-.68-.014*sin(q.x*23.+time_tick))*23.,2.));\n\tALBEDO=OUTPUT_IS_SRGB?vec3(.97,.89,.64):vec3(.91,.77,.43);\n\tALPHA=beam*.20*(1.-smoothstep(.12,.98,q.y))+lower*.074;\n}\n"













	shaft_mat = ShaderMaterial.new()
	shaft_mat.shader = sh
	shaft_mat.render_priority = -5
	var q: = QuadMesh.new()
	q.size = Vector2(24, 10)
	q.material = shaft_mat
	shafts = attach_mesh(self, q)



func redwood(b: Ink, r: RandomNumberGenerator, o: Vector3, h: float, w: float, bark: Color, leaf: Color, detail: bool) -> void :
	var bend: = r.randf_range( - 0.28, 0.27)
	var root: = o + Vector3(0, h * 0.11, 0)
	var shoulder: = o + Vector3(bend * 0.55, h * 0.61, - 0.06)
	var top: = o + Vector3(bend, h, - 0.06)
	b.limb(o - Vector3.UP * 0.3, root, w * 1.33, w * 0.85, bark, 7)
	b.limb(root, shoulder, w * 0.86, w * 0.47, bark, 7)
	b.limb(shoulder, top, w * 0.49, w * 0.13, bark.lightened(0.035), 6)
	if detail:
		for i in range(4):
			var side: float = -1.0 if i % 2 == 0 else 1.0
			var foot: = o + Vector3(side * (0.45 + 0.32 * i), - 0.11, 0.09 + 0.09 * i)
			var heel: = o + Vector3(side * (0.22 + 0.1 * i), 0.15, 0.1 + 0.09 * i)
			b.limb(root + Vector3(0.06 * side, - 0.06, 0.03), heel, w * 0.53, w * 0.18, bark.darkened(0.05), 5)
			b.limb(heel, foot, w * 0.18, 0.026, bark.darkened(0.13), 5)
		for i in range(4):
			var x: float = w * ( - 0.46 + 0.29 * float(i))
			var a: = root + Vector3(x, 0.06 * i, w * 0.9)
			var end: = shoulder + Vector3(x * 0.62, - 0.19 * i, w * 0.43)
			b.limb(a, end, 0.021 + 0.004 * (i % 2), 0.008, bark.darkened(0.18) if i % 2 == 1 else bark.lightened(0.12), 4)
	for i in (5 if detail else 4):
		var side: float = -1.0 if (i + r.seed) % 2 == 0 else 1.0
		var along: = 0.37 + float(i) * 0.105
		var a: = o.lerp(top, along)
		var reach: = h * (0.23 - 0.023 * i) * side
		var elbow: = a + Vector3(reach * 0.55, h * 0.07, 0.025)
		var t: = a + Vector3(reach, h * (0.09 + 0.017 * (i % 2)), r.randf_range( - 0.25, 0.34))
		b.limb(a, elbow, w * 0.4, w * 0.23, bark, 5)
		b.limb(elbow, t, w * 0.22, 0.016, bark, 5)
		var tint: = leaf.lerp(Color("#a47b38"), r.randf_range(0.06, 0.48) if detail else 0.08)
		b.hull(t, Vector3(h * 0.164, h * 0.05, h * 0.108), tint, i, 7)
		b.hull(t + Vector3(reach * 0.22, h * 0.059, 0.02), Vector3(h * 0.107, h * 0.035, h * 0.08), tint.lightened(0.065), i + 1, 6)
		if detail:
			for j in range(4):
				var at: = t + Vector3(reach * (float(j) - 1.3) * 0.25, - h * 0.026 + j * 0.012, 0.12)
				b.hull(at, Vector3(h * 0.046, h * 0.029, h * 0.034), tint.darkened(0.05), j + i, 5)
	b.hull(top - Vector3.UP * h * 0.044, Vector3(h * 0.11, h * 0.087, h * 0.09), leaf.lightened(0.04), 4, 7)

func _make_back_chunk(b: Ink, layer: int, id: int, r: RandomNumberGenerator) -> void :
	if layer == 0:
		for j in range(5):
			var p: = Vector3(j * 2.36 + r.randf_range( - 0.4, 0.5), -2.24, - 0.4)
			b.hull(p, Vector3(r.randf_range(1.41, 2.27), r.randf_range(0.6, 1.62), 0.52), Color("#698373").lerp(Color("#879a75"), r.randf()), id + j, 6)
		for j in range(9):
			_fir(b, r, Vector3(j * 1.19, -2.1, - 0.15), r.randf_range(2.4, 4.2), Color("#70866d").lerp(Color("#899a78"), r.randf()))
	elif layer == 1:
		for j in range(6):
			var p: = Vector3((j + 0.22) * 1.81 + r.randf_range( - 0.47, 0.36), -2.43, r.randf_range( - 0.2, 0.25))
			redwood(b, r, p, r.randf_range(4.2, 6.0), r.randf_range(0.13, 0.28), Color("#626a51"), Color("#778850").lerp(Color("#ac9b57"), r.randf() * 0.72), false)
		b.box(Vector3(0, -6, - 0.42), Vector3(10, -2.35, 0.42), Color("#536955"))
	elif layer == 2:
		for j in range(3):
			var p: = Vector3(j * 3.5 + r.randf_range( - 0.6, 0.52), -1.94, r.randf_range( - 0.46, 0.05))
			var h: = r.randf_range(5.05, 7.3)
			redwood(b, r, p, h, r.randf_range(0.39, 0.61), Color("#74523b").lerp(Color("#5f4d38"), r.randf()), Color("#5c7742").lerp(Color("#a58340"), r.randf() * 0.78), true)
			_fern(b, p + Vector3(float(j % 2) * 0.68 + 0.55, 0.12, 0.56), 0.89, Color("#61864c"), j + id)
			b.hull(p + Vector3(1.28, 0.07, 0.38), Vector3(0.69, 0.28, 0.41), Color("#657048"), id + j, 6)
		b.box(Vector3(0, -5, - 0.38), Vector3(10, -1.82, - 0.03), Color("#445943"))
	else:
		var high: = Vector3( - 0.2 if id % 2 == 0 else 10.5, 3.38, - 0.2)
		var tip: = high + Vector3(2.67 if id % 2 == 0 else -2.67, - 0.74, 0.06)
		b.limb(high, tip, 0.2, 0.043, Color("#354534"), 6)
		for j in range(6):
			var t: = float(j) / 6.0
			b.hull(high.lerp(tip, t) + Vector3(0.14, 0.11, 0.1), Vector3(0.71, 0.28, 0.25), Color("#49623b").lerp(Color("#77904e"), 0.66 * r.randf()), j + id, 6)
		_vine(b, tip, 0.64 + r.randf() * 0.3, 0.18, id, Color("#3c5639"))
		for j in range(4):
			var x: = 1.0 + 2.83 * j + r.randf_range( - 0.4, 0.4)
			_fern(b, Vector3(x, -1.62, 0.21), r.randf_range(0.41, 0.79), Color("#374e35"), id + j)

func _platform(b: Ink, x0: float, x1: float, y: float, kind: String, cap0: bool, cap1: bool, idx: int) -> void :
	var a: = x0 * U
	var z: = x1 * U
	var yy: = - y * U
	if kind == "floor":
		var mark: = b.c.size()
		super._platform(b, x0, x1, y, kind, cap0, cap1, idx)
		for i in range(mark, b.c.size()):
			var c: = b.c[i]
			b.c[i] = Color(c.r * 1.01 + 0.045, c.g * 0.91 + 0.029, c.b * 0.7 + 0.025, c.a)
		return
	if kind != "moving":
		super._platform(b, x0, x1, y, kind, cap0, cap1, idx)
		return
	b.box(Vector3(a, yy - 0.19, - 0.43), Vector3(z, yy, 0.41), Color("#786145"))
	for j in range(maxi(1, ceili((z - a) / 0.19))):
		var t: = a + float(j) * 0.19
		b.box(Vector3(t + 0.006, yy - 0.032, - 0.44), Vector3(minf(t + 0.171, z), yy, 0.43), Color("#a2915a").darkened(0.042 * (j % 3)))
	for t in [a + 0.13, z - 0.13]:
		var o: = Vector3(t, yy - 0.04, - 0.3)
		b.limb(o - Vector3.UP * 0.13, o + Vector3(0, 1.83, - 0.2), 0.018, 0.017, Color("#b8a16a"), 5)
		b.box(Vector3(t - 0.023, yy - 0.2, - 0.46), Vector3(t + 0.023, yy + 0.007, 0.431), Color("#b09a61"))
	b.limb(Vector3(a - 0.13, yy + 1.82, - 0.53), Vector3(z + 0.13, yy + 1.82, - 0.47), 0.073, 0.057, Color("#61513a"), 6)

func _landmark(b: Ink, x: float, y: float, kind: int, mini: bool = false) -> void :
	var r: = RandomNumberGenerator.new()
	r.seed = abs(roundi(x * 132.0)) + 429
	var o: = Vector3(x * U, - y * U, -1.89)
	if mini:
		_fern(b, o + Vector3(0.15, 0, 0.5), 0.85, Color("#6c864b"), kind)
		b.hull(o, Vector3(0.52, 0.27, 0.43), Color("#696f4a"), kind, 7)
		return
	match kind:
		0, 2, 4, 6:
			redwood(b, r, o, 6.27, 0.57, Color("#694d3a"), Color("#827a43"), true)
			if kind in [2, 4]:
				var a: = o + Vector3(-1.62, 0.2, 0.14)
				var t: = o + Vector3(1.42, 0.89, 0.22)
				b.limb(a, t, 0.22, 0.29, Color("#715941"), 8)
				b.hull(t, Vector3(0.074, 0.262, 0.267), Color("#b28f50"), kind, 7)
		1, 3, 5:
			redwood(b, r, o + Vector3(-1.2, 0, - 0.1), 5.8, 0.47, Color("#5d4e39"), Color("#657b48"), true)
			redwood(b, r, o + Vector3(1.4, - 0.13, - 0.27), 6.8, 0.56, Color("#735039"), Color("#9a8546"), true)
			_vine(b, o + Vector3( - 0.55, 2.59, 0.11), 1.17, 0.18, kind, Color("#647647"))
		7:
			redwood(b, r, o + Vector3(-1.43, 0, 0), 7.0, 0.63, Color("#684e3b"), Color("#697d4a"), true)
			redwood(b, r, o + Vector3(1.37, - 0.13, - 0.27), 7.3, 0.67, Color("#5d4d37"), Color("#597145"), true)
	for i in range(3):
		var at: = o + Vector3((i - 1) * 0.78, 0.07, 0.53)
		_fern(b, at, 0.65 + r.randf() * 0.35, Color("#6c8653").darkened(0.06 * i), i + kind)
		if kind in [0, 6, 7] and i != 2:
			b.hull(at + Vector3(0.21, 0.03, - 0.19), Vector3(0.36, 0.27, 0.34), Color("#6f795e"), i, 7)

func section_sun(index: int) -> Color:
	return Color("#fff0c5").lerp(Color("#e5d19a"), float(index) / 7.0)

func paint(cx: float, cy: float, tick: int, platforms: Array, lane: int = 0) -> void :
	super.paint(cx, cy, tick, platforms, lane)
	for i in gallery.size():
		var v: Dictionary = gallery[i]
		var t: Dictionary = v.spec
		var on: = absf(cx - t.x) < 380.0
		var age: = Arrows.phase(t, tick)
		v.shell.visible = on
		v.flare.visible = on and age < Arrows.WARNING
		v.flare.scale = Vector3.ONE * (0.6 + 0.4 * float(age) / Arrows.WARNING + 0.1 * sin(age * 0.62))
		var tip: float = t.head + float(age - Arrows.WARNING) * Arrows.SPEED
		v.arrow.visible = on and age >= Arrows.WARNING and tip <= float(t.y) and spent_arrows.get(i, -1) != tick - age
		if v.arrow.visible:
			v.arrow.position = Vector3(t.x * U, - tip * U, 0.15)

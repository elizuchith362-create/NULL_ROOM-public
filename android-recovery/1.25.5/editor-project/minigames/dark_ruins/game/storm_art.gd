extends "res://minigames/dark_ruins/game/storm_forest_backdrop.gd"
var rain: MultiMeshInstance3D
var doorway: MeshInstance3D
var doorway_eye: MeshInstance3D
var door_open: = false
var hamlet_blocks: Array[Dictionary] = []
var masonry: ShaderMaterial

func setup(d: Dictionary) -> void :
	super.setup(d)
	for child in get_children():
		if child is WorldEnvironment:
			child.environment.background_color = Color("#1e323a")
			child.environment.ambient_light_color = Color("#9eb9c4")
			child.environment.ambient_light_energy = 0.71
	active_sun.light_energy = 0.66
	var stroke: = Ink.new()
	stroke.quad(Vector3( - 0.01, - 0.13, 0), Vector3(0.013, - 0.2, 0), Vector3(0.032, 0.17, 0), Vector3(0.018, 0.23, 0), Color("#819aa4"))
	var batch: = MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = stroke.to_mesh(unlit)
	batch.instance_count = 54
	rain = MultiMeshInstance3D.new()
	rain.multimesh = batch
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain.custom_aabb = AABB(Vector3(-12, -6, -3), Vector3(24, 12, 8))
	add_child(rain)
	for spot in [[1490.0, "floodline", -1.55], [2358.0, "floodline", -1.08], [5095.0, "orchard", -3.25], [5450.0, "orchard", -3.08], [5665.0, "boundary_wall", -1.32], [6115.0, "boundary_wall", -1.46], [6275.0, "roof_drain", -2.59], [6643.0, "roof_drain", -3.01], [7000.0, "boundary_wall", -1.54]]:
		dress_at(spot[0] + 20.0, spot[1], spot[2], d.platforms)
	var a: Dictionary = d.decoy
	var p: = Vector3(a.x * U, - a.y * U, - 0.28)
	var b: = Ink.new()


	for side in [-1.0, 1.0]:
		var x: float = side * 0.34
		b.box(p + Vector3(x - 0.1, 0, - 0.12), p + Vector3(x + 0.1, 1.29, 0.13), Color("#52646a"))
		b.limb(p + Vector3(x + side * 0.24, - 0.09, 0.2), p + Vector3(x, 1.19, 0.11), 0.085, 0.045, Color("#403a38"), 6)
	b.box(p + Vector3( - 0.44, 1.25, - 0.12), p + Vector3(0.44, 1.43, 0.15), Color("#788883"))
	b.box(p + Vector3( - 0.25, 0.05, - 0.135), p + Vector3(0.25, 1.25, - 0.107), Color("#172123"))
	doorway = attach_mesh(self, b.to_mesh(mat))
	b = Ink.new()
	b.hull(p + Vector3(0, 0.89, 0.045), Vector3(0.105, 0.144, 0.05), Color("#bc8470"), 1, 6)
	doorway_eye = attach_mesh(self, b.to_mesh(unlit))



	masonry = _rain_material()
	for spec in [
		[5160.0, -6.4, 2.15, 1.15, "shed"], [5398.0, -5.9, 2.5, 1.34, "gable"], 
		[5550.0, -5.3, 3.1, 1.18, "shed"], [5720.0, -4.6, 2.58, 1.67, "gable"], 
		[5928.0, -4.0, 3.76, 1.73, "inn"], [6076.0, -3.0, 2.75, 1.75, "gable"], 
		[6199.0, -3.8, 3.85, 1.61, "market"], [6330.0, -2.85, 2.53, 1.92, "gable"], 
		[6465.0, -3.45, 3.95, 1.78, "inn"], [6583.0, -2.7, 2.25, 1.3, "shed"], 
		[6702.0, -3.3, 2.7, 1.67, "belfry"], [6820.0, -3.05, 4.08, 1.8, "market"], 
		[6962.0, -3.8, 3.4, 1.96, "gable"], [7095.0, -3.42, 3.21, 1.57, "inn"], 
		[7214.0, -3.2, 3.02, 1.84, "gable"]]:
		add_hamlet_house(spec[0], spec[1], spec[2], spec[3], spec[4], hamlet_blocks.size())



const TIMBER: = Color("#362f2b")
const LOG_EDGE: = Color("#63574c")
const IRON: = Color("#253239")
const BASALT: = Color("#536062")
const SLATE: = Color("#384951")




func _rain_material() -> ShaderMaterial:
	var noise: = FastNoiseLite.new()
	noise.seed = 8443
	noise.frequency = 0.085
	noise.fractal_octaves = 4
	var image: = noise.get_seamless_image(128, 128)
	image.generate_mipmaps()
	var surface: = ShaderMaterial.new()
	surface.shader = Shader.new()
	surface.shader.code = "\nshader_type spatial;\nrender_mode cull_disabled, shadows_disabled, specular_disabled;\nuniform sampler2D grain : filter_linear_mipmap, repeat_enable;\nvarying vec2 wall;\nvarying float slope;\nvoid vertex() {\n\twall=vec2(VERTEX.x, VERTEX.y-.154*VERTEX.z);\n\tslope=clamp(NORMAL.y,0.0,1.0);\n}\nvoid fragment() {\n\tvec3 dye=COLOR.rgb;\n\tfloat rough=texture(grain,wall*vec2(.48,.54)).r-.50;\n\tfloat streak=texture(grain,wall*vec2(2.17,.20)).r-.5;\n\tfloat moisture=1.0-smoothstep(-.62,.79,wall.y+.64*rough+.54*streak);\n\t// Mottled limewash, dark capillary damp at the foot, cool sky on wet shingles.\n\tdye*=1.0+rough*.173+streak*.142-moisture*.29;\n\tdye+=vec3(.025,.052,.067)*slope*(.80+rough);\n\tdye=mix(dye,vec3(.11,.22,.25),.26*moisture);\n\tALBEDO=OUTPUT_IS_SRGB?dye:pow(max(dye,vec3(0.0)),vec3(2.2));\n\tROUGHNESS=1.0;\n}\n"






















	surface.set_shader_parameter("grain", ImageTexture.create_from_image(image))
	return surface


func _wash(b: Ink, o: Vector3, w: float, h: float, base: Color, top: Color) -> void :
	var n: = b.c.size()
	b.quad(o, o + Vector3.RIGHT * w, o + Vector3(w, h, 0), o + Vector3.UP * h, base)
	if b.c.size() == n + 6:
		b.c[n + 1] = top;b.c[n + 4] = top;b.c[n + 5] = top

func _weatherboard(b: Ink, o: Vector3, w: float, h: float, plaster: Color, i: int) -> void :

	var r: = RandomNumberGenerator.new()
	r.seed = 4033 + i * 487
	var shade: = plaster.darkened(0.34)
	_wash(b, o + Vector3( - w * 0.5, h - 0.34, 0.003), w, 0.34, plaster, shade)
	_wash(b, o + Vector3( - w * 0.5, 0.22, 0.003), w, 0.31, plaster.darkened(0.34), plaster)
	for n in range(14):
		var x: = r.randf_range( - w * 0.48, w * 0.48)
		var y: = h - 0.052 if n % 2 == 0 else 0.283
		var tip: = r.randf_range(0.12, 0.35) * (1.0 if n % 2 else -1.0)
		var a: = o + Vector3(x, y, 0.006)
		var t: = plaster.darkened(r.randf_range(0.17, 0.27))
		b.tri(a, a + Vector3(r.randf_range(0.022, 0.079), 0, 0), a + Vector3( - 0.019, tip, 0), t)

	if i % 3 != 1:
		var face: = 1.0 if i % 2 == 0 else -1.0
		for row in 3:
			for j in 3 - row:
				var width: = 0.12 + 0.018 * float((row + j) % 3)
				var dx: = 0.078 + float(j) * 0.168 + 0.039 * (row % 2)
				var x: = face * (w * 0.5 - dx) - (0.154 if face > 0 else 0.0)
				_panel(b, o, x, 0.325 + 0.085 * row, 0.012, width, 0.069, Color("#6e6153").lightened(0.047 * float((row + j) % 3)))

func _shuttered_attic(b: Ink, o: Vector3, half: float, shade: Color) -> void :

	var p: = o + Vector3( - 0.225, 0.125, 0.089)
	_panel(b, p, 0.0, 0.0, 0.0, 0.45, 0.34, TIMBER)
	_panel(b, p, 0.032, 0.03, 0.012, 0.386, 0.276, IRON.darkened(0.35))
	for j in 4:
		_panel(b, p, 0.032, 0.059 + float(j) * 0.063, 0.02, 0.386, 0.027, shade)
	for side in [-1.0, 1.0]:
		var xx: float = side * half * 0.68
		b.box(o + Vector3(xx - 0.046, - 0.074, 0.07), o + Vector3(xx + 0.046, 0.036, 0.26), TIMBER.lightened(0.1))

func _cask(b: Ink, o: Vector3) -> void :
	var c: = o + Vector3( - 0.38, - 0.045, 0.18)
	b.limb(c, c + Vector3(0, 0.25, 0), 0.173, 0.214, LOG_EDGE, 10)
	b.limb(c + Vector3(0, 0.25, 0), c + Vector3(0, 0.47, 0), 0.214, 0.186, LOG_EDGE, 10)
	for f in [0.064, 0.37, 0.462]:
		var w: = 0.202 if f != 0.37 else 0.217
		b.limb(c + Vector3(0, f, 0), c + Vector3(0, f + 0.026, 0), w, w, IRON, 10)
	for j in 6:
		var angle: = float(j) * PI / 5.0
		var edge: = Vector3(cos(angle), 0, sin(angle))
		b.tri(c + 0.176 * edge, c + Vector3(0, 0.25, 0) + 0.22 * edge + Vector3(0.018, 0, 0.0), c + Vector3(0, 0.47, 0) + 0.19 * edge, TIMBER)
		b.tri(c + Vector3(0, 0.476, 0.0), c + Vector3(0, 0.476, 0.0) + edge * 0.178, c + Vector3(cos(angle + PI / 5.0) * 0.178, 0.476, sin(angle + PI / 5.0) * 0.178), Color("#63828d"))
	b.limb(c + Vector3(0.342, 0.67, - 0.1), c + Vector3(0.056, 0.54, 0.0), 0.042, 0.039, SLATE.lightened(0.14))

func _panel(b: Ink, o: Vector3, x: float, y: float, z: float, w: float, h: float, color: Color) -> void :
	var p: = o + Vector3(x, y, z)
	b.quad(p, p + Vector3.RIGHT * w, p + Vector3(w, h, 0), p + Vector3.UP * h, color)

func _brace(b: Ink, a: Vector3, t: Vector3, width: float, col: Color) -> void :
	var n: = Vector3(t.y - a.y, a.x - t.x, 0.0).normalized() * width * 0.5
	b.quad(a - n, a + n, t + n, t - n, col)

func _window(b: Ink, l: Ink, o: Vector3, w: float, h: float, on: bool, shutters: bool, salt: int) -> void :
	_panel(b, o, - w * 0.5 - 0.04, - 0.035, 0.0, w + 0.08, h + 0.085, TIMBER.darkened(0.21))
	_panel(b, o, - w * 0.5, - 0.005, 0.007, w, h, IRON)
	var flame: = Color("#d4975d").lerp(Color("#eeba78"), float(posmod(salt, 4)) * 0.19) if on else Color("#3d535e")

	_wash(b, o + Vector3( - w * 0.5 - 0.055, - 0.153, - 0.011), w + 0.11, 0.09, Color("#716d64"), Color("#3b3934"))
	_panel(b, o, - w * 0.5 - 0.046, h + 0.013, 0.047, w + 0.091, 0.044, LOG_EDGE)
	_panel(b, o, - w * 0.5 - 0.045, - 0.016, 0.029, 0.035, h + 0.056, LOG_EDGE.lightened(0.1))
	_panel(b, o, w * 0.5 + 0.009, - 0.016, 0.029, 0.035, h + 0.056, TIMBER)
	if on: _panel(l, o, - w * 0.5 - 0.017, - 0.022, 0.097, w + 0.034, 0.019, flame.darkened(0.32))

	for px in 2:
		for py in 2:
			var light: = flame.darkened(0.17 * py + 0.06 * px)
			var pane: = o + Vector3( - w * 0.5 + 0.022 + w * 0.5 * px, 0.017 + h * 0.5 * py, 0.016)
			_wash(l, pane, w * 0.5 - 0.041, h * 0.5 - 0.038, light.lightened(0.038), light.darkened(0.38 if py == 1 else 0.12))
			if (salt + px + py) % 3 == 0:
				l.tri(pane + Vector3(0.018, 0.018, 0.005), pane + Vector3(0.052, 0.015, 0.005), pane + Vector3(0.085, 0.105, 0.005), light.lightened(0.12))
	b.box(o + Vector3( - w * 0.5 - 0.075, - 0.07, - 0.015), o + Vector3(w * 0.5 + 0.075, - 0.015, 0.092), LOG_EDGE)
	if shutters:
		for face in [-1.0, 1.0]:
			var left: float = face * (w * 0.5 + 0.122) - 0.07
			_panel(b, o, left, 0.0, 0.024, 0.14, h, Color("#55615a"))
			for k in range(3):
				_panel(b, o, left, 0.045 + (h - 0.12) * float(k) * 0.5, 0.028, 0.14, 0.027, TIMBER)

func _slate_roof(b: Ink, o: Vector3, w: float, depth: float, h: float, ridge: float, front: bool, seed_i: int) -> void :
	var tone: = SLATE.lerp(Color("#554d51"), float(seed_i % 3) * 0.32)
	var e: = w * 0.5 + 0.16
	if front:

		var top: = Vector3(0.0, ridge, - depth * 0.62)
		var edge: = Vector3(0.0, h, 0.32)
		b.quad(o + edge - Vector3.RIGHT * e, o + edge + Vector3.RIGHT * e, o + top + Vector3.RIGHT * e, o + top - Vector3.RIGHT * e, tone)
		for course in range(6):
			var f: = float(course) / 6.0
			var row: = o + edge.lerp(top, f) + Vector3(0, 0.008, 0.013)
			var next: = o + edge.lerp(top, f + 0.15) + Vector3(0, 0.008, 0.013)
			var count: = ceili(w * 3.85)
			for tile in count:
				var shift: = 0.41 if course % 2 == 0 else 0.0
				var a: = lerpf( - e, e, float(tile + shift) / count) if tile > 0 else - e
				var z: = lerpf( - e, e, float(tile + 1 + shift) / count) - 0.012 if tile + 1 < count else e
				var hue: = tone.lightened(0.041 + 0.021 * posmod(tile * 29 + course * 17 + seed_i, 5))
				var q: = b.c.size()
				b.quad(row + Vector3.RIGHT * a, row + Vector3.RIGHT * z, next + Vector3.RIGHT * z, next + Vector3.RIGHT * a, hue.lightened(0.043))
				b.c[q + 1] = hue.darkened(0.17);b.c[q + 4] = b.c[q + 1];b.c[q + 5] = b.c[q + 1]
			_brace(b, row + Vector3( - e, 0, 0.005), row + Vector3(e, 0, 0.005), 0.018, tone.lightened(0.18))
		b.box(o + Vector3( - e, h - 0.09, 0.22), o + Vector3(e, h, 0.35), TIMBER)
		b.box(o + top + Vector3( - e, - 0.026, - 0.04), o + top + Vector3(e, 0.038, 0.04), tone.lightened(0.21))
		for j in ceili(w / 0.35):
			var dx: = float(j) * 0.35 - e + 0.095
			_panel(b, o, dx, h - 0.135, 0.35, 0.062, 0.138, LOG_EDGE.lightened(0.066))
		_panel(b, o, - e, h - 0.065, 0.358, e * 2.0, 0.025, SLATE.lightened(0.23))
	else:

		var peak: = Vector3((float(seed_i % 3) - 1.0) * 0.115, ridge, 0.22)
		b.tri(o + Vector3( - w * 0.5, h, 0.0), o + Vector3(w * 0.5, h, 0.0), o + Vector3(peak.x, ridge - 0.055, 0.0), Color("#76766a"))
		for side in [-1.0, 1.0]:
			var edge: = Vector3(side * e, h - 0.045, 0.22)
			var back: = Vector3(0, 0, - depth - 0.39)
			b.quad(o + edge, o + peak, o + peak + back, o + edge + back, tone.lightened(0.085 if side > 0 else 0.017))
			_brace(b, o + edge, o + peak, 0.14, TIMBER)
			_brace(b, o + edge + Vector3(0, 0.045, 0.007), o + peak + Vector3(0, 0.045, 0.007), 0.031, tone.lightened(0.24))
			_brace(b, o + Vector3(side * w * 0.35, h, 0.055), o + Vector3(peak.x, h + (ridge - h) * 0.72, 0.055), 0.073, LOG_EDGE.darkened(0.22))
		_panel(b, o, peak.x - 0.042, h, 0.065, 0.084, ridge - h - 0.055, TIMBER)
		_shuttered_attic(b, o + Vector3(peak.x, h, 0), w * 0.5, LOG_EDGE.lightened(0.094))
		b.box(o + Vector3( - e, h - 0.06, 0.01), o + Vector3(e, h + 0.024, 0.12), TIMBER)
		b.box(o + peak + Vector3( - 0.057, - 0.032, - depth - 0.4), o + peak + Vector3(0.057, 0.07, 0.041), tone.lightened(0.13))

func _market(b: Ink, o: Vector3, w: float) -> void :
	var aw: = w * 0.69
	for j in 8:
		var x0: = aw * (float(j) / 8.0 - 0.5)
		var col: = Color("#85564d") if j % 2 == 0 else Color("#a49476")
		var a: = o + Vector3(x0, 1.09, 0.18)
		var v: = Vector3(0, - 0.21, 0.56)
		var edge: = Vector3.RIGHT * (aw / 8.0)
		b.quad(a + v, a + v + edge, a + edge, a, col)
		_panel(b, a + v, 0, - 0.117, 0, aw / 8.0, 0.119, col.darkened(0.11))
		b.tri(a + v - Vector3.UP * 0.11, a + v + edge * 0.5 - Vector3.UP * 0.145, a + v + edge - Vector3.UP * 0.11, col.darkened(0.11))
	for dir in [-1.0, 1.0]:
		var xx: float = dir * (aw * 0.5 - 0.03)
		b.box(o + Vector3(xx - 0.026, - 0.07, 0.676), o + Vector3(xx + 0.026, 0.9, 0.73), TIMBER)
	b.box(o + Vector3( - aw * 0.5, 0, 0.39), o + Vector3(aw * 0.5, 0.28, 0.65), LOG_EDGE)
	for j in 4:
		var xx: = aw * ((float(j) + 0.5) / 4.0 - 0.5)
		_panel(b, o, xx - aw * 0.109, 0.03, 0.657, aw * 0.218, 0.217, TIMBER)
		_brace(b, o + Vector3(xx - aw * 0.104, 0.04, 0.665), o + Vector3(xx + aw * 0.104, 0.23, 0.665), 0.032, LOG_EDGE)

func _belfry(b: Ink, l: Ink, o: Vector3) -> void :
	var stone: = Color("#748080")
	var center: = o + Vector3(0.19, 1.03, - 0.48)
	b.box(center + Vector3( - 0.48, - 0.12, - 0.75), center + Vector3(0.48, 3.02, 0), stone)
	for y in [2.14, 2.85, 2.98]:
		b.box(center + Vector3( - 0.57, y, - 0.84), center + Vector3(0.57, y + 0.07, 0.1), SLATE.lightened(0.12))
	_panel(b, center, - 0.32, 2.21, 0.015, 0.64, 0.64, IRON.darkened(0.28))
	for s in [-1.0, 1.0]:
		_panel(b, center, s * 0.21 - 0.035, 2.22, 0.028, 0.07, 0.61, TIMBER)
		_brace(b, center + Vector3(0.21 * s, 2.6, 0.05), center + Vector3(0, 2.82, 0.05), 0.053, TIMBER)

	b.limb(center + Vector3(0, 2.45, 0.075), center + Vector3(0, 2.66, 0.075), 0.146, 0.073, Color("#968260"), 7)
	b.limb(center + Vector3(0, 2.39, 0.075), center + Vector3(0, 2.45, 0.075), 0.186, 0.146, Color("#ac966c"), 7)
	b.hull(center + Vector3(0, 2.36, 0.09), Vector3(0.041, 0.048, 0.041), Color("#958263"), 0, 5)
	var peak: = center + Vector3(0, 3.9, - 0.38)
	for j in 4:
		var p: = PI * 0.25 + float(j) * PI * 0.5
		b.tri(center + Vector3(cos(p) * 0.95, 3.02, sin(p) * 0.95 - 0.38), center + Vector3( - sin(p) * 0.95, 3.02, cos(p) * 0.95 - 0.38), peak, SLATE.lightened(0.055 * j))
	_brace(l, peak, peak + Vector3(0, 0.21, 0), 0.027, Color("#637274"))

func add_hamlet_house(x: float, z: float, w: float, h: float, kind: String, i: int) -> void :
	var b: = Ink.new()
	var l: = Ink.new()

	var o: = Vector3(x * U, z * TILT - 0.035, z)
	var half: = w * 0.5
	var depth: = w * 0.49 + 0.44
	var front: = kind in ["inn", "market", "shed"]
	var ridge: = h + (0.81 if front else 0.65 + w * 0.189)
	var plaster: = Color("#989383").lerp(Color("#768890"), float(posmod(i * 3, 5)) * 0.2)
	var timber: = TIMBER.lightened(0.018 * float(i % 3))
	if kind == "shed": plaster = Color("#776c58")
	b.box(o + Vector3( - half, -2.48, - depth), o + Vector3(half, 0.25, 0.02), BASALT.darkened(0.14))
	if i == 4:

		for j in range(7):
			var px: float = - half + j * w / 6.0
			b.limb(o + Vector3(px, -2.44, 0.087), o + Vector3(px, 0.01, 0.087), 0.083, 0.072, TIMBER, 5)
		for j in 3:
			_panel(b, o, - half, - 0.18 - 0.47 * float(j), 0.165, w, 0.061, LOG_EDGE)
	b.box(o + Vector3( - half, 0.19, - depth), o + Vector3(half, h, 0.0), plaster)
	_weatherboard(b, o, w, h, plaster, i)
	for course in range(2):
		var block_count: = ceili(w / 0.33) + course
		for j in block_count:
			var sx: float = - half + w * float(j) / block_count
			_panel(b, o, sx, 0.017 + 0.109 * course, 0.026, w / float(block_count) - 0.012, 0.096, BASALT.lightened(0.032 * posmod(11 * j + 7 * i + course, 6)))
	for k in [0.0, 0.18, 0.81, 1.0]:
		var xx: float = lerpf( - half + 0.031, half - 0.031, k)
		_panel(b, o, xx - 0.036, 0.22, 0.033, 0.072, h - 0.21, timber)
		_panel(b, o, xx - 0.036, 0.24, 0.038, 0.019, h - 0.25, timber.lightened(0.135))
	for side in [-1.0, 1.0]:
		_brace(b, o + Vector3(side * (half - 0.057), h - 0.37, 0.03), o + Vector3(side * (half - 0.38), h - 0.022, 0.03), 0.056, timber)
	_panel(b, o, - half, 0.24, 0.034, w, 0.065, timber)
	_panel(b, o, - half, h - 0.088, 0.008, w, 0.088, plaster.darkened(0.36))
	if h > 1.45:
		_panel(b, o, - half, 0.935, 0.04, w, 0.078, timber)
		_panel(b, o, - half, 0.995, 0.043, w, 0.023, LOG_EDGE)
		_wash(b, o + Vector3( - half, 0.817, 0.016), w, 0.117, plaster, plaster.darkened(0.38))
		for side in [-1.0, 1.0]:
			_window(b, l, o + Vector3(side * half * 0.42, 1.11, 0.048), 0.37, 0.335, i >= 4 and (i + int(side)) % 3 != 0, false, i)
	var door_x: = 0.14 * half if i % 2 == 0 else - 0.14 * half
	_panel(b, o, door_x - 0.244, 0.04, 0.051, 0.488, 0.842, timber)
	_panel(b, o, door_x - 0.2, 0.047, 0.065, 0.4, 0.77, IRON)
	for j in range(4): _panel(b, o, door_x - 0.185 + 0.094 * j, 0.054, 0.08, 0.083, 0.735, LOG_EDGE.darkened(0.24 + 0.051 * (j % 2)))
	for y in [0.175, 0.64]: _panel(b, o, door_x - 0.19, y, 0.089, 0.38, 0.037, IRON)
	_panel(l, o, door_x + 0.105, 0.41, 0.106, 0.04, 0.041, Color("#af925f"))
	b.box(o + Vector3(door_x - 0.31, 0.006, 0.075), o + Vector3(door_x + 0.31, 0.079, 0.32), BASALT)
	for side in [-1.0, 1.0]:
		if kind == "shed" and side < 0.0:
			for j in 4: _panel(b, o, - half + 0.12 + j * 0.125, 0.31, 0.044, 0.093, 0.73, LOG_EDGE)
		else:
			_window(b, l, o + Vector3(half * 0.61 * side, 0.436, 0.076), minf(0.48, w * 0.146), 0.367, i >= 4 and (i + int(side)) % 5 != 0, i >= 3 and w >= 2.55, i + int(side))
	_slate_roof(b, o, w, depth, h, ridge, front, i)
	if i in [1, 3, 4, 7, 8, 11, 13]:
		var c: = o + Vector3(half * 0.53, ridge - 0.25, - depth * 0.42)
		b.box(c + Vector3( - 0.125, - 0.6, - 0.13), c + Vector3(0.125, 0.55, 0.13), BASALT.lightened(0.13))
		for band in [0.255, 0.465, 0.545]:
			b.box(c + Vector3( - 0.15, band, - 0.151), c + Vector3(0.15, band + 0.051, 0.151), SLATE)
	if i >= 4:
		var drain: = o + Vector3( - half + 0.068, 0.095, 0.122)
		b.limb(drain, drain + Vector3(0, h - 0.19, 0), 0.038, 0.038, SLATE.lightened(0.15), 5)
		b.limb(drain, drain + Vector3( - 0.07, - 0.054, 0.15), 0.035, 0.043, SLATE.lightened(0.12), 5)
	if kind == "market": _market(b, o, w)
	if kind == "belfry": _belfry(b, l, o)
	if kind == "inn":

		b.box(o + Vector3( - half + 0.27, 0.89, 0.16), o + Vector3(half - 0.27, 0.969, 0.46), TIMBER)
		for j in 13:
			var xx: = lerpf( - half + 0.3, half - 0.3, float(j) / 12.0)
			_panel(b, o, xx - 0.021, 0.94, 0.456, 0.042, 0.29, LOG_EDGE)
		b.box(o + Vector3( - half + 0.255, 1.196, 0.419), o + Vector3(half - 0.255, 1.25, 0.49), TIMBER)
		var sign_pos: = o + Vector3(half - 0.024, 0.76, 0.19)
		_panel(b, sign_pos, 0, 0.334, 0, 0.61, 0.065, TIMBER)
		for xx in [0.151, 0.433]: _panel(b, sign_pos, xx, 0.12, 0, 0.026, 0.229, IRON)
		_panel(b, sign_pos, 0.084, - 0.15, 0.01, 0.431, 0.33, TIMBER)
		_panel(b, sign_pos, 0.112, - 0.12, 0.016, 0.373, 0.27, Color("#967957"))
		_brace(b, sign_pos + Vector3(0.21, - 0.066, 0.023), sign_pos + Vector3(0.38, 0.083, 0.023), 0.064, TIMBER)
	if i >= 4 and i % 2 == 0:
		var a: = Vector3(x * U + half + 0.35, - 0.14, - 0.95)
		b.limb(a, a + Vector3(0, 1.26, 0), 0.052, 0.041, TIMBER, 6)
		b.limb(a + Vector3(0, 1.21, 0), a + Vector3(0.39, 1.21, 0), 0.037, 0.032, LOG_EDGE, 5)
		_brace(b, a + Vector3(0, 0.93, 0.02), a + Vector3(0.21, 1.19, 0.02), 0.051, TIMBER)
		b.box(a + Vector3(0.204, 0.859, - 0.09), a + Vector3(0.372, 1.089, 0.079), IRON)
		_panel(l, a, 0.224, 0.879, 0.085, 0.129, 0.172, Color("#efbc7b"))
		_panel(b, a, 0.275, 0.865, 0.087, 0.019, 0.203, TIMBER)
		_panel(b, a, 0.272, 1.071, 0.04, 0.033, 0.164, IRON)
		_panel(b, a, 0.183, 1.063, 0.093, 0.216, 0.053, SLATE)


	if i >= 3:
		var back: = Vector3(x * U - half - 0.53, -1.33, -8.0)
		var bh: = 1.53 + 0.265 * float(i % 4)
		var fog: = Color("#566769").lerp(Color("#677678"), float(i % 3) * 0.22)
		_wash(l, back + Vector3(-1.4, -2.5, 0), 2.8, 2.5, Color("#182e36"), fog.darkened(0.29))
		_wash(l, back + Vector3(-1.4, 0, 0), 2.8, bh + 0.013, fog.darkened(0.29), fog)
		_panel(l, back, -1.46, bh - 0.049, 0.021, 2.92, 0.088, fog.darkened(0.33))
		_panel(l, back, -1.4, bh - 0.74, 0.02, 2.8, 0.055, fog.darkened(0.17))
		for j in 5: _panel(l, back, -1.262 + 0.595 * j, 0, 0.011, 0.055, bh - 0.031, fog.darkened(0.14))
		l.tri(back + Vector3(-1.54, bh, 0), back + Vector3(1.54, bh, 0), back + Vector3( - 0.18, bh + 0.98, 0), fog.darkened(0.22))
		_panel(l, back, 0.59, bh + 0.15, - 0.051, 0.208, 0.79, fog.darkened(0.18))
		for k in 4:
			var xx: float = -1.05 + float(k) * 0.6
			_panel(l, back, xx, bh - 0.57, 0.01, 0.211, 0.32, fog.darkened(0.28))
			_panel(l, back, xx + 0.089, bh - 0.57, 0.025, 0.031, 0.32, fog)
			_panel(l, back, xx, bh - 0.39, 0.025, 0.211, 0.03, fog)
			_panel(l, back, xx, 0.38, 0.01, 0.211, 0.36, fog.darkened(0.31))
	var shell: = attach_mesh(self, b.to_mesh(masonry))
	var lit: = attach_mesh(self, l.to_mesh(unlit))
	hamlet_blocks.append({"x": x, "shell": shell, "lit": lit})

func _special(b: Ink, k: String, e: Dictionary) -> void :
	if k == "set_dressing" and e.kind == "roof_drain":
		_cask(b, Vector3(e.x * U, - e.y * U + e.z * TILT, e.z))
		return
	if k != "set_dressing" or e.kind != "orchard":
		super._special(b, k, e)
		return

	var o: = Vector3(e.x * U, - e.y * U + e.z * TILT, e.z)
	for i in 2:
		var root: = o + Vector3(float(i) * 0.88 - 0.61, - 0.12, - 0.19 * i)
		var fork: = root + Vector3( - 0.13, 1.18 - 0.24 * i, 0.013)
		b.limb(root, fork, 0.112, 0.043, Color("#383c3b"), 6)
		for side in [-1.0, 1.0]:
			var tip: = fork + Vector3(0.39 * side - 0.24, 0.36 + 0.15 * side, 0.01)
			b.limb(fork, tip, 0.048, 0.012, Color("#41483f"), 5)
			_spray(b, tip + Vector3(0.08, 0.0, 0.0), tip + Vector3( - 0.53, - 0.105, 0.0), Color("#2e5047"), 0.85)
		_reed(b, root + Vector3(0.19, 0.12, 0), 1.1, Color("#354e43"))

func _platform(b: Ink, x0: float, x1: float, y: float, kind: String, cap0: bool, cap1: bool, idx: int) -> void :
	super._platform(b, x0, x1, y, kind, cap0, cap1, idx)
	if kind != "floor" or x1 < 5530.0: return


	var start: = maxf(x0, 5530.0)
	var yy: float = - y * U
	for row in 3:
		var shift: = float(row % 2) * 5.0
		var xx: = floorf((start - shift) / 11.0) * 11.0 + shift
		while xx < x1:
			var density: = smoothstep(5530.0, 6080.0, xx)
			var n: = posmod(int(xx) * 17 + row * 73, 101)
			var a: = maxf(start, xx)
			var z: = minf(xx + 10.77, x1)
			if n < density * 105.0 + 10.0 and z > a:
				var tone: = Color("#536365").lerp(Color("#899692"), float(n % 17) / 17.0)
				var back: = float(row) * 0.4 - 0.63
				var front: = back + 0.386
				var top: = yy + 0.018 + 0.002 * float(n % 3)
				var aa: = Vector3(a * U, top, front)
				var bb: = Vector3(z * U, top, front)
				b.quad(aa, bb, bb - Vector3.BACK * 0.386, aa - Vector3.BACK * 0.386, tone)
				if row == 2:
					b.quad(aa - Vector3.UP * 0.12, bb - Vector3.UP * 0.12, bb, aa, tone.darkened(0.15))
					if n % 5 == 1:
						b.quad(aa - Vector3.UP * 0.009, bb - Vector3.UP * 0.009, bb, aa, tone.lightened(0.14))
			xx += 11.0

func section_sun(index: int) -> Color:
	return Color("#a8c3c7").lerp(Color("#becfc1"), float(index) / 5.0)

func paint(cx: float, cy: float, tick: int, platforms: Array, lane: int = 0) -> void :
	super.paint(cx, cy, tick, platforms, lane)
	for item: Dictionary in rigs:
		if item.spec.get("requires_door", false) and not door_open:
			item.body.hide();item.flare.hide();item.fixture.hide()
	doorway_eye.visible = not door_open and absf(cx - data.decoy.x) < 335.0
	doorway.visible = absf(cx - data.decoy.x) < 350.0
	for block in hamlet_blocks:
		var in_range: = absf(cx - block.x) < 460.0
		block.shell.visible = in_range;block.lit.visible = in_range
	var time: = float(tick) / 60.0
	rain.position = Vector3(cx * U, - cy * U, 0.55)
	for i in range(rain.multimesh.instance_count):
		var speed: = 6.0 + 0.6 * float(i % 6)
		var xx: = fposmod(sin(float(i) * 127.1 + 14.6) * 43758.5453 - time * 1.21, 16.0) - 8.0
		var yy: = fposmod(sin(float(i) * 311.7 + 2.1) * 16381.921 - time * speed, 9.0) - 4.5
		rain.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.BACK, - 0.19), Vector3(xx, yy, float(i % 3) * 0.29)))

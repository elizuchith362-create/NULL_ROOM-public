extends "res://minigames/dark_ruins/game/forest_art.gd"


var water: MeshInstance3D
var water_surface: ShaderMaterial

func setup(d: Dictionary) -> void :
	super.setup(d)
	for child in get_children():
		if child is WorldEnvironment:
			child.environment.background_color = Color("#182c32")
			child.environment.ambient_light_color = Color("#b9d5d0")
			child.environment.ambient_light_energy = 0.82
	active_sun.rotation_degrees = Vector3(-44.0, -126.0, 0.0)
	active_sun.light_energy = 0.74
	_create_water()
	for re in data.regions:
		var i: int = re.index
		for j in range(2):
			var xp: = lerpf(float(re.x0), float(re.x1), 0.24 + 0.44 * j)
			var yp: = float(re.y)
			for f in data.platforms:
				if f.kind == "floor" and f.x0 <= xp and f.x1 >= xp:
					yp = f.y
					break
			_add_bin(Vector2i(floori(xp / CX), floori(yp / CY)), ["land", {"x": xp, "y": yp, "type": i}], 0)

func _make_sky() -> void :
	var sh: = Shader.new()
	sh.code = "\nshader_type spatial;\nrender_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;\nuniform float drift=0.;\nuniform float canopy=0.;\nfloat H(float x){return fract(sin(mod(x,271.3)*71.93+13.1)*43758.5453);}\nfloat N(float x){float i=floor(x);float a=smoothstep(0.,1.,fract(x));return mix(H(i),H(i+1.),a);}\nvoid fragment(){\n vec2 q=UV;\n float x=q.x*7.+drift;\n float glow=exp(-pow((q.x-.55)*2.43,2.)-pow((q.y-.49)*2.8,2.));\n vec3 dark=mix(vec3(.106,.220,.261),vec3(.109,.259,.246),canopy*.65);\n vec3 fog=mix(vec3(.53,.67,.65),vec3(.63,.73,.60),canopy*.44);\n vec3 c=mix(dark,fog,glow*.82);\n float mist=exp(-abs(q.y-(.66+.016*sin(x*1.6)))*20.);\n c=mix(c,vec3(.67,.74,.66),mist*.31);\n // Thin trunks dissolve into the fog, rather than repeating the first level's mountains.\n float n=floor(x*5.0);\n float curb=abs(fract(x*5.)-(.23+H(n)*.53));\n float trunk=(1.-smoothstep(.019,.050+H(n)*.027,curb))*smoothstep(.11,.38,q.y);\n c=mix(c,vec3(.17,.32,.34),trunk*.21);\n c-=.018*sin(x*1.3+q.y*11.)*(.4+.6*N(x));\n ALBEDO=OUTPUT_IS_SRGB?c:pow(max(c,vec3(0.)),vec3(2.2));\n}\n"
























	sky_mat = ShaderMaterial.new()
	sky_mat.shader = sh
	var q: = QuadMesh.new()
	q.size = Vector2(28.0, 13.0)
	q.material = sky_mat
	sky_plane = attach_mesh(self, q)

func _make_shafts() -> void :
	var sh: = Shader.new()
	sh.code = "\nshader_type spatial;\nrender_mode unshaded,cull_disabled,depth_draw_never,shadows_disabled;\nuniform float drift=0.;\nuniform float time_tick=0.;\nvoid fragment(){\n vec2 q=UV;\n float ripple=q.y+.015*sin(q.x*7.+drift*2.+time_tick)+.013*sin(q.x*23.-time_tick*.31);\n float low=exp(-pow((ripple-.69)*19.,2.));\n float upper=exp(-pow((ripple-.47)*14.,2.));\n float bands=.62+.38*sin(q.x*8.+drift*11.+time_tick*.24);\n ALBEDO=OUTPUT_IS_SRGB?vec3(.70,.84,.77):vec3(.44,.66,.56);\n ALPHA=clamp((low*.19+upper*.085)*bands,0.,.24);\n}\n"














	shaft_mat = ShaderMaterial.new()
	shaft_mat.shader = sh
	shaft_mat.render_priority = -5
	var q: = QuadMesh.new()
	q.size = Vector2(24.0, 10.0)
	q.material = shaft_mat
	shafts = attach_mesh(self, q)

func _create_water() -> void :
	var sh: = Shader.new()
	sh.code = "\nshader_type spatial;\nrender_mode unshaded,cull_disabled,shadows_disabled;\nuniform float clock=0.;\nvarying vec3 scene;\nvoid vertex(){scene=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}\nvoid fragment(){\n float x=scene.x;\n float z=scene.z;\n float rip=sin(z*49.+sin(x*2.1-clock*.31)*1.45+clock*1.22);\n float long_rip=sin(z*17.+sin(x*1.4+z*.45+clock*.22)*1.4);\n float bars=(.40+.60*pow(.5+.5*sin(x*1.46+sin(x*.35+z*.36)*1.27),2.44))*.9;\n float glint=smoothstep(.84,.985,rip)*(.43+.57*long_rip)*bars;\n float silt=.5+.5*sin(z*.62+.30*sin(x*.52));\n vec3 color=mix(vec3(.098,.222,.230),vec3(.187,.359,.333),silt);\n color+=vec3(.25,.30,.24)*glint;\n ALBEDO=OUTPUT_IS_SRGB?color:pow(color,vec3(2.2));\n}\n"


















	water_surface = ShaderMaterial.new()
	water_surface.shader = sh
	var slab: = PlaneMesh.new()
	slab.size = Vector2(33.0, 20.0)
	slab.material = water_surface
	water = attach_mesh(self, slab)

func _willow(b: Ink, r: RandomNumberGenerator, o: Vector3, h: float, pale: bool, shallow: bool = false) -> void :
	var lean: = r.randf_range( - 0.64, 0.49)
	var bark: = Color("#465e57") if pale else Color("#304b45")
	var bark_lit: = Color("#63796b") if pale else Color("#466056")
	var leaves: = Color("#546f51") if pale else Color("#335d4e")
	var knot: = o + Vector3(lean * 0.31, h * 0.37, - 0.04)
	var shoulder: = o + Vector3(lean * 0.77, h * 0.73, 0.017)
	var crown: = o + Vector3(lean, h, 0.07)
	b.limb(o - Vector3.UP * 0.62, knot, 0.32 if shallow else 0.24, 0.16, bark, 7)
	b.limb(knot, shoulder, 0.16, 0.098, bark_lit.darkened(0.13), 7)
	b.limb(shoulder, crown, 0.1, 0.04, bark, 6)
	for j in range(3):
		var side: float = -1.0 if j % 2 == 0 else 1.0
		var root_tip: = o + Vector3(side * (0.47 + j * 0.25), - 0.19, 0.13 + j * 0.21)
		b.limb(o + Vector3( - side * 0.05, 0.45, 0.03), root_tip, 0.12, 0.046, bark, 5)
		b.limb(root_tip, root_tip + Vector3(side * 0.41, - 0.36, 0.2), 0.045, 0.013, bark_lit.darkened(0.15), 5)
	for j in range(5):
		var side: float = -1.0 if j % 2 == 0 else 1.0
		var base: = shoulder.lerp(crown, float(j) * 0.148)
		var elbow: = base + Vector3(side * (0.51 + 0.13 * j), 0.28 + r.randf() * 0.38, - 0.12)
		var tip: = elbow + Vector3(side * (0.51 + r.randf() * 0.46), 0.3, 0.06)
		b.limb(base, elbow, 0.082, 0.041, bark, 5)
		b.limb(elbow, tip, 0.042, 0.008, bark_lit, 5)
		b.hull(tip + Vector3(0.0, 0.04, - 0.03), Vector3(r.randf_range(0.61, 0.92), r.randf_range(0.22, 0.36), 0.34), leaves.lightened(0.02 + j * 0.015), j, 7)
		if j % 2 == 0:
			_vine(b, tip + Vector3(side * 0.21, - 0.02, 0.11), r.randf_range(0.35, 0.93), 0.12, j, leaves.darkened(0.15))
	b.hull(crown + Vector3(0.1, 0.046, 0.0), Vector3(1.02, 0.28, 0.51), leaves.lightened(0.13), 2)

func _reeds(b: Ink, o: Vector3, n: int, seedv: int) -> void :
	for j in n:
		var px: = 0.087 * sin(float(j) * 1.86)
		var h: = 0.25 + 0.32 * fposmod(j * 0.718 + seedv * 0.331, 1.0)
		var side: = 0.1 * cos(float(j) * 2.13) * h
		var a: = o + Vector3(px, 0.0, 0.05 * cos(j * 1.67))
		var d: = a + Vector3(side, h, 0.02)
		b.limb(a, d, 0.009, 0.003, Color("#576f56").lerp(Color("#8c8c60"), fposmod(j * 0.67, 1.0)), 4)
		if j % 3 == 0:
			b.limb(d - Vector3.UP * 0.105, d + Vector3.UP * 0.023, 0.019, 0.011, Color("#82724c"), 5)

func _make_back_chunk(b: Ink, layer: int, id: int, r: RandomNumberGenerator) -> void :
	if layer == 0:
		for j in 16:
			var x: float = (j + r.randf() * 0.8) * 0.63
			var a: = Vector3(x, -4.1, r.randf_range( - 0.28, 0.3))
			var h: = r.randf_range(3.4, 7.9)
			var shade: = Color("#416261").lerp(Color("#78938b"), r.randf() * 0.63)
			var tip: = a + Vector3(r.randf_range( - 0.25, 0.25), h, 0.0)
			b.limb(a, tip, 0.14, 0.037, shade, 5)
			if j % 3 == 0:
				b.limb(a.lerp(tip, 0.58), tip + Vector3(0.64, - 0.57, - 0.05), 0.086, 0.012, shade, 4)
				b.hull(tip, Vector3(0.6, 0.2, 0.33), shade.darkened(0.13), j, 5)
		return
	if layer in [1, 2]:
		var count: = 6 if layer == 1 else 4
		for j in count:
			var x: float = (j + 0.14 + r.randf() * 0.48) * 10.0 / count
			var ground_y: = -3.49 if layer == 1 else -2.95
			var p: = Vector3(x, ground_y, r.randf_range( - 0.48, 0.34))
			_willow(b, r, p, r.randf_range(5.8, 7.6), layer == 1 or (id + j) % 4 == 1, layer == 2)
			if layer == 2:
				_reeds(b, p + Vector3(0.73, 0.3, 0.29), 7, id + j)
				b.hull(p + Vector3( - 0.67, 0.19, 0.2), Vector3(0.73, 0.27, 0.57), Color("#3b5a51"), id + j)
		return
	var a: = Vector3( - 0.1 if id % 2 == 0 else 9.8, 3.0, - 0.17)
	var e: = a + Vector3(2.8 if id % 2 == 0 else -2.65, - 0.69, 0.12)
	b.limb(a, e, 0.16, 0.022, Color("#263f37"), 6)
	for j in range(5):
		var point: = a.lerp(e, 0.15 + 0.16 * j)
		b.hull(point + Vector3(0.11, 0.22, 0.0), Vector3(0.39, 0.23, 0.25), Color("#3c5b43").lightened(j * 0.012), id + j)
		if j % 2 == 1: _vine(b, point, 0.45 + 0.22 * j, 0.08, j + id, Color("#334a39"))
	if id % 2 == 1: _reeds(b, Vector3(2.55, -3.27, 0.0), 9, id)

func _platform(b: Ink, x0: float, x1: float, y: float, kind: String, cap0: bool, cap1: bool, idx: int) -> void :
	var a: = x0 * U
	var z: = x1 * U
	var top: = - y * U
	if z - a < 0.007: return
	if kind == "floor":
		var wall: = Color("#465a55").lerp(Color("#576260"), 0.15 + 0.22 * cos(idx * 0.91))
		b.box(Vector3(a, top - 0.63, - 0.78), Vector3(z, top - 0.052, 0.48), wall.darkened(0.18))
		for j in range(floori(a / 0.63), ceili(z / 0.63)):
			var lo: = maxf(a, float(j) * 0.63 + 0.012)
			var hi: = minf(z, float(j + 1) * 0.63 - 0.013)
			if hi - lo < 0.008: continue
			var shade: = wall.lerp(Color("#8d9a64"), 0.16 + 0.27 * fposmod(j * 0.661, 1.0))
			b.box(Vector3(lo, top - 0.15, - 0.8), Vector3(hi, top, 0.503), shade)
			if posmod(j, 3) != 0:
				b.hull(Vector3(lo + (hi - lo) * 0.39, top - 0.105, 0.507), Vector3((hi - lo) * 0.37, 0.046, 0.025), Color("#6b845a").darkened(posmod(j, 3) * 0.064), j, 5)
			if posmod(j, 8) == 1: _reeds(b, Vector3(hi - 0.06, top, - 0.9), 5, j)
		if cap0: b.hull(Vector3(a + 0.065, top - 0.39, - 0.43), Vector3(0.12, 0.28, 0.28), wall, idx)
		if cap1: b.hull(Vector3(z - 0.065, top - 0.4, - 0.42), Vector3(0.12, 0.3, 0.3), wall, idx + 1)
		return
	if kind == "rescue":
		b.box(Vector3(a, top - 0.125, - 0.52), Vector3(z, top, 0.29), Color("#587366"))
		for j in range(floori(a / 0.48), ceili(z / 0.48)):
			var lo: = maxf(a, j * 0.48 + 0.012)
			var hi: = minf(z, (j + 1) * 0.48 - 0.012)
			if lo < hi: b.box(Vector3(lo, top - 0.079, - 0.54), Vector3(hi, top + 0.003, 0.31), Color("#768b71").darkened(posmod(j, 4) * 0.039))
		return
	if kind == "moving":
		super._platform(b, x0, x1, y, kind, cap0, cap1, idx)
		return

	var bark: = Color("#584e42")
	b.box(Vector3(a, top - 0.158, - 0.54), Vector3(z, top - 0.01, 0.33), bark)
	b.box(Vector3(a, top - 0.05, - 0.56), Vector3(z, top, 0.329), Color("#82926b"))
	b.limb(Vector3(a + 0.02, top - 0.17, 0.3), Vector3(z - 0.02, top - 0.14, 0.3), 0.087, 0.062, bark.darkened(0.1), 6)
	for j in range(clampi(ceili(z - a), 2, 9)):
		var xx: = lerpf(a, z, (j + 0.25) / maxf(2.0, ceilf(z - a)))
		if xx < z: _vine(b, Vector3(xx, top - 0.14, 0.34), 0.06 + 0.017 * sin(j + idx) * sin(j + idx), 0.045, j, Color("#4a6345"))

func _landmark(b: Ink, x: float, y: float, kind: int, mini: bool = false) -> void :
	var o: = Vector3(x * U, - y * U, -3.25)
	var r: = RandomNumberGenerator.new()
	r.seed = abs(int(x) * 937 + kind * 17 + 9)
	if mini:
		var h: = 0.65 + 0.49 * r.randf()
		b.hull(o + Vector3(0.0, h * 0.38, - 0.29), Vector3(0.34, h * 0.44, 0.35), Color("#607267"), kind, 5)
		_reeds(b, o + Vector3(0.59, - 0.06, 0.15), 8, kind)
		return
	var palette: = Color("#60736a")
	if kind in [0, 1, 3, 7]:
		_willow(b, r, o + Vector3(-1.43, - 0.6, - 0.65), 5.15 + 0.49 * sin(kind), kind == 1, true)
		_willow(b, r, o + Vector3(1.96, - 0.72, - 0.42), 4.91, kind == 7, true)
		if kind in [3, 7]:
			b.limb(o + Vector3(-2.82, 0.77, 0.1), o + Vector3( - 0.55, 0.36, 0.3), 0.25, 0.15, Color("#435548"), 7)
			b.limb(o + Vector3( - 0.55, 0.36, 0.3), o + Vector3(2.22, 1.15, - 0.13), 0.15, 0.06, Color("#495b4b"), 6)
	else:
		for j in 3:
			var off: = o + Vector3(-1.89 + j * 1.72, - 0.54, r.randf_range( - 0.62, 0.22))
			var h: = r.randf_range(0.73, 2.24)
			var up: = Vector3(0.39 * (-1.0 if j == 1 else 1.0), h, 0.0)
			b.limb(off, off + up, 0.31, 0.255, palette.darkened(j * 0.04), 5)
			b.hull(off + up, Vector3(0.28, 0.16, 0.31), palette, j + kind)
			_vine(b, off + up + Vector3(0.18, 0, 0.24), 0.43, 0.07, j, palette.darkened(0.11))
		if kind == 6:
			var bell: = o + Vector3(0.23, 1.31, 0.13)
			b.hull(bell, Vector3(0.66, 0.79, 0.34), Color("#78836c"), 6, 8)
			b.limb(bell + Vector3( - 0.55, - 0.42, 0.02), bell + Vector3(0.49, - 0.25, 0.02), 0.14, 0.11, Color("#798672"), 6)
	_reeds(b, o + Vector3(-1.5, - 0.11, 0.7), 9, kind)
	_reeds(b, o + Vector3(0.95, - 0.15, 0.47), 7, kind + 1)

func section_sun(index: int) -> Color:
	return Color("#c8e8d9").lerp(Color("#e4d2a1"), 0.43 * float(index) / 7.0)

func paint(cx: float, cy: float, tick: int, platforms: Array, lane: int = 0) -> void :
	super.paint(cx, cy, tick, platforms, lane)
	if is_instance_valid(water):
		water.position = Vector3(cx * U, -2.22, -3.35)
		water_surface.set_shader_parameter("clock", float(tick) / 60.0)

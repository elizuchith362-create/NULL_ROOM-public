extends Node3D


const U: float = 0.035
const CX: float = 256.0
const CY: float = 132.0
const TILT: float = 0.154
const BIG: int = -30000

class Ink:
	var p: = PackedVector3Array()
	var n: = PackedVector3Array()
	var c: = PackedColorArray()
	func tri(a: Vector3, b: Vector3, d: Vector3, col: Color) -> void :
		var norm: Vector3 = (b - a).cross(d - a).normalized()
		if norm.length_squared() < 0.1: return

		p.append(a);p.append(d);p.append(b)
		n.append(norm);n.append(norm);n.append(norm)
		c.append(col);c.append(col);c.append(col)
	func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, col: Color) -> void :
		tri(a, b, d, col);tri(a, d, e, col)
	func box(a: Vector3, b: Vector3, col: Color) -> void :
		var v0: = Vector3(a.x, a.y, b.z); var v1: = Vector3(b.x, a.y, b.z)
		var v2: = Vector3(b.x, b.y, b.z); var v3: = Vector3(a.x, b.y, b.z)
		var v4: = Vector3(a.x, a.y, a.z); var v5: = Vector3(b.x, a.y, a.z)
		var v6: = Vector3(b.x, b.y, a.z); var v7: = Vector3(a.x, b.y, a.z)
		quad(v0, v1, v2, v3, col)
		quad(v3, v2, v6, v7, col.lightened(0.09))
		quad(v1, v5, v6, v2, col.darkened(0.06));quad(v4, v0, v3, v7, col)
		quad(v5, v4, v7, v6, col);quad(v4, v5, v1, v0, col.darkened(0.14))
	func limb(a: Vector3, b: Vector3, r0: float, r1: float, col: Color, sides: int = 5) -> void :
		if a.distance_squared_to(b) < 2e-05: return
		var dir: Vector3 = (b - a).normalized()
		var up: Vector3 = Vector3.UP if absf(dir.y) < 0.82 else Vector3.FORWARD
		var u: Vector3 = dir.cross(up).normalized(); var v: Vector3 = dir.cross(u).normalized()
		for k in range(sides):
			var t: = TAU * k / sides + 0.27; var s: = TAU * (k + 1) / sides + 0.27
			var d: = u * cos(t) + v * sin(t); var e: = u * cos(s) + v * sin(s)
			var shade: Color = col.lightened(0.05 * maxf(0.0, d.dot(Vector3(-0.55, 0.8, -0.4)))) if k % 3 == 1 else col
			quad(a + d * r0, a + e * r0, b + e * r1, b + d * r1, shade)
	func hull(o: Vector3, sz: Vector3, col: Color, seedv: int = 0, sides: int = 7) -> void :
		var b: = o - Vector3.UP * sz.y; var top: = o + Vector3( - sz.x * 0.16, sz.y, - sz.z * 0.12)
		for k in range(sides):
			var t: = TAU * k / sides + 0.7 * seedv; var s: = TAU * (k + 1) / sides + 0.7 * seedv
			var va: = Vector3(cos(t) * sz.x, (sin(t * 3.0 + seedv) * 0.2 - 0.24) * sz.y, sin(t) * sz.z)
			var vb: = Vector3(cos(s) * sz.x, (sin(s * 3.0 + seedv) * 0.2 - 0.24) * sz.y, sin(s) * sz.z)
			var a: = o + va; var d: = o + vb
			var m: = o + Vector3(va.x * 0.69, sz.y * (0.53 + 0.14 * cos(t + seedv)), va.z * 0.73)
			var j: = o + Vector3(vb.x * 0.69, sz.y * (0.53 + 0.14 * cos(s + seedv)), vb.z * 0.73)
			var lil: = maxf(0.0, ( - cos(t) * 0.53 - sin(t) * 0.45)) * 0.18
			tri(b, a, d, col.darkened(0.12))
			quad(a, m, j, d, col.lightened(lil))
			tri(m, top, j, col.lightened(0.1 + lil))
	func to_mesh(m: Material) -> ArrayMesh:
		var am: = ArrayMesh.new()
		if p.is_empty(): return am
		var ar: = [];ar.resize(Mesh.ARRAY_MAX)
		ar[Mesh.ARRAY_VERTEX] = p;ar[Mesh.ARRAY_NORMAL] = n;ar[Mesh.ARRAY_COLOR] = c
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
		am.surface_set_material(0, m)
		return am

var data: Dictionary
var deep: = false
var mat: StandardMaterial3D
var unlit: StandardMaterial3D
var sky_mat: ShaderMaterial
var sky_plane: MeshInstance3D
var shafts: MeshInstance3D
var shaft_mat: ShaderMaterial
var pollen: MultiMeshInstance3D
var active_sun: DirectionalLight3D
var planes: Array = []
var bins: Dictionary = {}
var cache: Dictionary = {}
var shown: Array = []
var movers: Array = []
var region_nodes: Array = []
var seen_zone: = Vector2i(BIG, BIG)
const BLEND_RADIUS: = 176.0
var displayed_canopy: = -1.0
var displayed_sun: = Color.TRANSPARENT

func attach_mesh(holder: Node3D, mesh: Mesh, pos: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var nn: = MeshInstance3D.new()
	nn.mesh = mesh;nn.position = pos
	nn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(nn);return nn

func setup(d: Dictionary) -> void :
	data = d
	deep = str(d.get("theme", "")) == "deep"
	mat = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true;mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED;mat.roughness = 1.0
	unlit = mat.duplicate() as StandardMaterial3D
	unlit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var env_node: = WorldEnvironment.new()
	var env: = Environment.new()
	env.background_mode = Environment.BG_COLOR;env.background_color = Color("#8bbfc3")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#ccedef");env.ambient_light_energy = 0.9
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env_node.environment = env;add_child(env_node)
	active_sun = DirectionalLight3D.new();add_child(active_sun)
	active_sun.rotation_degrees = Vector3(-49.0, -142.0, 0)
	active_sun.light_color = Color("#fff0c0");active_sun.light_energy = 0.82
	active_sun.shadow_enabled = false
	_make_sky()

	for i in range(4):
		var bank: Array = []
		for j in range(4):
			var ink: = Ink.new()
			var r: = RandomNumberGenerator.new();r.seed = 87391 + i * 983 + j * 929
			_make_back_chunk(ink, i, j, r)
			if deep:
				for k in range(ink.c.size()):
					var col: = ink.c[k]
					ink.c[k] = col.lerp(Color(col.r * 0.76 + 0.041, col.g * 0.67 + 0.035, col.b * 0.86 + 0.12, col.a), 0.79)
			bank.append(ink.to_mesh(unlit if i < 2 else mat))
		var draw: Array = []
		for j in range(5): draw.append(attach_mesh(self, bank[j % 4]))
		planes.append({"bank": bank, "draw": draw, "last": BIG})
	_make_shafts();_make_pollen()
	for i in range(data.get("platforms", []).size()):
		var pf: Dictionary = data.platforms[i]
		var k: = str(pf.get("kind", "floor")); var x0: = float(pf.x0); var x1: = float(pf.x1); var y: = float(pf.y)
		if k == "moving":
			var b: = Ink.new();_platform(b, 0.0, x1 - x0, 0.0, k, true, true, i)
			movers.append([i, attach_mesh(self, b.to_mesh(mat))])
			continue
		var a0: = floori(x0 / CX); var a1: = floori((x1 - 0.001) / CX)
		for q in range(a0, a1 + 1):
			_add_bin(Vector2i(q, floori(y / CY)), ["p", maxf(x0, q * CX), minf(x1, (q + 1) * CX), y, k, q == a0, q == a1, i], int(pf.get("lane", roundi(y / 192.0))))
	for spec in [["hazards", "h"], ["signs", "s"], ["checks", "c"]]:
		for entry in data.get(spec[0], []):
			var x: = float(entry.get("x", entry.get("x0", 0))); var y: = float(entry.get("y", 0))
			_add_bin(Vector2i(floori(x / CX), floori(y / CY)), [spec[1], entry], int(entry.get("lane", roundi(y / 192.0))))
	if data.has("exit"):
		var ex: Dictionary = data.exit
		_add_bin(Vector2i(floori(float(ex.x) / CX), floori(float(ex.y) / CY)), ["e", ex], int(ex.get("lane", roundi(float(ex.y) / 192.0))))

	var regs: Array = data.get("regions", [])
	for i in range(regs.size()):
		var re: Dictionary = regs[i]; var y: = float(re.get("y", float(re.get("lane", 0)) * 192.0))
		var x: = lerpf(float(re.get("x0", 0)), float(re.get("x1", 100)), 0.57)
		_add_bin(Vector2i(floori(x / CX), floori(y / CY)), ["land", {"x": x, "y": y, "type": i}], int(re.get("lane", roundi(y / 192.0))))
	if deep:
		for i in range(regs.size()):
			var rr: Dictionary = regs[i]
			for j in range(1, 7):
				var x: = lerpf(float(rr.x0), float(rr.x1), float(j) / 7.0 + 0.018 * cos(float(i * 7 + j) * 1.71))
				_add_bin(Vector2i(floori(x / CX), 0), ["land", {"x": x, "y": 0.0, "type": posmod(i + j, 8)}], 0)
		for spot in [data.mage_start, data.mage_end]:
			_add_bin(Vector2i(floori(float(spot.x) / CX), 0), ["land", {"x": spot.x, "y": 0.0, "type": 7}], 0)

func _add_bin(cell: Vector2i, value: Array, lane: int) -> void :
	var k: = Vector3i(cell.x, cell.y, lane)
	if not bins.has(k): bins[k] = []
	bins[k].append(value)

func _make_sky() -> void :
	var shader: = Shader.new()
	shader.code = "\nshader_type spatial;\nrender_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;\nuniform float drift = 0.;\nuniform float canopy = 0.;\nuniform float ruins = 0.;\nfloat H(float x){return fract(sin(mod(x,923.0)*95.273+7.0)*14327.31);}\nfloat N(float x){float i=floor(x);float f=fract(x);f=f*f*(3.-2.*f);return mix(H(i),H(i+1.),f);}\nfloat ridge(float x){return (N(x*.71)*.64+N(x*1.98)*.25+N(x*6.91)*.075+N(x*14.11)*.035);}\nvoid fragment(){\n\tvec2 uv=UV;\n\tvec3 high=mix(vec3(.37,.70,.77),vec3(.38,.65,.74),canopy);\n\tvec3 horizon=vec3(.87,.88,.72);\n\tvec3 col=mix(high,horizon,smoothstep(-.03,.76,uv.y));\n\tfloat xx=uv.x*5.0+drift;\n\tvec2 dd=(uv-vec2(.67,.395))*vec2(1.97,1.);\n\tfloat solar=length(dd);\n\tcol+=vec3(.19,.105,.032)*exp(-solar*7.);\n\tcol=mix(col,vec3(1.,.955,.713),1.-smoothstep(.029,.032,solar));\n\tfloat clouds=(sin((uv.y+N(xx*.7)*.013)*123.0)+.5*sin((uv.y+N(xx*1.1)*.019)*193.0))*.5+.5;\n\tcol=mix(col,vec3(1.,.97,.805),.115*clouds*smoothstep(.1,.47,uv.y)*(1.-smoothstep(.55,.75,uv.y)));\n\tfloat r0=.54-ridge(xx*2.1+5.)*.19;\n\tfloat r1=.64-ridge(xx*2.9+15.)*.23;\n\tfloat r2=.76-ridge(xx*3.5+61.)*.245;\n\t// Width is in screen UVs: distant ridgelines have broader, optically soft edges.\n\tcol=mix(col,vec3(.593,.739,.746),smoothstep(r0-.008,r0+.008,uv.y));\n\tcol=mix(col,vec3(.438,.654,.685),smoothstep(r1-.0048,r1+.0048,uv.y));\n\tcol=mix(col,vec3(.286,.536,.567),smoothstep(r2-.003,r2+.003,uv.y));\n\tfloat mist=.15*exp(-abs(uv.y-(.627+sin(xx)*.024))*33.);\n\tcol=mix(col,vec3(.84,.90,.79),mist);\n\tvec3 vault=vec3(col.r*.67+.11,col.g*.66+.095,col.b*.85+.126);\n\tcol=mix(col,vault,ruins);\n\tALBEDO=OUTPUT_IS_SRGB ? col : pow(col,vec3(2.2));\n}"

































	sky_mat = ShaderMaterial.new();sky_mat.shader = shader
	sky_mat.set_shader_parameter("ruins", 1.0 if deep else 0.0)
	var q: = QuadMesh.new();q.size = Vector2(28.0, 13.0);q.material = sky_mat
	sky_plane = attach_mesh(self, q)

func _make_shafts() -> void :
	var sh: = Shader.new()
	sh.code = "\nshader_type spatial;\nrender_mode unshaded,cull_disabled,depth_draw_never,shadows_disabled;\nuniform float drift=0.;\nuniform float time_tick=0.;\nfloat band(float p,float w){return exp(-p*p/(w*w));}\nvoid fragment(){\n\tvec2 uv=UV;\n\tfloat s=fract(uv.x*2.48-uv.y*.88+drift)-.47;\n\tfloat thin=band(s-.081,.006)+.42*band(s-.03,.013);\n\tfloat core=band(s,.054)+.69*band(s+.09,.028)+.30*band(s-.17,.017);\n\tfloat fade=(1.-smoothstep(.59,1.,uv.y))*smoothstep(-.21,.16,uv.y);\n\tfloat grit=.9+.10*sin(uv.y*23.+uv.x*13.+time_tick);\n\tALBEDO=OUTPUT_IS_SRGB ? vec3(1.,.89,.56):vec3(1.,.78,.32);\n\tALPHA=clamp((core*.203+thin*.088)*fade*grit,0.,.27);\n}"















	shaft_mat = ShaderMaterial.new();shaft_mat.shader = sh;shaft_mat.render_priority = -5
	var q: = QuadMesh.new();q.size = Vector2(24, 10);q.material = shaft_mat
	shafts = attach_mesh(self, q)

func _fir(b: Ink, r: RandomNumberGenerator, pos: Vector3, h: float, col: Color) -> void :
	b.limb(pos, pos + Vector3(0, h * 0.97, 0), h * 0.031, h * 0.009, col.darkened(0.24))
	var lean: = r.randf_range( - 0.06, 0.06)
	for i in range(4):
		var lev: = 0.24 + 0.17 * i; var w: float = h * (0.265 - 0.049 * i) * r.randf_range(0.91, 1.08)
		var o: = pos + Vector3(lean * h * lev, lev * h, 0)
		var cc: = col.lightened(0.025 * i)
		for j in range(8):
			var a: = TAU * j / 8 + 0.13 * i
			var s: = TAU * (j + 1) / 8 + 0.13 * i
			var e: = o + Vector3(cos(a) * w, h * (0.028 + 0.021 * sin(j * 7)), sin(a) * w * 0.6)
			var f: = o + Vector3(cos(s) * w, h * (0.035 + 0.02 * sin((j + 1) * 7)), sin(s) * w * 0.6)
			var tip: = o + Vector3(lean * h * 0.3, h * (0.31 - 0.012 * i), 0)
			var notch: = (e + f) * 0.5 + Vector3.UP * (0.046 * h)
			b.tri(e, tip, notch, cc);b.tri(notch, tip, f, cc.lightened(0.035))

func _crown(b: Ink, r: RandomNumberGenerator, pos: Vector3, h: float, col: Color, w: float = 1.0) -> void :
	var bark: = Color("#51635b").lerp(col.darkened(0.34), 0.67)
	var bend: = h * r.randf_range( - 0.16, 0.16)
	var joint: = pos + Vector3(bend, h * 0.55, 0.03)
	b.limb(pos, joint, h * 0.055, h * 0.036, bark, 6)

	for n in range(3):
		var p0: = pos.lerp(joint, 0.11 + 0.24 * n) + Vector3(h * 0.016, 0, h * 0.044)
		b.tri(p0, p0 + Vector3(h * 0.016, h * 0.044, 0.002), p0 + Vector3(h * 0.01, h * (0.086 + 0.017 * n), - 0.005), Color("#939573").lerp(bark, 0.51))
	var high: = joint + Vector3( - bend * 0.36, h * 0.39, - 0.08)
	b.limb(joint, high, h * 0.036, h * 0.011, bark)
	for i in range(5):
		var sx: float = (-1.0 if i % 2 == 0 else 1.0) * (0.15 + float(i % 3) * 0.07) * h * w
		var off: = Vector3(sx, h * (0.16 + 0.045 * (i % 3)), r.randf_range( - 0.11, 0.11) * h)
		var base: = joint + Vector3.UP * (0.04 * i * h); var pivot: = base + Vector3(sx * 0.6, off.y * 0.23, off.z * 0.3)
		b.limb(base, pivot, h * 0.025, h * 0.017, bark)
		b.limb(pivot, base + off, h * 0.017, h * 0.006, bark)
		var leaf: = base + off
		var tone: = col.lightened(0.045 * r.randf() + (0.065 if sx > 0 else 0.011))
		b.hull(leaf, Vector3(h * 0.22 * w, h * 0.113, h * 0.16), tone, i + 1)
		b.hull(leaf + Vector3(h * 0.035, h * 0.063, 0.01), Vector3(h * 0.17 * w, h * 0.082, h * 0.112), tone.lightened(0.045), i + 3, 6)

		for j in range(2):
			var q: = leaf + Vector3(r.randf_range( - 0.2, 0.2) * h * w, r.randf_range( - 0.075, 0.06) * h, 0.06)
			b.hull(q, Vector3(h * 0.071, h * 0.035, h * 0.05), tone, j + i + 2, 5)


		for k in range(6):
			var d: = 1.0 if (k + i) % 3 != 0 else -1.0
			var v: = leaf + Vector3(h * d * (0.115 + 0.013 * k) * w, h * (0.065 * sin(k * 1.95 + i) - 0.015), h * (0.07 + 0.014 * (k % 3)))
			var rim: = tone.lerp(Color("#dfc97a"), 0.27 if d > 0 and k % 2 == 0 else 0.1)
			for m in range(3):
				var q0: = v + Vector3(h * d * 0.019 * m, h * 0.003 * (m % 2), 0.025 * m)
				var endp: = q0 + Vector3(h * d * (0.054 + 0.01 * m), h * (0.014 + 0.012 * sin(m + i)), 0.014)
				b.quad(q0, q0.lerp(endp, 0.48) + Vector3(0, h * 0.013, 0.007), endp, q0.lerp(endp, 0.64) - Vector3(0, h * 0.014, 0.004), rim.lightened(0.018 * m))
	b.hull(high, Vector3(h * 0.174 * w, h * 0.101, h * 0.129), col.lightened(0.095), 4)

func _fern(b: Ink, o: Vector3, sz: float, col: Color, variant: int) -> void :
	for i in range(5):
		var dir: float = (-1.0 if i % 2 == 0 else 1.0); var dx: = sz * dir * (0.46 + 0.13 * (i % 3)); var ht: = sz * (0.32 + 0.12 * ((i + variant) % 4))
		var tip: = o + Vector3(dx, ht, 0.035 * i)
		var mid: = o + Vector3(dx * 0.43, ht * 0.75, 0.017 * i)
		b.limb(o, mid, 0.013 * sz, 0.008 * sz, col, 3);b.limb(mid, tip, 0.008 * sz, 0.002, col, 3)
		for j in range(1, 5):
			var t: float = j * 0.18
			var a: = o.lerp(tip, t) + Vector3.UP * sin(t * PI) * ht * 0.17
			var wid: = sz * (0.12 - 0.065 * t)
			b.tri(a, a + Vector3(wid * dir * 0.5, wid, 0), a + Vector3(wid * dir * 1.7, wid * 1.6, 0.016), col.lightened(0.03 * j))
			b.tri(a, a + Vector3(wid * dir * 1.5, wid * 0.52, 0.024), a + Vector3(wid * dir * 1.86, - wid * 0.13, 0.038), col)

func _vine(b: Ink, from: Vector3, length: float, sway: float, seedv: int, col: Color) -> void :
	var old: = from
	for i in range(1, 10):
		var t: = i / 9.0; var v: = from + Vector3(sin(t * 4.4 + seedv) * sway * t, - length * t, cos(t * 8.0) * 0.09)
		b.limb(old, v, 0.016, 0.012, col, 4)
		if i % 2 == 1:
			var sd: float = -1.0 if i % 4 == 1 else 1.0
			var q: = v + Vector3(sd * 0.12, - 0.085, 0.035)
			b.quad(v, v + Vector3(sd * 0.05, - 0.11, 0), q + Vector3(sd * 0.06, - 0.035, 0), v + Vector3(sd * 0.108, - 0.012, 0), col.lightened(0.055))
		old = v

func _make_back_chunk(b: Ink, layer: int, id: int, r: RandomNumberGenerator) -> void :
	var span: = 10.0
	if layer == 0:

		for j in range(3):
			var x: float = j * 3.65 + r.randf_range( - 0.55, 0.4)
			var h: = r.randf_range(1.12, 2.38)
			b.hull(Vector3(x, -1.7, - 0.2), Vector3(r.randf_range(2.2, 3.65), h, 0.73), Color("#719ca5"), j + id + 1, 6)
			var y0: float = -1.7 + h
			b.tri(Vector3(x - 0.21, y0 - 0.28, 0.06), Vector3(x + 0.27, y0 - 0.51, 0.12), Vector3(x + 0.78, y0 - 1.0, 0.29), Color("#94b0ac"))
		return
	if layer == 1:
		for j in range(10):
			var xx: float = (j + 0.23 * r.randf()) * span / 10
			var h: = r.randf_range(2.32, 4.13)
			_fir(b, r, Vector3(xx, -2.55, r.randf_range( - 0.4, 0.3)), h, Color("#548782").lerp(Color("#639793"), r.randf()))
		b.box(Vector3(0, -7, - 0.4), Vector3(span, -2.0, 0.3), Color("#53847c"))
		return
	if layer == 2:

		for j in range(3):
			var xx: float = (j + 0.12 + r.randf() * 0.45) * span / 3
			var h: = r.randf_range(3.68, 6.15)
			var col: = Color("#398478").lerp(Color("#638f62"), r.randf() * 0.9)
			if (id + j) % 3 == 0: _fir(b, r, Vector3(xx, -2.3, - 0.2), h, col)
			else: _crown(b, r, Vector3(xx, -2.48, 0.05), h, col, r.randf_range(0.69, 1.08))
			_fern(b, Vector3(xx + 1.1, -1.78, 0.08), r.randf_range(0.46, 0.86), Color("#327967"), id + j)
		var a: = Vector3(0, -1.92, - 0.62); var d: = Vector3(span, -1.92, 0.48)
		b.box(a - Vector3.UP * 3.0, d, Color("#38796c"))
		for j in range(5):
			b.hull(Vector3((j + 0.2) * 2.0, -1.85, 0.3), Vector3(1.53, 0.4, 0.46), Color("#518461"), j + 3)
		return

	var dark: = Color("#174e4b"); var leaves: = Color("#29715a")
	var start: = Vector3(0.1 if id % 2 == 0 else 8.8, 3.34, - 0.09)
	var tip: = start + Vector3(2.14 if id % 2 == 0 else -1.98, - 0.58, 0)
	b.limb(start, tip, 0.13, 0.049, dark, 6)
	for j in range(5):
		var pt: = start.lerp(tip, j * 0.19) + Vector3(0.11, 0.08, 0.04)
		b.hull(pt, Vector3(0.65, 0.25, 0.23), leaves.lightened(r.randf_range(0.0, 0.08)), j + id, 6)
	if id % 2 == 0: _vine(b, tip, r.randf_range(0.54, 1.16), 0.21, id, dark)
	if id == 1 or id == 3:
		_fern(b, Vector3(2.4, -3.05, 0.1), 1.12, dark, 3)
		_fern(b, Vector3(2.8, -3.12, 0.1), 0.92, leaves, 1)

func _make_pollen() -> void :
	var b: = Ink.new()
	b.quad(Vector3( - 0.035, 0, 0), Vector3(0.006, - 0.016, 0), Vector3(0.047, 0.034, 0), Vector3(0.012, 0.035, 0), Color("#e2c66b"))
	var mm: = MultiMesh.new();mm.transform_format = MultiMesh.TRANSFORM_3D;mm.mesh = b.to_mesh(unlit)
	mm.instance_count = 24
	pollen = MultiMeshInstance3D.new();pollen.multimesh = mm;pollen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pollen)

func _platform(b: Ink, x0: float, x1: float, y: float, kind: String, cap0: bool, cap1: bool, idx: int) -> void :
	if deep and kind == "floor":
		deep_surface(b, x0, x1, y, idx)
		return
	var xa: = x0 * U; var xb: = x1 * U; var width: = xb - xa
	if width < 0.008: return
	var yy: float = - y * U; var front: = 0.54; var back: = - 0.74
	var r: = RandomNumberGenerator.new();r.seed = absi(int(x0 * 23 + y * 139) + idx * 757) + 131
	if kind == "shelf" or kind == "moving" or kind == "rescue":
		front = 0.3 if kind != "rescue" else 0.24
		back = - 0.46 if kind != "rescue" else - 0.34
		var bark: = Color("#655444") if kind != "rescue" else Color("#65796a")
		var fa: = Vector3(xa, yy - 0.098, front); var fb: = Vector3(xb, yy - 0.098, front)
		b.box(Vector3(xa, yy - 0.134, back), Vector3(xb, yy, front), bark)

		b.limb(fa + Vector3(0.018, - 0.023, - 0.045), fb + Vector3( - 0.018, - 0.023, - 0.045), 0.095, 0.075, bark.darkened(0.1), 6)
		var deck: = Color("#8ba36a") if kind == "rescue" else Color("#a8af6d")
		b.quad(Vector3(xa, yy + 0.002, front), Vector3(xb, yy + 0.002, front), Vector3(xb, yy + 0.002, back), Vector3(xa, yy + 0.002, back), deck)
		var woodg: int = clampi(ceili(width / 0.25), 2, 20)
		for j in range(woodg):
			var xx: = lerpf(xa, xb, (j + 0.18) / woodg)
			b.limb(Vector3(xx, yy + 0.011, back + 0.035), Vector3(xx + 0.009, yy + 0.008, front - 0.027), 0.01, 0.006, Color("#72664e"), 3)
		if kind == "moving":

			for xx in [xa + minf(0.1, width * 0.21), xb - minf(0.1, width * 0.21)]:
				b.box(Vector3(xx - 0.018, yy - 0.17, back - 0.006), Vector3(xx + 0.019, yy + 0.013, front + 0.048), Color("#bc9657"))
		elif kind == "rescue" and width > 0.42:
			_vine(b, Vector3(xa + width * 0.25, yy - 0.1, front), 0.23, 0.04, 1, Color("#578a68"))
		return
	var lf: = Color("#75aa62"); var ash: = Color("#405a5d"); var deep: = Color("#304651")
	var moss: = Color("#547f59")
	var grass: = Color("#aac777"); var flower: = Color("#f9e5a1")
	var tier: = roundi(y / 192.0)
	if tier == 1: lf = Color("#88ac68");grass = Color("#c9d484")
	elif tier == 2: lf = Color("#54a688");moss = Color("#467f6e");flower = Color("#c9eecc")
	elif tier == 3: lf = Color("#7caa69");ash = Color("#53635f");flower = Color("#e9b5ba")
	elif tier >= 4: lf = Color("#72a98e");ash = Color("#455c69");flower = Color("#c8cfed")
	var num: = maxi(1, ceili(width / 0.61))
	var old_low: = yy - 0.3; var old_deep: = yy - 1.43
	for t in range(num):
		var a: = lerpf(xa, xb, float(t) / num); var z: = lerpf(xa, xb, float(t + 1) / num)
		var low: = yy - r.randf_range(0.18, 0.39); var lower: = yy - r.randf_range(1.1, 1.55)
		var moss_front: = front + r.randf_range( - 0.008, 0.036)
		var aa: = Vector3(a, yy, front); var az: = Vector3(z, yy, front)
		b.quad(Vector3(a, yy + 0.001, front), Vector3(z, yy + 0.001, front), Vector3(z, yy + 0.001, back), Vector3(a, yy + 0.001, back), lf.lightened(r.randf_range(0, 0.058)))
		var p1: = Vector3(a, old_low, front + 0.055); var p2: = Vector3(z, low, front + 0.055)
		var p3: = Vector3(a, old_deep, moss_front - 0.095); var p4: = Vector3(z, lower, moss_front - 0.095)
		b.quad(p1, p2, az, aa, moss)
		b.tri(p3, p2, p1, ash.darkened(r.randf_range(0.015, 0.12)));b.tri(p3, p4, p2, ash.lightened(r.randf_range(0.0, 0.05)))
		b.quad(Vector3(a, yy - 2.8, front - 0.32), Vector3(z, yy - 2.8, front - 0.32), p4, p3, deep)
		if t % 3 != 2:
			var frac: = r.randf_range(0.18, 0.5); var bx: = lerpf(a, z, frac)
			var by: = lerpf(old_low, low, frac)
			b.tri(Vector3(bx, by + 0.036, front + 0.06), Vector3(bx + (z - a) * 0.45, by - 0.058, front + 0.061), Vector3(bx + (z - a) * 0.17, by - 0.106, front + 0.063), ash.lightened(0.18))
		if r.randf() < 0.72:

			b.quad(Vector3(a, yy - 0.021, front + 0.006), Vector3(z, yy - 0.013, front + 0.006), az, aa, grass.darkened(0.1))
		if r.randf() < 0.65 and width > 0.17:
			var xx: = lerpf(a, z, 0.5); var zz: = r.randf_range(back + 0.08, front - 0.1)
			for j in range(3):
				var f: = r.randf_range(0.05, 0.128)
				b.tri(Vector3(xx + j * 0.024, yy, zz), Vector3(xx + j * 0.024 + 0.022, yy, zz), Vector3(xx + j * 0.024 + r.randf_range( - 0.055, 0.05), yy + f, zz + 0.02), grass)
			if (int(xx * 15) + idx) % 7 == 0:
				var stem: = Vector3(xx + 0.02, yy + 0.09, zz)
				b.limb(stem - Vector3.UP * 0.09, stem, 0.007, 0.005, moss, 3)
				b.hull(stem, Vector3(0.027, 0.015, 0.018), flower, 3, 5)
		if (t + idx) % 3 == 0:
			var gx: = lerpf(a, z, 0.29)
			var gz: = r.randf_range(back + 0.09, front - 0.105)
			var amber: = grass.lerp(Color("#dcc781"), 0.43)
			for j in range(3):
				var o: = Vector3(gx + j * 0.075, yy + 0.009, gz - j * 0.043)
				b.quad(o, o + Vector3(0.058, 0.0, - 0.027), o + Vector3(0.114, 0.0, - 0.018), o + Vector3(0.049, 0.0, 0.016), amber)
		if t % 3 == 0 and r.randf() < 0.63:
			_vine(b, Vector3(lerpf(a, z, 0.52), yy - 0.064, front + 0.083), r.randf_range(0.22, 0.55), 0.11, t + idx, moss)
		old_low = low;old_deep = lower
	if cap0:
		b.quad(Vector3(xa, yy - 0.95, front - 0.04), Vector3(xa, yy - 0.95, back + 0.08), Vector3(xa, yy, back), Vector3(xa, yy, front), ash)
	if cap1:
		b.quad(Vector3(xb, yy - 0.95, back + 0.08), Vector3(xb, yy - 0.95, front - 0.04), Vector3(xb, yy, front), Vector3(xb, yy, back), ash)
	if width > 2.5:
		var spot: = xa + r.randf_range(0.7, width - 0.52)
		if (idx + floori(x0 / CX)) % 3 == 0: _fern(b, Vector3(spot, yy, back + 0.14), r.randf_range(0.24, 0.49), moss, idx % 5)
		else: b.hull(Vector3(spot, yy + 0.029, back + 0.05), Vector3(0.15, 0.11, 0.11), ash.lightened(0.11), idx % 9)

func deep_surface(b: Ink, x0: float, x1: float, y: float, idx: int) -> void :
	var a: = x0 * U; var end: = x1 * U; var yy: = - y * U
	var wall_color: = Color("#3d5264").lerp(Color("#51485e"), float(posmod(idx, 7)) * 0.065)
	b.box(Vector3(a, yy - 0.35, - 0.82), Vector3(end, yy, 0.51), wall_color)
	b.box(Vector3(a, yy - 0.49, - 0.71), Vector3(end, yy - 0.35, 0.47), wall_color.darkened(0.13))
	for j in range(floori(a / 0.67), ceili(end / 0.67)):
		var u: = maxf(a, float(j) * 0.67 + 0.015); var v: = minf(end, float(j + 1) * 0.67 - 0.016)
		if v - u < 0.015: continue
		var tone: = wall_color.lerp(Color("#89989b"), 0.12 + fposmod(float(j) * 0.496, 1.0) * 0.31)
		b.box(Vector3(u, yy - 0.118, - 0.84), Vector3(v, yy + 0.002, 0.539), tone)
		b.limb(Vector3(u + 0.018, yy - 0.122, 0.54), Vector3(v - 0.01, yy - 0.122, 0.54), 0.012, 0.015, Color("#303744"), 4)
		if posmod(j, 4) == 1:
			b.hull(Vector3(u + 0.08, yy - 0.077, 0.55), Vector3(0.11, 0.044, 0.012), Color("#65786c"), j, 5)


func deep_landmark(b: Ink, x: float, y: float, kind: int, mini: bool = false) -> void :
	var o: = Vector3(x * U, - y * U, -4.0)
	var dark: = Color("#3f5265")
	var cut: = Color("#6a7684")
	var size: = 0.62 if mini else 1.0
	var arch: = kind in [0, 1, 4, 6, 7] and not mini
	var widen: = 2.75 if kind in [4, 7] else 1.91
	for side in [-1.0, 1.0]:
		var foot: = o + Vector3(side * widen * size, 0.0, 0.0)
		b.box(foot + Vector3( - 0.55, - 0.38, - 0.44) * size, foot + Vector3(0.55, 0.23, 0.43) * size, cut.darkened(0.16))
		var h: float = 2.8 + float(posmod(kind, 3)) * 0.42 if arch else 1.38 + float(posmod(kind, 4)) * 0.35 + (side + 1.0) * 0.25
		for j in range(ceili(h / 0.54)):
			var shift: = 0.035 * sin(float(j) * 2.07 + side)
			var ww: = 0.34 - 0.012 * float(j)
			b.box(foot + Vector3( - ww + shift, 0.23 + j * 0.54, - 0.29) * size, foot + Vector3(ww + shift, 0.23 + minf(h, (j + 1) * 0.54) - 0.024, 0.3) * size, cut.lerp(dark, fposmod(j * 0.38 + kind * 0.21, 1.0) * 0.82))
		if arch:
			var origin: = foot + Vector3(0.0, 0.23 + h, 0.0)
			for j in range(6 if kind in [1, 4, 7] else 4):
				var a: = float(j) / 6.0 * PI * 0.5; var d: = float(j + 1) / 6.0 * PI * 0.5
				var p: = origin + Vector3( - side * widen * (1.0 - cos(a)), sin(a) * 1.65, 0.0) * size
				var q: = origin + Vector3( - side * widen * (1.0 - cos(d)), sin(d) * 1.65, 0.0) * size
				b.limb(p, q, 0.22 * size, 0.24 * size, cut.lerp(dark, float(j) * 0.07), 6)
		else:
			b.hull(foot + Vector3( - side * 0.68, 0.04, 0.32) * size, Vector3(0.49, 0.25, 0.4) * size, dark, kind + 2, 6)
	var z: = Vector3(0.0, 0.14, 1.14)
	for n in range(3):
		var r: = o + Vector3(-1.2 + float(n) * 1.15, 0.03, 0.18 + 0.2 * sin(kind + n))
		b.hull(r + z, Vector3(0.32, 0.19, 0.18) * size, dark.lightened(n * 0.047), n + kind, 5)


func _landmark(b: Ink, x: float, y: float, kind: int, mini: bool = false) -> void :
	if deep:
		deep_landmark(b, x, y, kind, mini)
		return
	var o: = Vector3(x * U, - y * U - 0.12, -2.4 if mini else -3.2)
	var stone: = Color("#628686"); var cap: = Color("#a5ad89"); var tint: = Color("#548c70")
	var d: float = 0.65 if mini else 1.0
	match posmod(kind, 8):
		0, 7:

			var radius: = 1.53 * d; var core: = o + Vector3(0, radius * 1.03, 0)
			for j in range(13):
				var t: float = lerpf( - 0.13, PI + 0.16, j / 13.0); var s: float = lerpf( - 0.13, PI + 0.16, (j + 1) / 13.0) - 0.013
				if j == 2 and kind == 0: continue
				var v: = Vector3(cos(t), sin(t), 0); var w: = Vector3(cos(s), sin(s), 0)
				var a: = core + v * radius; var e: = core + w * radius
				var b0: = core + v * (radius + 0.25 * d); var b1: = core + w * (radius + 0.25 * d)
				b.quad(a, e, b1, b0, stone.lightened(0.045 * (j % 3)))
				b.quad(b0, b1, b1 - Vector3.BACK * 0.22, b0 - Vector3.BACK * 0.22, cap)
			for sd in [-1.0, 1.0]:
				b.box(o + Vector3(sd * radius - 0.14, - 0.14, - 0.28), o + Vector3(sd * radius + 0.14, radius * 1.03, 0), stone)
				_vine(b, core + Vector3(sd * radius * 0.65, radius * 0.78, 0.05), 0.92 * d, 0.125, kind, tint)
		1, 4:

			for j in range(3):
				var q: = o + Vector3((j - 1) * 0.62 * d, 0, 0.17 * (j % 2))
				var h: float = (1.25 + 0.5 * ((j + kind) % 3)) * d
				b.limb(q, q + Vector3(0.13 * d, h, 0), 0.27 * d, 0.17 * d, stone, 5)
				for k in range(2):
					var g: = q + Vector3(0.035 * d, h * (0.56 + 0.11 * k), 0.19 * d)
					b.limb(g, g + Vector3(0.11 * d, 0.07 * d, 0), 0.008, 0.008, cap, 3)
			b.hull(o + Vector3(0.12, 0.14, 0.27), Vector3(0.99 * d, 0.22 * d, 0.36 * d), tint, 3)
		2, 5:

			for j in range(3):
				var q: = o + Vector3((j - 1) * 1.07 * d, 0, 0)
				var h: = 1.43 * d
				b.box(q + Vector3( - 0.13, - 0.4, - 0.22) * d, q + Vector3(0.13, h, 0.21) * d, stone)
				b.hull(q + Vector3(0, h * d + 0.05, 0), Vector3(0.27, 0.13, 0.26) * d, cap, 1)
				if j != 0: _vine(b, q + Vector3(0.1, h * d, 0.18), h * 0.66, 0.085, j, tint)
			b.box(o + Vector3(-1.45, 1.45 * d, - 0.26) * d, o + Vector3(1.54, 1.64 * d, 0.22) * d, stone)
			for j in range(4):
				b.hull(o + Vector3((j - 1.5) * 0.63, 1.64 * d, 0.02) * d, Vector3(0.46, 0.077, 0.22) * d, tint, j)
		3, 6:

			for sd in [-1.0, 1.0]:
				var st: = o + Vector3(sd * 1.15 * d, - 0.16 * d, 0)
				b.limb(st, st + Vector3( - sd * 0.41, 2.42, - 0.12) * d, 0.175 * d, 0.089 * d, Color("#625e50"), 6)
				b.limb(st + Vector3( - sd * 0.28, 1.71, - 0.09) * d, st + Vector3( - sd * 0.82, 2.47, - 0.03) * d, 0.087 * d, 0.028 * d, Color("#666b53"))
			b.limb(o + Vector3(-1.39, 2.23, - 0.07) * d, o + Vector3(1.38, 2.35, - 0.07) * d, 0.128 * d, 0.1 * d, tint, 6)
			_vine(b, o + Vector3(0.44, 2.32, 0.02) * d, 0.77 * d, 0.11, kind, tint)

func _special(b: Ink, k: String, e: Dictionary) -> void :
	var x: = float(e.get("x", e.get("x0", 0))); var y: = float(e.get("y", 0))
	var o: = Vector3(x * U, - y * U, - 0.34)
	match k:
		"h":
			var a: float = x * U; var z: float = float(e.get("x1", x + 10)) * U; var ct: = maxi(1, roundi((z - a) / 0.145))
			for j in range(ct):
				var v: = Vector3(lerpf(a, z, (j + 0.52) / ct), - y * U, 0.093 + 0.054 * (j % 2))
				var h: = 0.21 + 0.056 * (j % 3)
				b.limb(v - Vector3.UP * 0.022, v + Vector3( - 0.033, h, 0), 0.07, 0.012, Color("#73596d"), 5)
				b.limb(v + Vector3( - 0.025, h * 0.66, 0.001), v + Vector3( - 0.043, h + 0.043, 0.002), 0.027, 0.001, Color("#f3b1a1"), 4)
		"s":

			b.box(o + Vector3( - 0.09, - 0.023, - 0.085), o + Vector3(0.089, 0.48, 0.038), Color("#76908c"))
			b.hull(o + Vector3(0, 0.465, - 0.02), Vector3(0.096, 0.057, 0.076), Color("#aeb69e"), 1, 5)
			var p: = o + Vector3( - 0.045, 0.314, 0.044)
			b.limb(p, p + Vector3(0.07, 0.048, 0), 0.009, 0.009, Color("#ffdfa1"), 3)
			b.limb(p + Vector3(0.07, 0.048, 0), p + Vector3(0, 0.086, 0), 0.009, 0.009, Color("#ffdfa1"), 3)
		"c":
			b.box(o + Vector3( - 0.18, - 0.04, - 0.13), o + Vector3(0.18, 0.055, 0.15), Color("#74888a"))
			b.limb(o, o + Vector3(0.011, 0.72, 0), 0.051, 0.027, Color("#87795b"))
			b.limb(o + Vector3( - 0.11, 0.66, 0), o + Vector3(0.15, 0.66, 0), 0.019, 0.02, Color("#b49d62"))
			b.quad(o + Vector3(0.018, 0.648, 0), o + Vector3(0.147, 0.643, 0), o + Vector3(0.158, 0.392, 0.017), o + Vector3(0.058, 0.447, 0.02), Color("#e8c67d"))
			b.hull(o + Vector3(0.006, 0.748, 0), Vector3(0.06, 0.093, 0.057), Color("#e8dfac"), 1, 6)
		"e":

			var gate: = o + Vector3(0, 0, - 0.38); var st: = Color("#586f79")
			for dir in [-1.0, 1.0]:
				var q: = gate + Vector3(dir * 0.76, 0, 0)
				b.box(q + Vector3( - 0.17, - 0.08, - 0.28), q + Vector3(0.17, 1.53, 0.13), st)
				for j in range(4):
					b.box(q + Vector3( - 0.175, j * 0.34 + 0.05, - 0.29), q + Vector3(0.175, j * 0.34 + 0.075, 0.139), Color("#819791"))
				b.limb(q + Vector3(0, 1.42, 0), gate + Vector3(dir * 0.21, 2.03, 0), 0.19, 0.14, st.lightened(0.1), 5)
				_vine(b, q + Vector3(dir * 0.05, 1.52, 0.14), 0.59, 0.069, 1, Color("#77946f"))
			b.hull(gate + Vector3(0, 2.02, - 0.02), Vector3(0.29, 0.21, 0.23), Color("#adb09a"), 1, 6)
			b.hull(gate + Vector3(0, 1.972, 0.18), Vector3(0.068, 0.094, 0.036), Color("#ffe19a"), 2, 4)
		"land": _landmark(b, x, y, int(e.type))

func _build_chunk(key: Vector3i) -> MeshInstance3D:
	var b: = Ink.new()
	for row in bins[key]:
		if row[0] == "p":
			_platform(b, row[1], row[2], row[3], row[4], row[5], row[6], row[7])

			if row[4] == "floor" and row[2] - row[1] > 125.0 and posmod(key.x + 2 * key.y, 4) == 1:
				_landmark(b, lerpf(row[1], row[2], 0.67), row[3], posmod(key.x * 3 + key.y, 8), true)
		else: _special(b, row[0], row[1])
	return attach_mesh(self, b.to_mesh(mat))

func _set_zone(q: Vector2i, layers: Array) -> void :
	for key in shown:
		if cache.has(key): cache[key].visible = false
	shown.clear()
	for dx in range(-1, 2):
		for dy in range(-2, 3):
			for layer in layers:
				var k: = Vector3i(q.x + dx, q.y + dy, layer)
				if not bins.has(k): continue
				if not cache.has(k): cache[k] = _build_chunk(k)
				cache[k].visible = true;shown.append(k)
	if cache.size() > 65:
		for k in cache.keys():
			if not shown.has(k):
				cache[k].queue_free();cache.erase(k)
			if cache.size() < 43: break

func section_sun(index: int) -> Color:
	if deep:
		return Color("#d8ddf1").lerp(Color("#c0c3e2"), 0.61 * float(posmod(index, 4)) / 3.0)
	return Color("#fff4ca").lerp(Color("#ffdbad"), 0.58 * float(posmod(index, 4)) / 3.0)



func atmosphere_at(cx: float) -> Dictionary:
	var sections: Array = data.sections
	var idx: = 0
	for i in range(1, sections.size()):
		var boundary: float = sections[i].x
		if cx < boundary - BLEND_RADIUS: break
		if cx < boundary + BLEND_RADIUS:
			var blend: = smoothstep(boundary - BLEND_RADIUS, boundary + BLEND_RADIUS, cx)
			return {"canopy": lerpf(float(i - 1), float(i), blend) / 7.0, "sun": section_sun(i - 1).lerp(section_sun(i), blend)}
		idx = i
	return {"canopy": float(idx) / 7.0, "sun": section_sun(idx)}

func paint(cx: float, cy: float, tick: int, platforms: Array, _lane: int = 0) -> void :
	if sky_plane == null: return
	var x: = cx * U; var y: = - cy * U; var tm: = float(tick) / 60.0
	var q: = Vector2i(floori(cx / CX), floori(cy / CY))
	if q != seen_zone:
		seen_zone = q
		_set_zone(q, [0])
	var atm: = atmosphere_at(cx)
	var sky: float = atm.canopy
	var sun: Color = atm.sun
	if absf(sky - displayed_canopy) > 1e-05:
		displayed_canopy = sky
		sky_mat.set_shader_parameter("canopy", sky)
	if not sun.is_equal_approx(displayed_sun):
		displayed_sun = sun
		active_sun.light_color = sun
	sky_plane.position = Vector3(x, y - 18.0 * TILT, -18)
	sky_mat.set_shader_parameter("drift", x * 0.019)
	shafts.position = Vector3(x, y - 1.5 * TILT, -1.5)
	shaft_mat.set_shader_parameter("drift", x * 0.017 + sin(tm * 0.14) * 0.006)
	shaft_mat.set_shader_parameter("time_tick", tm * 0.29)
	var vv: float = sin(cy * TAU / 192.0) * 30.56
	var anchor_y: = y + vv * U * 0.28
	for i in range(planes.size()):
		var band: Dictionary = planes[i]
		var factor: float = [0.11, 0.25, 0.56, 1.11][i]; var z: float = [-12.0, -8.4, -4.55, 1.63][i]
		var wx: = x * factor; var step: = floori(wx / 10.0)
		for j in range(5):
			var jx: = step + j - 2; var node: MeshInstance3D = band.draw[j]
			if step != band.last:
				node.mesh = band.bank[posmod(jx, 4)]
			node.position = Vector3(x + (jx * 10.0 - wx), anchor_y + z * TILT, z)
		band.last = step
	for pair in movers:
		var f: Dictionary = platforms[pair[0]] if int(pair[0]) < platforms.size() else {}
		if f.is_empty(): continue
		var nd: MeshInstance3D = pair[1]
		nd.visible = absf(float(f.x0) - cx) < 370.0 and absf(float(f.y) - cy) < 173.0
		if nd.visible: nd.position = Vector3(float(f.x0) * U, - float(f.y) * U, 0)
	pollen.position = Vector3(x, y, - 0.6)
	for i in range(24):
		var xx: = fposmod(i * 3.733 + tm * (0.07 + 0.022 * (i % 4)) - x * 0.43, 15.0) - 7.5
		var yy: = fposmod(i * 1.277 - tm * (0.095 + 0.025 * (i % 3)), 7.0) - 3.5
		var spin: = tm * 0.72 + i
		var tr: = Transform3D(Basis(Vector3.BACK, sin(spin) * 0.61).scaled(Vector3(1.0 + 0.25 * sin(spin), 0.81 + 0.2 * cos(spin), 1.0)), Vector3(xx + sin(spin) * 0.17, yy, cos(i * 2.1) * 0.93))
		pollen.multimesh.set_instance_transform(i, tr)

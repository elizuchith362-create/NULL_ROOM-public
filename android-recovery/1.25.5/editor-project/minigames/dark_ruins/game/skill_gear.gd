extends Node3D

const Pose = preload("res://minigames/dark_ruins/game/skill_pose_data.gd")
const U: = 0.035
var shield: MeshInstance3D
var wings: Array[MeshInstance3D] = []
var last_clock: = -1
var opening: = 0.0
var recoil: = 0.0
var last_blocks: = 0

func face_tri(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ink: Color) -> void :
	for v in [a, b, c]:
		s.set_color(ink)
		s.add_vertex(v)

func quad(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ink: Color) -> void :
	face_tri(s, a, b, c, ink)
	face_tri(s, a, c, d, ink)

func build(s: SurfaceTool, rough: float) -> MeshInstance3D:
	s.generate_normals()
	var node: = MeshInstance3D.new()
	node.mesh = s.commit()
	var mat: = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = rough
	mat.disable_receive_shadows = true
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

func make_shield() -> MeshInstance3D:
	var s: = SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	s.set_smooth_group(-1)
	var edge: = PackedVector2Array([Vector2( - 0.9, 0.67), Vector2( - 0.64, 0.98), Vector2(0, 0.91), Vector2(0.64, 0.98), Vector2(0.9, 0.67), Vector2(0.77, - 0.21), Vector2(0.53, - 0.66), Vector2(0, -1.04), Vector2( - 0.53, - 0.66), Vector2( - 0.77, - 0.21)])
	var rim: = Color("#b09a7b")
	var center: = Vector3(0, 0.1, 0.32)
	var panel: = [Color("#5c4a44"), Color("#635145"), Color("#684e42"), Color("#5b4440"), Color("#4e3a37")]
	for i in edge.size():
		var j: = (i + 1) % edge.size()
		var a: = Vector3(edge[i].x, edge[i].y, 0.03)
		var b: = Vector3(edge[j].x, edge[j].y, 0.03)
		var ai: = Vector3(a.x * 0.83, a.y * 0.86, 0.125)
		var bi: = Vector3(b.x * 0.83, b.y * 0.86, 0.125)
		var back_a: = Vector3(a.x * 0.94, a.y * 0.96, - 0.29)
		var back_b: = Vector3(b.x * 0.94, b.y * 0.96, - 0.29)
		quad(s, b, a, back_a, back_b, Color("#5a443a"))
		quad(s, a, b, bi, ai, rim.lightened(0.1) if i in [0, 1, 2, 8, 9] else rim.darkened(0.26))
		face_tri(s, ai, bi, center, panel[i % 5])
		face_tri(s, back_b, back_a, Vector3(0, 0, - 0.33), Color("#443332"))
		var stud: = (a + b) * 0.5 * Vector3(0.91, 0.92, 0.0)
		stud.z = 0.12
		for j2 in 4:
			var a2: = TAU * float(j2) / 4.0
			var b2: = a2 + PI * 0.5
			face_tri(s, stud + Vector3(cos(a2) * 0.046, sin(a2) * 0.045, 0), stud + Vector3(cos(b2) * 0.046, sin(b2) * 0.045, 0), stud + Vector3(0, 0, 0.06), rim.lightened(0.2 - 0.085 * j2))
	for i in 12:
		var a: = TAU * float(i) / 12.0
		var b: = a + TAU / 12.0
		face_tri(s, center + Vector3(cos(a) * 0.23, sin(a) * 0.22, - 0.028), center + Vector3(cos(b) * 0.23, sin(b) * 0.22, - 0.028), Vector3(0, 0.1, 0.51), Color("#9d8881").lerp(rim, 0.35 + 0.24 * sin(a)))
	return build(s, 0.54)

func feather(s: SurfaceTool, base: Vector3, tip: Vector3, width: float, dark: Color, light: Color, curve: float) -> void :
	var flight: = (tip - base).normalized()
	var across: = Vector3( - flight.y, flight.x, 0.0).normalized()
	var left: = base
	var right: = base
	var shaft: = base
	for ring in range(1, 10):
		var t: = float(ring) / 9.0
		var bell: = sin(t * PI)
		var mid: = base.lerp(tip, t) + across * curve * bell + Vector3(0, 0, bell * 0.56)
		var span: = width * 0.5 * pow(maxf(0.0, bell), 0.66) * lerpf(1.1, 0.5, t)
		var a: = mid + across * span
		var b: = mid - across * span * 0.86

		var crest: = mid + Vector3(0, 0, bell * 0.31)
		for tri: Array in [[left, a, crest], [left, crest, shaft], [shaft, crest, b], [shaft, b, right]]:
			for v: Vector3 in tri:
				var at: = clampf((v - base).dot(flight) / base.distance_to(tip), 0.0, 1.0)
				var cross: = (v - base.lerp(tip, at)).dot(across)
				var value: = lerpf(0.62, 0.99, at) + 0.064 * clampf(cross - width * 0.045, -2.0, 2.0)
				s.set_color(dark.lerp(light, clampf(value - 0.26 * pow(clampf(absf(cross) / maxf(1.0, width * 0.49), 0.0, 1.0), 3.0), 0.0, 1.0)))
				s.add_vertex(v)
		left = a;right = b;shaft = crest



var feather_shader: Shader
func feather_material() -> ShaderMaterial:
	if feather_shader == null:
		feather_shader = Shader.new()
		feather_shader.code = "\nshader_type spatial;\nrender_mode cull_disabled, shadows_disabled;\nuniform float bend = 0.0;\nvoid vertex() {\n\tfloat t = smoothstep(10.0, 56.0, VERTEX.x);\n\tVERTEX.y += t * bend;\n}\nvoid fragment() {\n\tALBEDO = COLOR.rgb;\n\tROUGHNESS = 0.91;\n}"











	var mat: = ShaderMaterial.new()
	mat.shader = feather_shader
	return mat

func make_wing(far: bool) -> MeshInstance3D:
	var s: = SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	s.set_smooth_group(-1)
	var dark: = Color("#413d50") if far else Color("#595060")
	var leading: = Color("#827b87") if far else Color("#b5a89b")
	var tips: = [
		Vector3(52, 30, -1), Vector3(54, 22, -1.2), Vector3(53, 14, -1.5), Vector3(49, 7, -1.7), 
		Vector3(44, 0, -1.8), Vector3(38, -5, -1.7), Vector3(32, -9, -1.5), Vector3(26, -12, -1.1), 
		Vector3(20, -13, - 0.65), Vector3(14, -12, - 0.2), Vector3(8, -10, 0.3)]
	var bases: = [
		Vector3(30, 20, 0), Vector3(30, 18, 0.2), Vector3(28, 16, 0.4), Vector3(25, 14, 0.7), Vector3(22, 12, 0.7), 
		Vector3(18, 10, 0.7), Vector3(15, 9, 0.8), Vector3(12, 7, 0.8), Vector3(9, 5, 0.9), Vector3(6, 4, 1.0), Vector3(2, 3, 1.2)]
	var surface: = [Vector3(-3, -3, 1.9), Vector3(3, 8, 1.9), Vector3(13, 17, 1.9), Vector3(25, 23, 1.7), Vector3(36, 24, 1.2), Vector3(42, 23, 0.2), Vector3(32, 10, 1.4), Vector3(19, -1, 1.4), Vector3(10, -4, 1.6)]
	for i in surface.size():
		face_tri(s, surface[i], surface[(i + 1) % surface.size()], Vector3(15, 9, 2.4), dark.lerp(leading, 0.7))
	for i in range(10, -1, -1):
		feather(s, bases[i], tips[i], 9.2 if i < 6 else 7.2, dark, leading.lerp(dark, 0.031 * i), 2.4)
	for i in range(10, -1, -1):
		var a: Vector3 = bases[i] + Vector3(-1.0, 2.4, 1.36)
		var b: Vector3 = a.lerp(tips[i], 0.55) + Vector3(0, 0, 1.7)
		feather(s, a, b, 7.7 if i < 5 else 6.8, dark, leading.lightened(0.045), 1.0)
	for i in range(6, -1, -1):
		var a: = Vector3(i * 4.0, 2.3 + i * 2.38, 3.1)
		feather(s, a, a + Vector3(9.1, -6.2, 0.48), 6.9, dark, leading, 1.3)
	var wing: = build(s, 0.91)
	wing.material_override = feather_material()
	wing.extra_cull_margin = 0.5
	return wing

func _ready() -> void :
	shield = make_shield()
	wings = [make_wing(true), make_wing(false)]
	reset()

func reset() -> void :
	last_clock = -1
	opening = 0.0
	recoil = 0.0
	last_blocks = 0
	shield.hide()
	for f in wings: f.hide()

func world(eye: Camera3D, root: Vector3, xy: Vector2, depth: float) -> Vector3:
	return root + eye.global_basis * Vector3(xy.x, - xy.y, depth) * U

func update_gear(run, bank, eye: Camera3D, pack: Vector3) -> void :
	var p: Dictionary = run.p
	var steps: = maxi(0, int(run.clock) - last_clock) if last_clock >= 0 else 1
	last_clock = int(run.clock)
	if bank.blocked != last_blocks: recoil = 1.0
	last_blocks = bank.blocked
	var alive: bool = p.hp > 0 and p.state != "hurt"
	var facing: = float(p.face)
	var screen: = eye.global_basis.orthonormalized()
	var clip: Dictionary = p.get("skill_pose", {})
	var q: = float(clip.get("progress", 0.0))
	shield.visible = alive and clip.get("name", "") == "shield" and q > 0.055 and q < 0.995
	if shield.visible:


		var grip: = Pose.world_socket(p, "hands", Vector2(10.0, -17.0)) - Pose.world_socket(p, "pins", Vector2(0.0, -26.0))
		var mount: = pack + Vector3(0.0, 0.0, 0.012)
		var raised: = smoothstep(0.055, 0.41, q) * (1.0 - smoothstep(0.85, 0.995, q))

		var extent: = lerpf(0.15, 1.0, raised)
		shield.position = world(eye, mount, grip + Vector2(facing * (3.0 - recoil * 2.0), 4.4) * extent, 3.4 + raised * 0.6)
		shield.basis = screen * Basis(Vector3.UP, facing * (0.77 - raised * 0.43 + recoil * 0.52)) * Basis(Vector3.BACK, facing * lerpf(0.59, - 0.16, raised))
		shield.scale = Vector3(10.6, 16.5, 4.8) * U * extent
	recoil = move_toward(recoil, 0.0, float(steps) * 0.092)


	var elapsed: = float(bank.wing_clock)
	var closing: = float(bank.WING_COOLDOWN - int(bank.cooldowns.get("wings", 0)))
	var fold: = smoothstep(0.0, float(bank.WING_FOLD_TICKS), closing) if bank.flight == 0 else 0.0
	opening = smoothstep(0.0, float(bank.WING_OPEN_TICKS), elapsed + 1.0) * (1.0 - fold)
	for i in 2:
		var node: = wings[i]
		node.visible = opening > 0.014 and alive
		if not node.visible: continue
		var near: = i == 1
		var theta: = TAU * (elapsed - float(bank.WING_DOWNSTROKE) - (0.0 if near else 0.8)) / float(bank.WING_BEAT_PERIOD)
		var lift: = - sin(theta)
		var flex: = cos(theta)


		var dir: = - facing
		var seam: = Vector2(facing * ( - 0.8 if near else 0.35), 1.45 if near else 0.45)
		node.position = world(eye, pack, seam, -2.9 if near else -6.1)
		var angle: = (0.1 + 0.19 * lift) if near else (0.385 + 0.17 * lift)
		var pitch: = lerpf( - 0.32, angle, smoothstep(0.04, 0.9, opening))
		var yaw: = 0.28 - 0.07 * flex if near else 0.82 - 0.06 * flex
		var span: = 0.09 + 0.91 * opening
		var fan: = 0.045 + 0.955 * smoothstep(0.08, 1.0, opening)
		var size: = U * (0.58 if near else 0.53)
		node.basis = screen * Basis(Vector3.BACK, dir * pitch) * Basis(Vector3.UP, dir * yaw) * Basis.from_scale(Vector3(dir * span, fan, 1.0) * size)
		(node.material_override as ShaderMaterial).set_shader_parameter("bend", 4.2 * flex * opening - 5.6 * (1.0 - opening))

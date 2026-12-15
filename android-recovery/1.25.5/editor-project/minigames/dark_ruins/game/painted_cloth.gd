extends RefCounted


const UNIT: = 0.035
const LONG: = 13
const ACROSS: = 5
var cloth: = Vector2(-5.4, 23.1)
var motion: = Vector2.ZERO
var max_forward: = -100.0
var mesh: = ArrayMesh.new()
var texture: Texture2D
var mat: StandardMaterial3D
var echo_mat: StandardMaterial3D
var old_face: = 1
var old_vx: = 0.0
var old_pos: = Vector2.ZERO
var old_tick: = -1
var points: = PackedVector3Array()
var uv: = PackedVector2Array()
var indices: = PackedInt32Array()
func setup(tex: Texture2D) -> void :
	texture = tex
	mat = make_mat(Color.WHITE)
	echo_mat = make_mat(Color(0.82, 0.4, 0.35, 0.085))
	points.resize(LONG * ACROSS)
	for row in LONG:
		for col in ACROSS:
			uv.append(Vector2(float(col) / float(ACROSS - 1), float(row) / float(LONG - 1)))
			if row < LONG - 1 and col < ACROSS - 1:
				var n: = row * ACROSS + col
				indices.append_array([n, n + ACROSS, n + 1, n + 1, n + ACROSS, n + ACROSS + 1])
func make_mat(tint: Color) -> StandardMaterial3D:
	var m: = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_texture = texture
	m.albedo_color = tint
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.disable_receive_shadows = true
	return m
func paint(p: Vector2, vx: float, d: int, st: String, phase: int, g: bool, tick: int, hang_limit: float = INF, tuck: float = 0.0, resting: bool = false, aim_bend: float = 0.0) -> bool:
	if texture == null: return false
	if old_tick == tick: return false
	var dt: = clampi(tick - old_tick, 1, 5)
	if tick < old_tick or p.distance_to(old_pos) > 160.0:
		cloth = Vector2(-5.4, 23.1);motion = Vector2.ZERO;old_face = d;old_vx = 0.0
	var speed: = clampf(absf(vx) / 2.6, 0.0, 1.0)
	if old_face != d:
		cloth.x = minf(2.7, - cloth.x * 0.26);motion.x = clampf( - motion.x * 0.33, -1.0, 1.0)



	var brake: = (old_vx - vx) * d
	if old_vx * d > 0.3 and brake > 0.14 and old_face == d and g:
		motion.x += minf(brake, 1.1) * 1.35
	var expect: = Vector2(lerpf(-5.4, -26.0, speed), lerpf(23.1, 8.0, speed))
	match st:
		"takeoff", "rise": expect = Vector2(lerpf(-7.8, -21.0, speed), lerpf(16.2, 9.0, speed))
		"fall": expect = Vector2(-6.1 - speed * 10.3, 17.2 - speed * 3.1)
		"land": expect += Vector2(2.0, -3.0)
		"attack": expect += Vector2(-2.2, 1.1)
		"hurt": expect += Vector2(-6.6, -4.4)
		"dead": expect = Vector2(-16.0, 9.5)
	if not g and st not in ["dead", "attack"]:
		expect.x = maxf(-22.0, expect.x)
		expect.y = maxf(8.8, expect.y)
	if tuck > 0.0: expect = expect.lerp(Vector2(-9.3, 6.9), tuck)
	if resting: expect = Vector2(-16.0, 7.0)
	for j in dt:
		motion = (motion + (expect - cloth) * 0.137) * 0.746
		cloth += motion
		cloth.y = minf(cloth.y, 24.3)
	max_forward = maxf(max_forward, cloth.x)
	old_tick = tick;old_pos = p;old_face = d;old_vx = vx
	var wing: = cloth
	if not g and st not in ["dead", "attack"]:
		wing = Vector2(maxf(wing.x, -23.0), maxf(wing.y, 5.8))
	if tuck > 0.0: wing = wing.lerp(Vector2(-8.7, 5.8), tuck)
	if resting: wing = Vector2(clampf(wing.x, -18.0, -12.0), minf(wing.y, hang_limit * 0.78))
	if wing.length() < 3.6: wing = wing.normalized() * 3.6
	var curl: = st == "fall"
	var run_wave: = float(tick) * (0.109 + speed * 0.084)
	var root: = Vector2.ZERO
	for row in LONG:
		var t: = row / float(LONG - 1)
		var bend: = -2.25 * sin(t * PI) + sin(run_wave - t * 2.1) * 0.66 * pow(t, 1.55)
		var flutter: = Vector2(bend, 0.84 * sin(PI * t + run_wave) * pow(t, 1.7))
		if curl: flutter += Vector2(-2.65 * sin(t * PI), -1.4 * pow(t, 4.0) + 1.25 * sin(t * PI))


		if not g and st in ["takeoff", "rise"]:
			flutter.y += 2.3 * sin(t * PI) + 2.4 * pow(t, 2.0)
		if tuck > 0.0: flutter.y += 2.0 * tuck * sin(t * PI)
		var centre: = root + wing * t + flutter
		var tangent: = wing + Vector2(-2.25 * PI * cos(t * PI), sin(PI * t + run_wave) * (0.85 * t) + 0.35)
		if aim_bend > 0.0:


			var back: = Vector2(-10.4, -2.4)
			var waist: = Vector2(-17.6, 1.45)
			var hem: = Vector2(-18.35, 13.45 if g else 11.25)
			var u: = 1.0 - t
			var laid: = back * (3.0 * u * u * t) + waist * (3.0 * u * t * t) + hem * t * t * t
			var along: = back * (3.0 * u * u) + (waist - back) * (6.0 * u * t) + (hem - waist) * (3.0 * t * t)
			centre = centre.lerp(laid + flutter * 0.32, aim_bend)
			tangent = tangent.lerp(along, aim_bend)
		var across: = Vector2( - tangent.y, tangent.x).normalized()
		if absf(tangent.x) + absf(tangent.y) < 0.1: across = Vector2(-1.0, 0.0)
		var width: = lerpf(5.4, 12.2, smoothstep(0.0, 0.83, t)) * (1.0 - speed * 0.1 * t) * (1.0 - tuck * 0.43 * t)
		if st == "dead": width *= lerpf(0.98, 0.7, t)
		for col in ACROSS:
			var f: = 2.0 * float(col) / float(ACROSS - 1) - 1.0
			var pt: = centre + across * width * 0.5 * f
			if is_finite(hang_limit):
				var room: = maxf(hang_limit, 0.0)


				var seam: = room - minf(1.2, room)
				if pt.y > seam:
					pt.y = seam + (room - seam) * (1.0 - exp( - (pt.y - seam) / 1.2))
			var depth: = sin(PI * (f + 0.35)) * sin(t * PI) * 0.26
			points[row * ACROSS + col] = Vector3(pt.x * d, - pt.y, depth) * UNIT
	var arr: = [];arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = points
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = indices
	mesh.clear_surfaces()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return true

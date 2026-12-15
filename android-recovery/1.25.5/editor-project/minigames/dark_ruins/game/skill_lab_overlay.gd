extends Control
var arena: Node
var view: Camera3D
var run
var bank
var cine_font: Font
var heading: Font
const Pose = preload("res://minigames/dark_ruins/game/skill_pose_data.gd")
const U: = 0.035
const CREAM: = Color("#f4dfba")
const ICE: = Color("#b9eaf9")
const VIOLET: = Color("#d4b5f4")
const FIRE: = Color("#ffab69")
const RAGE: = Color("#f35e72")
func to_screen(v: Vector2) -> Vector2: return view.unproject_position(Vector3(v.x * U, - v.y * U, 0.18))


func bow_screen_origin(feet: Vector2, rail: Vector2) -> Vector2:
	var basis: = view.global_basis
	var offset: Vector2 = (rail - feet) * U
	var foot: = Vector3(feet.x * U, - feet.y * U, 0.024)
	return view.unproject_position(foot + basis.x * offset.x - basis.y * offset.y)

func current_bow_screen_origin() -> Vector2:
	return bow_screen_origin(Vector2(run.p.x, run.p.y), Pose.crossbow_muzzle(run.p))

func orbit(at: Vector2, r: float, col: Color, width: float = 1.0, squash: float = 0.48, spin: float = 0.0) -> void :
	for j in 4:
		var path: = PackedVector2Array()
		for i in 12:
			var angle: = j * PI * 0.5 + float(i) * 0.11 + spin
			path.append(at + Vector2(cos(angle) * r, sin(angle) * r * squash))
		draw_polyline(path, col, width, false)
func glimmer(at: Vector2, r: float, col: Color) -> void :
	draw_circle(at, r * 2.2, Color(col, 0.08 * col.a))
	draw_circle(at, r * 1.5, Color(col, 0.22 * col.a))
	draw_colored_polygon(PackedVector2Array([at + Vector2(0.0, - r * 1.9), at + Vector2(r, 0), at + Vector2(0.0, r * 1.9), at - Vector2(r, 0)]), col)
func flurry(at: Vector2, col: Color, t: float, face: int) -> void :
	for j in 10:
		var a: = TAU * float(j) * 0.618
		var d: = Vector2(cos(a), sin(a))
		var stream: = at + d * (7.0 + t * (25.0 + j * 2.0)) + Vector2(t * 8.0 * face, - t * 13.0)
		glimmer(stream, lerpf(2.3, 0.9, t), Color(col, 1.0 - t))
func hemp(grip: Vector2, end: Vector2, slack: float, age: float, face: float, latched: bool, opacity: float) -> void :
	var span: = grip.distance_to(end)
	if span < 2.0: return
	var samples: = maxi(8, ceili(span / 5.0))
	var path: = PackedVector2Array()
	for j in samples + 1:
		var t: = float(j) / float(samples)
		var bend: = sin(t * PI)
		path.append(grip.lerp(end, t) + Vector2(face * slack * sin(age * 0.35 - t * 4.0) * bend, slack * bend))
	draw_polyline(path, Color(Color("#201918"), opacity), 5.1, false)
	draw_polyline(path, Color(Color("#856749"), opacity), 3.4, false)

	for j in range(1, samples):
		var a: = path[j]
		var d: = (path[j + 1] - path[j - 1]).normalized()
		var n: = Vector2( - d.y, d.x)
		draw_line(a - n * 1.25 - d * 0.95, a + n * 1.25 + d * 0.95, Color(Color("#cfaa78"), opacity), 1.18, false)
	var hook: = Vector2.UP if latched else (path[-1] - path[-2]).normalized()
	var fn: = Vector2( - hook.y, hook.x)
	draw_line(end - hook * 6.0, end + hook * 2.4, Color(Color("#252626"), opacity), 4.2, false)
	draw_line(end - hook * 6.0, end + hook * 2.4, Color(Color("#a69b88"), opacity), 2.2, false)
	for side in [-1.0, 1.0]:
		var prong: = PackedVector2Array([end + hook * 2.0, end + fn * side * 3.5, end + fn * side * 4.6 - hook * 3.3])
		draw_polyline(prong, Color(Color("#2d2929"), opacity), 3.2, false)
		draw_polyline(prong, Color(Color("#827f78"), opacity), 1.7, false)

func rope_palm() -> Vector2:
	var shift: = Vector2(0.0, - float(bank.rope_lift))
	var feet: = Vector2(run.p.x, run.p.y) + shift
	var hand: = Pose.world_socket(run.p, "hands", Vector2(3.0, -28.0)) + shift
	return bow_screen_origin(feet, hand)

func render_rope() -> void :
	var r: Dictionary = bank.rope_visual
	if r.is_empty(): return
	var grip: = rope_palm()
	var age: = float(r.age)
	var length: = 0.0
	var slack: = 0.0
	var target: Vector2
	if not bank.anchor.is_empty():
		target = bank.anchor.at
		length = 1.0
		slack = 0.65 + 3.1 * exp( - age * 0.43)
	else:
		target = r.at
		match r.phase:
			"cast":
				length = smoothstep(0.0, 8.0, age)
				slack = 6.0 + sin(age * 0.49) * 3.0
			"release", "miss":
				length = 1.0 - smoothstep(0.0, 15.0, age)
				slack = 5.0 + age * 0.65


	var latched: bool = r.phase == "tight"
	var target_screen: = view.unproject_position(Vector3(target.x * U, - target.y * U, 0.31))
	var at: = grip.lerp(target_screen, length)
	var opacity: = 1.0
	if latched:
		opacity = smoothstep(0.0, 10.0, grip.y - at.y)
	elif r.phase in ["release", "miss"]:
		at.y += age * 0.72 * length
		opacity = 1.0 - smoothstep(7.0, 15.0, age)

		if r.phase == "release": opacity *= smoothstep(0.0, 10.0, grip.y - target_screen.y)
	if opacity < 0.02: return
	if latched and bool(r.get("virtual", false)):
		var ring: = Color(0.85, 0.74, 0.57, 0.73 * opacity)
		draw_arc(target_screen, 5.0, 0.0, TAU, 12, ring, 1.2, false)
		draw_circle(target_screen, 1.8, ring, true, -1.0, false)
	var edge: = minf(grip.distance_to(at) * 0.34, 5.6 * Pose.GAME_PIXELS_PER_ART_PIXEL * get_viewport_rect().size.x / 260.0)
	hemp(grip.move_toward(at, edge), at, slack, age, float(run.p.face), latched, opacity)

func _draw() -> void :
	if view == null or run == null or bank == null: return
	var p: = to_screen(Vector2(run.p.x, run.p.y - 18.0))
	for e: Dictionary in bank.effects:
		var at: = bow_screen_origin(e.launch_feet, e.at) if e.has("launch_feet") else to_screen(e.at)
		var t: = 1.0 - float(e.time) / float(e.max)
		var ink: = CREAM
		match str(e.kind):
			"fireball": ink = FIRE
			"rage": ink = RAGE
			"rewind", "rope", "wings": ink = VIOLET
			"shield", "double_jump", "wall_jump", "downslash": ink = ICE
		if e.kind in ["rage", "wings"] or (e.kind == "shield" and e.max == 18): continue
		flurry(at, ink, t, e.face)
		orbit(at, 8.0 + t * 35.0, Color(ink, (1.0 - t) * 0.66), 1.4, 0.43, t * 1.8)
		if e.kind == "downslash" and t < 0.45:
			draw_line(at - Vector2(0.0, 32.0), at + Vector2(0, 13.0), Color(ICE, 1.0 - t * 2.0), 4.2, false)
	for b: Dictionary in bank.bolts:

		var origin: Vector2 = b.origin
		var shift: = bow_screen_origin(b.launch_feet, origin) - to_screen(origin)
		var at: = to_screen(b.at) + shift
		var travel: Vector2 = b.at - origin
		var length: = minf(travel.length(), 15.0 if b.kind == "crossbow" else 12.0)
		var before: = to_screen(b.at - travel.normalized() * length) + shift
		if b.kind == "crossbow":
			var axis: = (at - before).normalized()
			if length > 0.0:
				draw_line(before, at, Color("#776651"), 3.0, false)
				draw_line(before, at, CREAM, 1.35, false)
				var normal: = axis.orthogonal()
				draw_colored_polygon(PackedVector2Array([at, at - axis * 4.0 + normal * 1.45, at - axis * 4.0 - normal * 1.45]), Color("#efe5ce"))
			else:
				draw_circle(at, 1.45, CREAM)
		else:
			draw_line(before, at, Color(FIRE, 0.22), 11.0, false)
			draw_line(before, at, FIRE, 3.0, false)
			glimmer(at, 6.0, FIRE)
	if bank.aiming and run.p.has("bow_variant"):
		var barrel: = Pose.crossbow_muzzle(run.p)
		var screen_barrel: = current_bow_screen_origin()
		var end: = screen_barrel + to_screen(barrel + bank.aim * 112.0) - to_screen(barrel)
		draw_dashed_line(screen_barrel, end, Color(CREAM, 0.65), 1.5, 5.0)
		draw_arc(end, 8.0, 0.0, TAU, 30, CREAM, 1.4, false)
		draw_line(end - Vector2(12.0, 0.0), end + Vector2(12.0, 0.0), CREAM, 1.0, false)
	render_rope()
	if not bank.mark.is_empty():
		var v: Vector2 = bank.mark.at
		var a: = to_screen(v)
		draw_line(a, a - Vector2(0.0, 28.0), Color(ICE, 0.65), 2.0, false)
		orbit(a, 15.0, Color(ICE, 0.8), 1.25, 0.44, float(run.clock) * 0.036)
		glimmer(a - Vector2(0.0, 23.0), 4.0, ICE)
	if bank.roll > 0:
		var a: = p + Vector2( - bank.roll_dir * 20, 17)
		for i in 4: draw_line(a - Vector2(i * 7.0, i * 2.0), a + Vector2(19.0, - i), Color(ICE, 0.58 - i * 0.12), 1.8, false)
	if bank.rail != 0:
		glimmer(p + Vector2(bank.rail * 9.0, -6.0), 3.0, ICE)
	if bank.plunge:
		var a: = p + Vector2(9.0 * run.p.face, 16.0)
		draw_line(a - Vector2(2.0, 29.0), a + Vector2(0.0, 16.0), ICE, 3.0, false)
	if arena == null: return
	var data: Array = arena.DECK[arena.clip]
	var margin: = 36.0
	var top: = 17.0
	draw_rect(Rect2(0, 0, size.x, 122), Color(0.025, 0.045, 0.06, 0.9))
	draw_line(Vector2(margin, top + 98), Vector2(size.x - margin, top + 98), Color(CREAM, 0.29), 1)
	draw_string(heading, Vector2(margin, top + 23), "DARK RUINS  /  技能试验场", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, CREAM)
	draw_string(cine_font, Vector2(margin, top + 64), str(data[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color("#f1eddf"))
	draw_string(cine_font, Vector2(margin + 209, top + 62), str(data[2]), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color("#b9cbd2"))
	draw_string(heading, Vector2(size.x - 184, top + 25), "%02d  /  %02d" % [arena.clip + 1, arena.DECK.size()], HORIZONTAL_ALIGNMENT_CENTER, 143.0, 22, CREAM)
	draw_rect(Rect2(0, size.y - 57, size.x, 57), Color(0.025, 0.045, 0.06, 0.9))
	draw_string(cine_font, Vector2(margin, size.y - 23.0), "研发演示 · 正式关卡未启用", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("#b9cbd2"))
	for j in 5:
		var x: = size.x - 361.0 + j * 15.0
		draw_circle(Vector2(x, size.y - 29.0), 4.5, RAGE if j < int(run.p.hp) else Color("#364451"))
	for j in mini(bank.ward, 4):
		glimmer(Vector2(size.x - 278.0 + j * 12.0, size.y - 29.0), 3.0, ICE)
	var key: String = str(data[0])
	var label: = "技能就绪"
	if key == "shield" and bank.blocked > 0: label = "正面格挡  ×%d" % bank.blocked
	elif key == "crossbow" and bank.aiming: label = "方向瞄准"
	elif key == "crossbow" and bank.cooldowns.get(key, 0) > 0: label = "装填  %.1f s" % (bank.cooldowns[key] / 60.0)
	elif bank.charges.has(key): label = "剩余次数  %d" % bank.charges[key]
	elif key == "wings" and bank.flight > 0: label = "飞行  %.1f s" % (bank.flight / 60.0)
	elif key == "rage" and bank.ward > 0: label = "临时生命  +%d" % bank.ward
	draw_string(cine_font, Vector2(size.x - 227.0, size.y - 23.0), label, HORIZONTAL_ALIGNMENT_RIGHT, 191.0, 17, CREAM)
	var progress: = clampf(arena.frame_in / float(arena.clip_length()), 0.0, 1.0)
	draw_rect(Rect2(0, size.y - 3, size.x * progress, 3), Color(CREAM, 0.72))

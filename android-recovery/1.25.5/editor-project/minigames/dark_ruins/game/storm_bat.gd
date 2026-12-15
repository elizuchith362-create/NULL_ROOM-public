extends RefCounted

const ID: = "stormflyer"
const TELL: = 26
const DIVE: = 24
const REST: = 39
static func step(r, m: Dictionary) -> void :
	var previous: float = m.x
	m.phase += 1
	m.age += 1
	m.flash = maxi(0, m.flash - 1)
	var current_ground: float = m.rest_y + 46.0
	match str(m.mode):
		"windup":
			if m.age >= TELL:
				m.mode = "strike";m.age = 0;m.spent = false
		"strike":
			var u: = float(m.age) / DIVE
			var target_y: float = m.get("dive_y", current_ground - 3.0)
			var aimed_y: = lerpf(m.rest_y, target_y, sin(clampf(u, 0.0, 1.0) * PI))
			m.y = move_toward(float(m.y), aimed_y, 3.7)
			var dst: float = clampf(m.x + 2.12 * m.face, m.minx, m.maxx)
			if not r.wall_between(m.x, dst, m.y - 10.0): m.x = dst
			var diff: float = r.p.x - m.x
			if not m.spent and m.age in range(5, 20) and absf(diff) < 16.0 and absf(r.p.y - m.y) < 18.0 and not r.wall_between(m.x, r.p.x, r.p.y - 16.0):
				m.spent = r.melee_contact(m.x, m)
			if m.age >= DIVE: m.mode = "recover";m.age = 0;m.exposed = not m.spent
		"stagger":
			m.y = move_toward(float(m.y), current_ground - 14.0, 0.95)
			m.x = clampf(m.x + float(m.recoil), m.minx, m.maxx);m.recoil *= 0.62
			if m.age >= 14: m.mode = "recover";m.age = 0
		"recover":
			m.y = move_toward(float(m.y), current_ground - 13.0 if m.age < 15 else float(m.rest_y), 1.65)
			if m.age >= REST: m.mode = "patrol";m.age = 0;m.exposed = false
		_:
			var front: float = (r.p.x - m.x) * m.face
			if front > 9.0 and front < 81.0 and absf(r.p.y - m.y) < 77.0 and r.p.hp > 0 and not r.wall_between(m.x, r.p.x, m.y):
				m.mode = "windup";m.age = 0
				m.dive_y = clampf(r.p.y - 2.0, m.rest_y - 3.0, current_ground - 2.0)
			else:
				m.x = clampf(m.x + m.face * 0.78, m.minx, m.maxx)
				if m.x == m.minx or m.x == m.maxx: m.face = - m.face
			m.y = move_toward(float(m.y), m.rest_y + sin(float(m.phase) * 0.089) * 5.25, 1.8)
	m.vx = m.x - previous

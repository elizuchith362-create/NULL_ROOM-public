extends RefCounted

const ID: = "blade_pursuer"
const Fence = preload("res://minigames/dark_ruins/game/fencing.gd")
const PATROL: = 0.49
const CHASE: = 1.58
const SIGHT_CELLS: = 4
const SIGHT: = Fence.SIGHT_CELL * SIGHT_CELLS
const WANDER_PAD: = 5.0
const WIND: = 19
const ACTIVE: = 8
const OPEN: = 19
const RECOVER: = 23
const MISSED: = 31
const LEAP_SPEED: = -5.82
const GRAVITY: = 0.33
const LEAP_CD: = 65
const DEFEAT: = 15
const FIRST_FOOTFALL: = 6.4
const FOOTFALL_SPACING: = 19.8

static func sees(r, m: Dictionary) -> bool:
	var dx: float = (r.p.x - m.x) * m.face
	return r.p.hp > 0 and r.p.lane == m.lane and dx > 0.0 and dx <= SIGHT and absf(r.p.y - m.y) < 64.0 and not r.wall_between(m.x, r.p.x, minf(m.y, r.p.y) - 15.0)

static func can_reach_ledge(r, m: Dictionary) -> bool:
	if int(m.get("leap_cd", 0)) > 0 or not bool(m.get("hunter_ground", true)): return false
	if r.p.lane != m.lane: return false
	var ahead: float = (r.p.x - m.x) * m.face
	for tile: Dictionary in r.platforms:
		if tile.lane != m.lane or tile.kind == "rescue" or tile.y < m.y - 46.0 or tile.y > m.y + r.SMALL_STEP: continue
		var edge: float = tile.x0 if m.face > 0 else tile.x1
		var distance: float = (edge - m.x) * m.face
		if tile.y >= m.y - r.SMALL_STEP:

			if tile.kind == "floor" and distance > 12.0 and distance <= 45.0 and ahead > distance + r.BODY_SEPARATION:
				if not is_finite(floor_under(r, m, m.x + 10.0 * m.face, 46.0, r.SMALL_STEP)): return true
			continue
		if distance < -6.0 or distance > 31.0 or ahead < distance: continue

		if tile.kind == "floor": return true
		if ahead <= 103.0 and r.p.y < m.y - 22.0 and r.p.x >= tile.x0 - 3.0 and r.p.x <= tile.x1 + 3.0: return true
	return false

static func floor_under(r, m: Dictionary, x: float, below: float, above: float) -> float:
	var support: = INF
	for tile: Dictionary in r.platforms:
		if tile.lane != m.lane or tile.kind == "rescue" or x < tile.x0 - 1.5 or x > tile.x1 + 1.5: continue
		if tile.y >= m.y - above and tile.y <= m.y + below:
			support = minf(support, tile.y)
	return support

static func ground_move(r, m: Dictionary, to: float) -> void :
	var support: = floor_under(r, m, to, 12.0, r.SMALL_STEP)
	if is_finite(support):
		m.x = to
		m.y = support
	elif m.mode == "patrol" and m.get("hunter_alert", false) and is_finite(floor_under(r, m, to, 46.0, 0.0)):

		m.x = to
		m.hunter_ground = false;m.hunter_vy = 0.0;m.mode = "leap";m.age = 0

static func air_move(r, m: Dictionary, to: float) -> void :
	var old_y: float = m.y
	m.hunter_vy = minf(7.0, float(m.get("hunter_vy", 0.0)) + GRAVITY)
	var new_y: float = m.y + m.hunter_vy
	if not r.wall_between(m.x, to, new_y - 16.0): m.x = to
	var support: = INF
	if m.hunter_vy >= 0.0:
		for tile: Dictionary in r.platforms:
			if tile.lane != m.lane or tile.kind == "rescue" or m.x < tile.x0 - 1.0 or m.x > tile.x1 + 1.0: continue
			if old_y <= tile.y + 0.002 and new_y >= tile.y: support = minf(support, tile.y)
	m.y = new_y
	if is_finite(support):
		m.y = support;m.hunter_vy = 0.0;m.hunter_ground = true
		if m.mode == "leap": m.mode = "patrol";m.age = 0
	elif m.y > float(r.data.get("start", {}).get("y", 0.0)) + 420.0:
		m.hp = 0.0

static func step(r, m: Dictionary) -> void :
	if m.hp <= 0.0:
		if m.mode != "defeated": m.mode = "defeated";m.age = 0
		m.death_age = mini(DEFEAT, int(m.get("death_age", 0)) + 1)
		m.vx = 0.0
		return
	m.phase += 1
	m.age += 1
	m.flash = maxi(m.flash - 1, 0)
	m.leap_cd = maxi(int(m.get("leap_cd", 0)) - 1, 0)
	if not bool(m.get("hunter_alert", false)) and sees(r, m): m.hunter_alert = true
	var d: float = r.p.x - m.x
	var move: = 0.0
	var ground: = bool(m.get("hunter_ground", true))
	match str(m.mode):
		"windup":
			if m.age >= WIND: m.mode = "strike";m.age = 0
		"strike":
			if m.age >= 2 and m.age <= 5:
				move = 1.62 * m.face
				var nx: float = r.enemy_step_position(m, move)
				var front: float = (r.p.x - nx) * m.face
				if not m.spent and front >= 0.0 and front <= 27.0 and r.p.lane == m.lane and Fence.overlaps(m.y, 23.0, 5.0, r.p.y, 27.0, 6.0) and not r.wall_between(nx, r.p.x, maxf(m.y - 22.0, r.p.y - 25.0)):
					m.spent = r.melee_contact(nx - float(m.face) * 0.01, m)
			if m.age >= ACTIVE: m.mode = "recover";m.age = 0;m.exposed = not m.spent
		"recover":
			if m.age >= (MISSED if m.get("exposed", false) else RECOVER):
				m.mode = "patrol";m.age = 0;m.exposed = false
		"stagger":
			move = m.recoil;m.recoil *= 0.59
			if m.age >= 10: m.mode = "recover";m.age = 0;m.exposed = false
		"leap":
			move = float(m.face) * CHASE
		_:
			if bool(m.get("hunter_alert", false)):
				if absf(d) > 0.5: m.face = 1 if d > 0.0 else -1
				if can_reach_ledge(r, m):
					m.mode = "leap";m.hunter_vy = LEAP_SPEED;m.hunter_ground = false;m.leap_cd = LEAP_CD;m.age = 0;ground = false
					move = float(m.face) * CHASE
				elif absf(d) <= 26.5 and absf(r.p.y - m.y) < 18.0 and not r.wall_between(m.x, r.p.x, m.y - 17.0):
					m.mode = "windup";m.age = 0;m.spent = false;m.exposed = false
				else: move = float(m.face) * CHASE
			else:
				move = float(m.face) * PATROL
	var previous: float = m.x
	var pushed: bool = r.melee_push_pending(m)
	var to: float = r.enemy_step_position(m, move, true)
	if ground: ground_move(r, m, to)
	else: air_move(r, m, to)
	m.vx = m.x - previous

	if pushed or not bool(m.get("hunter_alert", false)) or not ground or not m.get("hunter_ground", true) or m.mode != "patrol" or absf(m.vx) < 0.8:
		m.hunter_stride = 0.0
		m.hunter_first_step = true
	else:
		m.hunter_stride = float(m.get("hunter_stride", 0.0)) + absf(m.vx)
		var spacing: = FIRST_FOOTFALL if m.get("hunter_first_step", true) else FOOTFALL_SPACING
		if m.hunter_stride >= spacing:
			m.hunter_stride -= spacing
			m.hunter_first_step = false
			m.hunter_step_serial = int(m.get("hunter_step_serial", 0)) + 1
			m.hunter_step_clock = r.clock
	if m.mode == "patrol" and not bool(m.get("hunter_alert", false)):
		if m.x <= m.minx + 0.01 or m.x >= m.maxx - 0.01 or (absf(move) > 0.01 and absf(m.vx) < 0.01):
			m.face = - int(m.face)

static func cel(m: Dictionary) -> int:
	var age: = int(m.get("age", 0))
	match str(m.get("mode", "patrol")):
		"defeated": return 12
		"windup": return 6
		"strike": return 7 if age <= 6 else 8
		"recover", "stagger": return 8
		"leap": return 5 if float(m.get("hunter_vy", 0.0)) < 1.6 else 11
	var speed: = absf(float(m.get("vx", 0.0)))
	if speed < 0.18: return 0
	var phase: = float(m.get("phase", 0))
	return [3, 4, 9, 10][posmod(floori(phase / 4.0), 4)] if speed > 1.1 else [1, 0, 2, 0][posmod(floori(phase / 7.0), 4)]

extends RefCounted
const Loot = preload("res://minigames/dark_ruins/game/coin_drops.gd")
const Gallery = preload("res://minigames/dark_ruins/game/arrow_gallery.gd")
const StormBat = preload("res://minigames/dark_ruins/game/storm_bat.gd")
const Pursuer = preload("res://minigames/dark_ruins/game/blade_pursuer.gd")
const Guard = preload("res://minigames/dark_ruins/game/ruin_poise.gd")
const MELEE_SHOVE:= [0.0, 7.0, 9.0, 11.0]

const SHOVE_EASE:= [0.38, 0.26, 0.17, 0.1, 0.06, 0.03]
const Fence = preload("res://minigames/dark_ruins/game/fencing.gd")
const SPEED:= 1.95
const G:= 0.38
const START_JUMP:= -6.65
const WALK:= 1.0
# HALF is the sole probe, shared with lift landings and spike contacts.
# The wider solid silhouette excludes the sword, cape and extended limbs.
const HALF:= 4.2
const BODY_HALF:= 5.5
const FASCIA_DEPTH:= 23.0
const ENEMY_HALF:= 6.8
const ENEMY_SOLID_HEIGHT:= 29.5
const BODY_SEPARATION:= BODY_HALF + ENEMY_HALF
const SMALL_STEP:= 8.0
const SEAM_TOLERANCE:= 0.01
const CHAIN_GRACE:= 8
const HERO_HEIGHT:= 33.0
const ENEMY_WIND:= 24
const ENEMY_ACTIVE:= 7
const ENEMY_RECOVER:= 24
const ENEMY_WHIFF_RECOVER:= 35
const ENEMY_OPEN:= 19
const ENEMY_SIGHT_CELLS:= 2
const ENEMY_SIGHT:= Fence.SIGHT_CELL * ENEMY_SIGHT_CELLS
const ENEMY_SIGHT_HEIGHT:= 22.0
var skills = null
var data: Dictionary
var platforms: Array:
	set(value):
		platforms = value
		_index_terrain()
var floor_faces: Array[Dictionary] = []
# Broad phase in authored X, independent of lane and camera. Keep original
# indices so equal-height ties, ignored floors and checkpoint IDs are stable.
const TERRAIN_CELL:= 128.0
const TERRAIN_PAD:= 64.0
const EMPTY_TERRAIN:= []
var _terrain_cells: Dictionary = {}
var _moving_tiles: Array[Dictionary] = []
var _all_tiles: Array = []
var p: Dictionary
var mobs: Array
var clock:= 0
var elapsed:= 0
var state:= "title"
# Lives include the active attempt. HP is restored on respawn, lives are not.
const CHAPTER_LIVES := 6
var lives := CHAPTER_LIVES
var checkpoint:= -1
# Keep the completion test itself closed, even for movement/interaction
# in a single tick. Only the level controller can release this latch.
var exit_locked:= false
var support:= -1
var coyote:= 0
var buffer:= 0
var released:= false
var drop:= 0
var ignore:= -1
var cooldown:= 0
var hitstop:= 0
var lunge:= 0
var run_intent:= 0
var follow: Array[int] = []
var chain_grace:= 0
var attack_held:= false
var connected:= false
var hit_serial:= 0
var hurt_serial:= 0
var hit_kind:= ""
var impact_events: Array[Dictionary] = []
# 'arena' remains a strict marker for the opt-in trial: never set it
# during a real chapter. Only actor dispatch is shared, not input or saves.
const Roster = preload("res://minigames/dark_ruins/game/ruin_patrol.gd")
var arena = null
var foes:
	get: return arena if arena != null else Roster
var archer_shots: Array[Dictionary] = []
var archer_cues: Array[Dictionary] = []
var trap_events: Array[Dictionary] = []
var trap_spent: Dictionary = {}
var trap_started: Dictionary = {}
var storm_door:= false
var damage_events: Array[Dictionary] = []
var coins:= Loot.new()
var combo:= 0
var attack_wait:= 0
var land:= 0
var knock:= 0
var takeoff:= 0
var passed: Dictionary
var strikes: Dictionary
var section_index:= 0
var recovery:= 0
var result:= ""
var checkpoint_changed:= false
func setup(map: Dictionary) -> void:
	data = map
	reset(-1)

func checkpoint_index(saved_id: int) -> int:
	for i in range(data.checks.size() - 1, -1, -1):
		if int(data.checks[i].get("save_id", i)) <= saved_id: return i
	return -1
func checkpoint_id() -> int:
	return -1 if checkpoint < 0 else int(data.checks[checkpoint].get("save_id", checkpoint))
func reset(at: int = -1) -> void:
	lives = CHAPTER_LIVES
	if arena == null: Roster.populate(data)
	clock = 0
	elapsed = 0
	result = ""
	state = "play"
	platforms = data.platforms.duplicate(true)
	checkpoint = clampi(at, -1, data.checks.size() - 1)
	respawn()
func _index_terrain() -> void:
	floor_faces.clear()
	_terrain_cells.clear()
	_moving_tiles.clear()
	_all_tiles = range(platforms.size())
	for id: int in _all_tiles:
		var tile: Dictionary = platforms[id]
		var lo:= float(tile.x0)
		var hi:= float(tile.x1)
		if tile.kind == "floor":
			floor_faces.append(tile)
		elif tile.kind == "moving":
			_moving_tiles.append(tile)
			if not tile.vertical:
				# Cover the entire stroke. Animation itself still advances on
				# every physics tick, even when the platform is out of view.
				lo = minf(lo, float(tile.home_x0) - absf(tile.amp))
				hi = maxf(hi, float(tile.home_x1) + absf(tile.amp))
		var first:= floori((lo - TERRAIN_PAD) / TERRAIN_CELL)
		var last:= floori((hi + TERRAIN_PAD) / TERRAIN_CELL)
		for cell in range(first, last + 1):
			if not _terrain_cells.has(cell): _terrain_cells[cell] = []
			_terrain_cells[cell].append(id)

func _terrain_at(x: float) -> Array:
	if _all_tiles.size() != platforms.size(): _index_terrain()
	return _terrain_cells.get(floori(x / TERRAIN_CELL), EMPTY_TERRAIN)

func _terrain_sweep(a: float, b: float) -> Array:
	# A side correction can reverse the direction of an airborne sweep.
	# Stay conservative on both sides of the origin; fall back for long casts.
	if absf(a - b) <= TERRAIN_PAD - 2.0 * BODY_HALF: return _terrain_at(a)
	if _all_tiles.size() != platforms.size(): _index_terrain()
	return _all_tiles

func respawn() -> void:
	Roster.reset_events(self)
	exit_locked = int(data.get("id", 0)) == 6
	checkpoint_changed = false
	section_index = clampi(checkpoint_id(), 0, maxi(0, data.sections.size() - 1))
	var a: Dictionary = data.start if checkpoint < 0 else data.checks[checkpoint]
	p = {"x": a.x, "y": a.y, "vx": 0.0, "vy": 0.0, "ground": true, "face": 1 if a.lane % 2 == 0 else -1, "state": "idle", "phase": 0, "attack": 0, "swing": 0, "gait": 0.0, "iframe": 0, "hp": 5, "lane": a.lane}
	support = -1
	for i in range(platforms.size()):
		var tile: Dictionary = platforms[i]
		if tile.kind == "floor" and a.x >= tile.x0 and a.x <= tile.x1 and absf(a.y - tile.y) < 0.01:
			support = i
			break
	strikes = {}
	trap_spent.clear()
	trap_started.clear()
	storm_door = false
	trap_events.clear()
	impact_events.clear()
	damage_events.clear()
	passed = {}
	coyote = 6; buffer = 0; released = false; drop = 0; ignore = -1; cooldown = 0; hitstop = 0; lunge = 0; land = 0; knock = 0; takeoff = 0; recovery = 0
	run_intent = 0; follow.clear(); chain_grace = 0; combo = 0; attack_wait = 0
	attack_held = false; connected = false; hit_serial = 0; hit_kind = ""
	mobs = data.enemies.duplicate(true)
	coins.reset_world()
	for i in mobs.size():
		var m: Dictionary = mobs[i]
		m.coin_spawn = "mob_%d" % i
		m.vx = 0.0
		m.flash = 0
		m.phase = 0
		m.recoil = 0.0
		m.chase = 0
		m.mode = "patrol"
		m.age = 0
		m.spent = false
		m.exposed = false
		m.impact = ""
	result = ""
	state = "play"
func queue_damage_fx(at: Vector2, face: int, target: String, weight: float = 1.0, source: String = "skill") -> void:
	damage_events.append({"at": at, "face": face, "target": target, "weight": weight, "source": source})



func melee_contact(from: float, attacker: Dictionary) -> bool:
	var before: int = skills.blocked if skills != null else 0
	return hurt(from, false, true, attacker) or (skills != null and skills.blocked != before)



func _death_pose() -> void:
	p.state = "dead"; p.phase = 0
	p["collapse_grounded"] = p.ground
	if p.ground or platforms.is_empty(): return
	var drop_to:= INF
	for i in platforms.size():
		var tile: Dictionary = platforms[i]
		if i == ignore or tile.kind == "rescue" or tile.lane != p.lane: continue
		if ground_cross(tile, p.x, p.y, INF): drop_to = minf(drop_to, maxf(0.0, tile.y - p.y))
	p["collapse_drop"] = drop_to if is_finite(drop_to) else -1.0

func hurt(from: float, forced: bool = false, melee: bool = true, attacker: Dictionary = {}) -> bool:
	if (p.iframe > 0 and not forced) or p.hp <= 0:
		return false
	if skills != null and not forced and skills.hurt_filter(self, from, melee, attacker): return false
	p.hp -= 1
	var push_dir:= 1 if from <= p.x else -1
	queue_damage_fx(Vector2(p.x - push_dir * 2.5, p.y - 17.0), push_dir, "hero", 1.3 if melee else 0.88, "pit" if forced else ("melee" if melee else "hazard"))

	if p.hp <= 0: _death_pose()
	hurt_serial += 1
	p.attack = 0; p.swing = 0; combo = 0; follow.clear(); chain_grace = 0; lunge = 0; attack_wait = 0
	p.iframe = 55
	knock = 12
	p.vx = -2.35 if from > p.x else 2.35
	p.vy = -2.5
	p.ground = false
	support = -1
	if p.hp <= 0:
		state = "dead"
		result = "dead"
	return true



func _return_from_pit(x: float, y: float, lane: int) -> void:
	p.x = x; p.y = y; p.lane = lane; p.ground = true
	hurt(p.x, true)
	p.vx = 0.0; p.vy = 0.0; p.ground = true
	support = -1; ignore = -1; drop = 0; buffer = 0; coyote = 0
	land = 0; takeoff = 0; knock = 5; recovery = 24
	p.state = "dead" if p.hp <= 0 else "hurt"
	p.phase = 0

func ground_cross(tile: Dictionary, x: float, oldy: float, y: float) -> bool:
	return x + HALF > tile.x0 and x - HALF < tile.x1 and y >= tile.y - 0.0001 and oldy <= tile.y + 0.0001


func adjoining_edge(here: Dictionary, there: Dictionary, d: int) -> bool:
	return absf((here.x1 - there.x0) if d > 0 else (here.x0 - there.x1)) < SEAM_TOLERANCE
func small_step_support(origin_x: float, dest_x: float) -> int:
	if not p.ground or support < 0 or drop > 0 or absf(dest_x - origin_x) < SEAM_TOLERANCE: return -1
	var here: Dictionary = platforms[support]
	if here.kind != "floor" or here.lane != p.lane or absf(p.y - here.y) > SEAM_TOLERANCE: return -1
	var d:= 1 if dest_x > origin_x else -1
	var seam: float = here.x1 if d > 0 else here.x0
	if (dest_x - seam) * d + HALF <= 0.0: return -1
	for i: int in _terrain_at(seam):
		if i == support: continue
		var there: Dictionary = platforms[i]
		if there.kind != "floor" or there.lane != p.lane or not adjoining_edge(here, there, d): continue
		var delta: float = there.y - here.y
		if absf(delta) <= SEAM_TOLERANCE or absf(delta) > SMALL_STEP + SEAM_TOLERANCE: continue


		if delta < 0.0 or (dest_x - seam) * d > 0.0: return i
	return -1
func floor_side_margin(tile: Dictionary, d: int) -> float:
	# A lip stays solid until the head clears its underside. The gallery
	# atop the tower is designed to be approached from underneath.
	var depth: float = p.y - tile.y
	if depth <= 0.015: return 0.0
	if tile.has("flight"): return HALF if depth < FASCIA_DEPTH else 0.0
	# Flooded banks are solid down to the water, even after the hero has
	# fallen past the thin fascia. Only the marked cut face blocks drift.
	if depth >= FASCIA_DEPTH + HERO_HEIGHT and tile.get("wet_left" if d>0 else "wet_right",false):
		return BODY_HALF
	if depth <= SMALL_STEP + SEAM_TOLERANCE or depth >= FASCIA_DEPTH + HERO_HEIGHT:
		for i: int in _terrain_at(tile.x0 if d > 0 else tile.x1):
			var previous: Dictionary = platforms[i]
			if previous.kind != "floor" or previous.lane != tile.lane or not adjoining_edge(previous, tile, d): continue
			var rise: float = previous.y - tile.y
			if rise > 0.0 and rise <= SMALL_STEP + SEAM_TOLERANCE: return HALF
			if previous.y >= p.y - 0.08: return BODY_HALF
	return BODY_HALF if depth < FASCIA_DEPTH + HERO_HEIGHT else 0.0

func sweep_floor_faces(from_x: float) -> void:
	# Resolve sides before selecting support so an enemy or a lunge cannot
	# leave the hero standing on a tile their feet no longer touch.
	if p.ground and p.x == from_x: return
	for i: int in _terrain_sweep(from_x, p.x):
		var tile: Dictionary = platforms[i]
		if tile.kind != "floor" or tile.lane != p.lane: continue
		if from_x <= tile.x0 and p.x + BODY_HALF > tile.x0 and (p.x > from_x or not p.ground):
			var margin:= floor_side_margin(tile, 1)
			if margin > 0.0 and p.x + margin > tile.x0:
				p.x = tile.x0 - margin
				p.vx = minf(0.0, p.vx)
		elif from_x >= tile.x1 and p.x - BODY_HALF < tile.x1 and (p.x < from_x or not p.ground):
			var margin:= floor_side_margin(tile, -1)
			if margin > 0.0 and p.x - margin < tile.x1:
				p.x = tile.x1 + margin
				p.vx = maxf(0.0, p.vx)

func positive_axis(v: float) -> int:
	return 1 if v >= 0.0 else -1



func point_ledge_limit(base_x: float, bonus: float) -> float:
	var tile: Dictionary = platforms[support]
	var d:= 1 if bonus > 0.0 else -1
	var edge: float = tile.x1 if d > 0 else tile.x0
	if (base_x + bonus - edge) * d <= 0.0: return bonus
	for i: int in _terrain_at(edge):
		var next: Dictionary = platforms[i]
		if next.kind == "floor" and next.lane == p.lane and next.y <= tile.y + SMALL_STEP and adjoining_edge(tile, next, d):
			return bonus
	return float(d) * clampf((edge - base_x) * d, 0.0, absf(bonus))
func motion_platforms() -> void:
	if _all_tiles.size() != platforms.size(): _index_terrain()
	for tile: Dictionary in _moving_tiles:
		var wave: float = sin(TAU * float(clock) / float(tile.period) + float(tile.phase))
		if tile.vertical:
			tile.previous_y = tile.y
			tile.y = tile.home_y + wave * tile.amp
		else:
			tile.x0 = tile.home_x0 + wave * tile.amp
			tile.x1 = tile.home_x1 + wave * tile.amp
func step(controls: Dictionary) -> void:
	archer_cues.clear()
	coins.picked.clear()
	trap_events.clear()
	impact_events.clear()
	damage_events.clear()
	checkpoint_changed = false
	if state == "dead":
		clock += 1
		p.phase += 1
		return
	if state != "play":
		return
	elapsed += 1


	if controls.get("interact", false) and p.hp > 0 and near_exit():
		if skills != null: skills.sounds.clear()
		state = "won"
		result = "won"
		return
	if skills != null: controls = skills.before(self, controls)

	if state == "dead":
		_death_pose(); p.attack = 0; p.swing = 0
		return
	var ax: float = clampf(float(controls.get("axis", 0.0)), -1.0, 1.0)
	var aheld:= bool(controls.get("attack", false))
	if bool(controls.get("attack_pulse", false)) or (aheld and not attack_held):
		record_attack(ax)
	attack_held = aheld
	if hitstop > 0:
		hitstop -= 1
		if controls.get("jump", false):
			buffer = 6
		return



	if aheld and follow.is_empty() and attack_wait == 0 and knock == 0:
		var can_link: bool = combo in [1, 2] and (p.attack == 1 or chain_grace > 0)
		var can_restart: bool = combo == 0 and p.attack == 0 and cooldown <= 1
		if can_link or can_restart: record_attack(ax)
	clock += 1
	var recent_ground: bool = p.ground
	var wants_walk: bool = controls.get("walk", false) or absf(ax) < 0.7
	if absf(ax) < 0.05 or wants_walk or (p.ground and ax * p.vx < - 0.1):
		run_intent = 0
	else: run_intent = mini(9, run_intent + 1)
	var prev_x: float = p.x
	var pre_support_x:= 0.0
	var pre_support_y:= 0.0
	if support >= 0:
		pre_support_x = platforms[support].x0
		pre_support_y = platforms[support].y
	motion_platforms()
	if support >= 0 and p.ground and platforms[support].get("fragile", false):
		var cracked: Dictionary = platforms[support]
		if not cracked.has("crack_tick"):
			cracked.crack_tick = clock
			trap_events.append({"x": p.x, "cue": "shaft_tick"})
		elif clock - int(cracked.crack_tick) >= 29:
			p.ground = false
			support = -1
			coyote = 0
			trap_events.append({"x": p.x, "cue": "land"})
	if support >= 0 and p.ground:
		p.x += platforms[support].x0 - pre_support_x
		p.y += platforms[support].y - pre_support_y
	if cooldown > 0: cooldown -= 1
	if p.attack > 0:
		p.attack -= 1
		if p.attack == 0:
			p.swing = 0
			if combo < 3 and not follow.is_empty() and knock == 0:
				start_next()
			elif combo < 3 and knock == 0:
				chain_grace = CHAIN_GRACE
			else:
				combo = 0; follow.clear()
	elif chain_grace > 0:
		if not follow.is_empty() and knock == 0:
			start_next()
		else:
			chain_grace -= 1
			if chain_grace == 0: combo = 0
	if p.iframe > 0: p.iframe -= 1
	if land > 0: land -= 1
	if takeoff > 0: takeoff -= 1
	if recovery > 0: recovery -= 1
	if drop > 0: drop -= 1
	else: ignore = -1
	if controls.get("jump", false):
		buffer = 6
	if p.ground:
		coyote = 6
	if controls.get("down", false) and support >= 0 and platforms[support].kind in ["shelf", "moving"]:
		ignore = support
		p.ground = false
		p.y += 0.7
		p.vy = 0.85
		support = -1
		coyote = 0
		drop = 14
	if buffer > 0 and (p.ground or coyote > 0) and knock == 0:
		jump()
	elif not p.ground:
		coyote = maxi(0, coyote - 1)
	if buffer > 0: buffer -= 1
	if not controls.get("hold", false) and not released and p.vy < -1.95:
		p.vy = -1.95
		released = true
	if knock > 0:
		knock -= 1
		p.vx = move_toward(p.vx, ax * 0.7, 0.15)
	else:
		if absf(ax) > 0.14 and p.attack == 0:
			p.face = positive_axis(ax)
		var rate:= 0.29 if p.ground else 0.35
		if absf(ax) < 0.05:
			rate = 0.66 if p.ground else 0.21
		elif ax * p.vx < 0.0:
			rate = 0.72 if p.ground else 0.5
		var top_speed:= SPEED
		if wants_walk: top_speed = WALK
		elif p.ground: top_speed = lerpf(WALK, SPEED, smoothstep(3.0, 9.0, float(run_intent)))
		var digital:= 1.0 if absf(ax) >= 0.7 else maxf(0.36, absf(ax) / 0.7)
		var target:= 0.0 if absf(ax) < 0.05 else float(positive_axis(ax)) * digital * top_speed
		if p.attack > 0 and p.ground:
			target *= 0.14 if ax * p.face >= 0.0 else 0.07
		p.vx = move_toward(p.vx, target, rate)
	if attack_wait > 0 and cooldown == 0 and p.attack == 0 and knock == 0:
		start_swing(1)
	if attack_wait > 0: attack_wait -= 1
	var bonus:= 0.0
	if p.swing == 3:
		bonus = Fence.point_drive(Fence.length(3) - p.attack) * float(p.face)
		if bonus != 0.0 and p.ground and support >= 0:
			bonus = point_ledge_limit(p.x + p.vx, bonus)
	elif lunge > 0 and p.attack < Fence.length(p.swing):


		bonus = 1.15 * float(p.face)
		lunge -= 1
	if skills != null: skills.velocity(self)
	p.x = clampf(p.x + p.vx + bonus, 20.0, data.length - 20.0)
	if skills != null and skills.special_y(): pass
	elif p.vy >= 0.0 and not p.ground:
		p.vy = minf(8.1, p.vy + G * 1.23)
	elif not p.ground:
		p.vy += G
	else:
		p.vy = 0.01
	var oldy: float = p.y
	var dest: float = p.y + p.vy


	var unclipped: float = p.x
	p.x = player_sweep(prev_x, unclipped, dest)
	if not is_equal_approx(float(p.x), unclipped): p.vx = 0.0
	var step_to:= small_step_support(prev_x, p.x)
	if step_to >= 0:
		p.y = platforms[step_to].y
		oldy = p.y; dest = oldy + 0.01
	sweep_floor_faces(prev_x)
	var chosen:= -1
	for i: int in _terrain_at(p.x):
		var tile: Dictionary = platforms[i]
		if tile.lane != p.lane and tile.lane != p.lane + 1:
			continue
		if p.x + 8 < tile.x0 or p.x - 8 > tile.x1:
			continue
		if tile.has("crack_tick"):
			var crack_age:= clock - int(tile.crack_tick)
			if crack_age >= 175: tile.erase("crack_tick")
			elif crack_age >= 29: continue
		# A rising lift can cross the falling feet between frames. Compare in
		# its moving frame, except for riders already carried in motion_platforms.
		var from_y := oldy
		if tile.kind == "moving" and tile.vertical and not recent_ground:
			from_y += tile.y - tile.previous_y
		if i != ignore and (skills == null or skills.ground_ok()) and p.vy >= 0 and ground_cross(tile, p.x, from_y, dest) and (chosen < 0 or tile.y < platforms[chosen].y):
			chosen = i
	if chosen >= 0:
		var tile: Dictionary = platforms[chosen]
		if tile.kind == "rescue":
			_return_from_pit(tile.return_x, tile.return_y, tile.lane)
			return
		else:
			p.lane = tile.lane
			p.y = tile.y
			p.vy = 0.0
			p.ground = true
			support = chosen
			if not recent_ground: land = 6
			if buffer > 0 and knock == 0: jump()
	else:
		p.y = dest
		p.ground = false
		support = -1
	if not p.ground and p.y > 980:
		var safe: Dictionary = data.start if checkpoint < 0 else data.checks[checkpoint]
		_return_from_pit(safe.x, safe.y, safe.lane)
		return
	if p.ground:
		p.gait += absf(p.x - prev_x)
	check_storm_crossing(prev_x)
	sword_check()
	if skills != null: skills.after(self)
	for m in mobs:
		if m.lane != p.lane: continue
		var hunter: bool = m.get("kind", "") == Pursuer.ID

		if absf(m.x - p.x) >= 440.0 and not (hunter and m.get("hunter_alert", false)) and not foes.awake(m): continue
		if m.hp > 0 or (hunter and int(m.get("death_age", 0)) < Pursuer.DEFEAT) or foes.fading(m):
			step_enemy(m)
	foes.advance(self)
	for sp in data.hazards:
		if sp.lane == p.lane and p.x + HALF > sp.x0 and p.x - HALF < sp.x1 and p.y > sp.y - 8.1 and p.y < sp.y + 8:
			hurt((sp.x0 + sp.x1) * 0.5, false, false)
	if p.hp > 0 and data.has("traps"): Gallery.step(self)

	if p.hp <= 0:
		p.state = "dead"; p.phase = 0
		return
	coins.advance(self)
	for i in range(checkpoint + 1, data.checks.size()):
		var cp: Dictionary = data.checks[i]
		if cp.lane == p.lane and absf(p.x - cp.x) < 22 and absf(p.y - cp.y) < 25:
			checkpoint = i
			checkpoint_changed = true
	# Match the lamp HUD in every chapter. Resolve overlapping sensors to
	# the furthest checkpoint first; a single activation pays at most once.
	if checkpoint_changed:
		p.hp = mini(5, int(p.hp) + 1)
	for i in range(data.sections.size()):
		if distance() >= data.sections[i].route:
			section_index = i
	var st:= "idle"
	if p.hp <= 0: st = "dead"
	elif knock > 0: st = "hurt"
	elif p.attack > 0: st = "attack"
	elif takeoff > 0: st = "takeoff"
	elif not p.ground: st = "rise" if p.vy < 0 else "fall"
	elif land > 0: st = "land"
	elif absf(p.vx) > 0.1: st = "walk" if absf(p.vx) < 1.37 else "run"


	var moving:= st == "run" or st == "walk"
	var coast: bool = run_intent < 9 and bool(p.get("stride_run", false)) and (not wants_walk or absf(ax) < 0.05)
	var fast: bool = moving and (st == "run" or coast)
	var stride:= float(p.get("stride", 0.0))
	if moving and absf(ax) >= 0.05:
		stride += absf(p.x - prev_x) / (13.0 if fast else 8.5)

	if fast and not p.get("stride_run", false) and fposmod(stride, 1.0) > 0.69: fast = false
	p["stride_run"] = fast
	p["stride"] = stride
	p["repeat_guard"] = attack_held and not p.has("skill_pose") and combo == 0 and cooldown > 0 and p.ground and (moving or st == "idle")
	if p.state != st:
		p.state = st
		p.phase = 0
	else:
		p.phase += 1


func enemy_blocks(m: Dictionary, feet: float) -> bool:
	return m.get("kind", "") != StormBat.ID and m.hp > 0 and m.lane == p.lane and feet > m.y - ENEMY_SOLID_HEIGHT + 0.01 and feet - HERO_HEIGHT < m.y - 0.01
func stop_at_body(from_x: float, to_x: float, body_x: float, fallback: int) -> float:
	var s: float = from_x - body_x
	var side:= 1 if s > 0.001 else (-1 if s < - 0.001 else fallback)
	if side < 0 and from_x < body_x - BODY_SEPARATION and to_x <= body_x - BODY_SEPARATION: return to_x
	if side > 0 and from_x > body_x + BODY_SEPARATION and to_x >= body_x + BODY_SEPARATION: return to_x
	return minf(to_x, body_x - BODY_SEPARATION) if side < 0 else maxf(to_x, body_x + BODY_SEPARATION)
func player_sweep(from_x: float, to_x: float, feet: float) -> float:
	var corrected:= to_x
	for m: Dictionary in mobs:
		if not enemy_blocks(m, feet) or (skills != null and skills.rear_pass(self, m, from_x)): continue
		var center: float = m.x
		if m.get("kind", "") == "ruin_ram" and (skills == null or not skills.rolling_through(self, m)):
			# Only the shell's forward silhouette is wider. Cap the extension
			# at the current clear gap so turning near a hero cannot pop them.
			var extra:= maxf(0., float(m.get("ram_front_half", ENEMY_HALF)) - ENEMY_HALF)
			center += m.face * clampf((from_x - m.x) * m.face - BODY_SEPARATION, 0., extra)
		elif m.get("kind", "") == "ruin_caller":
			# A broad mane and a comparatively narrow back. Keep the original
			# contact plane for a valid rear roll; its latch only opens at 12.3.
			var side:=signf(from_x-m.x)
			var through:=false
			if skills!=null and skills.roll>0:
				through=skills.roll_contacts.get(mobs.find(m),side==-m.face and m.face==skills.roll_dir)
			if not through:
				var half:=float(m.get("bell_front_half" if side==m.face else "bell_back_half",ENEMY_HALF))
				center+=side*clampf(absf(from_x-m.x)-BODY_SEPARATION,0.,maxf(0.,half-ENEMY_HALF))
		corrected = stop_at_body(from_x, corrected, center, - int(p.face))
	return clampf(corrected, 20.0, data.length - 20.0)
func enemy_sweep(m: Dictionary, requested: float) -> float:
	var unlocked: bool = m.get("kind", "") == Pursuer.ID and bool(m.get("hunter_alert", false))
	var lo: float = 20.0 if unlocked else m.minx
	var hi: float = float(data.length) - 20.0 if unlocked else m.maxx
	var next:= clampf(requested, lo, hi)
	if not enemy_blocks(m, p.y) or (skills != null and skills.rolling_through(self, m)): return next

	var corrected:= stop_at_body(m.x, next, p.x, int(p.face))
	return clampf(corrected, lo, hi)
func melee_push_pending(m: Dictionary) -> bool:
	return m.hp > 0.0 and not Guard.active(m, elapsed) and int(m.get("shove_tick", SHOVE_EASE.size())) < SHOVE_EASE.size()

func shove_space(m: Dictionary, x: float) -> bool:
	if wall_between(m.x, x + signf(x - m.x) * 0.34, m.y - 16.0): return false
	if m.get("kind", "") == Pursuer.ID and not m.get("hunter_ground", true): return true

	for i: int in _terrain_at(x):
		var floor: Dictionary = platforms[i]
		if floor.lane == m.lane and absf(floor.y - m.y) <= SMALL_STEP and floor.x0 - 0.01 <= x and x <= floor.x1 + 0.01:
			return true
	return false

func enemy_step_position(m: Dictionary, move: float, commit: bool = false) -> float:
	if not melee_push_pending(m):
		if commit:
			m.erase("shove_tick"); m.erase("shove_px")
		return enemy_sweep(m, m.x + move)
	var i:= int(m.shove_tick)
	var target:= enemy_sweep(m, m.x + float(m.shove_px) * float(SHOVE_EASE[i]))
	if not shove_space(m, target):
		var lo:= 0.0
		var hi:= 1.0
		for n in 8:
			var q:= (lo + hi) * 0.5
			if shove_space(m, lerpf(m.x, target, q)): lo = q
			else: hi = q
		target = lerpf(m.x, target, lo)
	if commit:
		m.shove_tick = i + 1
		if m.shove_tick >= SHOVE_EASE.size():
			m.erase("shove_tick"); m.erase("shove_px")
	return target

func record_attack(ax: float) -> void:
	if knock > 0: return
	if p.attack > 0 or chain_grace > 0:
		if combo > 0 and follow.size() < 3 - combo:
			follow.append(positive_axis(ax) if absf(ax) >= 0.35 else 0)
	elif combo == 0: attack_wait = 8
func start_next() -> void:
	var desired: int = follow.pop_front()
	if desired != 0: p.face = desired
	start_swing(combo + 1)
func start_swing(which: int) -> void:
	combo = which
	chain_grace = 0; attack_wait = 0; connected = false
	p.attack = Fence.length(which); p.swing = which
	p.phase = 0
	cooldown = [0, 22, 29, 34][which]
	lunge = [0, 6, 7, 0][which]
	strikes = {}

func wall_between(a: float, b: float, height_at: float) -> bool:
	for i: int in _terrain_sweep(a, b):
		var tile: Dictionary = platforms[i]
		if tile.kind != "floor" or tile.lane != p.lane: continue
		if tile.x1 > minf(a, b) + 0.3 and tile.x0 < maxf(a, b) - 0.3 and height_at > tile.y + 0.01 and height_at < tile.y + 23.0:
			return true
	return false

func sword_check() -> void:
	var which: int = p.swing
	var age: int = Fence.length(which) - p.attack
	var reach: float = Fence.reach(which, age)
	if p.attack <= 0 or reach <= 0.0: return
	var ceiling: float = [0.0, 27.0, 23.0, 31.0][which]
	var floor_offset: float = [0.0, 7.0, 3.0, 4.0][which]
	for i in range(mobs.size()):
		var m: Dictionary = mobs[i]
		var dx: float = (m.x - p.x) * p.face
		if m.hp <= 0 or m.lane != p.lane or dx < - 0.35 or strikes.has(i): continue
		# Preserve all existing centerline contacts. Stormflyer's anchor is its
		# dive baseline, not its feet: give the torso and wing roots actual width.
		var high:= 27.0
		var low:= 6.0
		if dx > reach or not Fence.overlaps(p.y, ceiling, floor_offset, m.y, high, low):
			if m.get("kind", "") != StormBat.ID or dx - 9.0 > reach: continue
			high = 18.0
			low = -4.0
			if not Fence.overlaps(p.y, ceiling, floor_offset, m.y, high, low): continue
		var overlap_y: float = (maxf(p.y - ceiling, m.y - high) + minf(p.y - floor_offset, m.y - low)) * 0.5
		if wall_between(p.x, m.x, overlap_y): continue
		var raw_damage:float = Fence.damage(which) + (1.0 if skills != null and skills.rage > 0 else 0.0)
		m.hp = maxf(0.0, float(m.hp) - raw_damage)
		var armored:= Guard.hit(m, elapsed)
		var early: bool = not armored and m.mode == "windup"
		var punish: bool = not armored and m.mode == "recover" and m.get("exposed", false) and m.age < ENEMY_OPEN
		var kind:= "counter" if punish else ("interrupt" if early else "hit")
		m.flash = 12 if punish else 9
		m.impact = kind

		var shoved: bool = not armored and m.hp > 0.0
		if shoved:
			m.shove_px = (float(MELEE_SHOVE[which]) + (1.25 if punish else 0.0)) * p.face
			m.shove_tick = 0
		else:
			m.erase("shove_tick"); m.erase("shove_px")
		if not armored and (m.mode != "strike" or m.hp <= 0):
			m.recoil = 0.0
			m.mode = "stagger"
			m.age = 0
		if not armored: m.exposed = false
		strikes[i] = true
		connected = true
		hit_serial += 1; hit_kind = kind
		var at:= Vector2(m.x - float(p.face) * maxf(3.6, dx - reach), overlap_y)
		# The temporary boss proxy resolves individual contacts after this tick.
		# Keep mixed sword and skill hits independent, including their feedback.
		if m.has("oath_hits"):
			m.oath_hits.append([raw_damage, which, float(p.x)])
		else:
			impact_events.append({"at": at, "face": int(p.face), "kind": kind, "swing": which, "shoved": shoved, "stagger": m.mode == "stagger" and not armored and m.hp > 0.0})
			queue_damage_fx(at, int(p.face), "enemy", float([0.0, 0.92, 1.09, 1.28][which]) + (0.09 if punish else 0.0), "sword")
		coins.drop_for(self, m, Vector2(float(m.x), float(m.y) - 14.0))
		hitstop = maxi(hitstop, 5 if punish else (4 if which > 1 else 3))

func enemy_spots_player(m: Dictionary) -> bool:

	var front: float = (p.x - m.x) * m.face
	return m.lane == p.lane and p.hp > 0 and front > 0.0 and front <= ENEMY_SIGHT and absf(p.y - m.y) < ENEMY_SIGHT_HEIGHT and not wall_between(m.x, p.x, lerpf(m.y - 17.0, p.y - 17.0, 0.5))

func check_storm_crossing(previous_x: float) -> void:
	if storm_door or state != "play" or p.hp <= 0: return
	var gate: Dictionary = data.get("decoy", {})
	if gate.is_empty() or p.lane != gate.lane or is_equal_approx(previous_x, float(p.x)): return


	var line: float = gate.x
	if line < minf(previous_x, p.x) or line > maxf(previous_x, p.x): return
	storm_door = true
	trap_events.append({"x": line, "cue": "omen"})
	for ambush_i in data.ambush.size():
		var m: Dictionary = data.ambush[ambush_i].duplicate()
		m.coin_spawn = "ambush_%d" % ambush_i
		m.merge({"kind": Pursuer.ID, "lane": p.lane, "hp": 5, "vx": 0.0, "flash": 0, "phase": 0, "recoil": 0.0, "chase": 0, "mode": "patrol", "age": 0, "spent": false, "exposed": false, "impact": "", "hunter_alert": true})
		mobs.append(m)
	for i in data.traps.size():
		if not data.traps[i].get("requires_door", false): continue
		trap_started[i] = clock

func step_enemy(m: Dictionary) -> void:
	if foes.drive(self, m): return
	if m.get("kind", "") == StormBat.ID:
		if int(m.get("legacy_stun", 0)) > 0:
			m.legacy_stun -= 1; m.flash = maxi(0, m.flash - 1); m.vx = 0.0
		else: StormBat.step(self, m)
		return
	if skills != null and m.hp > 0 and int(m.get("legacy_stun", 0)) > 0:
		m.legacy_stun -= 1
		m.flash = maxi(0, m.flash - 1)
		var previous: float = m.x
		var target:= enemy_step_position(m, m.recoil, true)


		if m.get("kind", "") == Pursuer.ID and m.get("hunter_ground", true):
			Pursuer.ground_move(self, m, target)
		else: m.x = target
		m.recoil *= 0.67
		m.vx = m.x - previous
		return
	if m.get("kind", "") == Pursuer.ID:
		Pursuer.step(self, m)
		return
	m.phase += 1
	if m.flash > 0: m.flash -= 1
	var diff: float = p.x - m.x
	m.age += 1
	var move:= 0.0
	var tracking:= false
	match str(m.mode):
		"windup":
			if m.age >= ENEMY_WIND:
				m.mode = "strike"; m.age = 0
		"strike":
			move = 1.45 * m.face if m.age >= 2 and m.age <= 5 else 0.0
			var mx:= enemy_step_position(m, move)
			var dx: float = (p.x - mx) * m.face
			if not m.spent and m.age >= 2 and m.age <= 5 and dx >= 0.0 and dx <= 24.0 and Fence.overlaps(m.y, 21.0, 6.0, p.y, 26.0, 7.0) and not wall_between(mx, p.x, maxf(m.y - 21.0, p.y - 26.0) + 2.0):
				m.spent = melee_contact(mx - m.face * 0.01, m)
			if m.age >= ENEMY_ACTIVE:
				m.mode = "recover"; m.age = 0; m.exposed = not m.spent
		"recover":
			var wait:= ENEMY_WHIFF_RECOVER if m.get("exposed", false) else ENEMY_RECOVER
			if m.age >= wait:
				m.mode = "patrol"; m.age = 0; m.exposed = false
		"stagger":
			move = m.recoil
			m.recoil *= 0.59
			if m.age >= (15 if m.get("impact", "") == "counter" else (12 if m.get("impact", "") == "interrupt" else 9)):
				m.mode = "recover"; m.age = 0; m.exposed = false
		_:
			tracking = enemy_spots_player(m)
			if tracking:
				if absf(diff) <= 25.0:
					m.mode = "windup"; m.age = 0; m.spent = false; m.exposed = false
				else: move = m.face * 1.03
			else: move = m.face * 0.61
	var previous: float = m.x
	m.x = enemy_step_position(m, move, true)
	m.vx = m.x - previous


	if m.mode == "patrol" and not tracking and not enemy_spots_player(m):
		if m.x == m.minx: m.face = 1
		elif m.x == m.maxx: m.face = -1
func jump() -> void:
	p.vy = START_JUMP
	p.y -= 0.02
	p.ground = false
	support = -1
	coyote = 0
	buffer = 0
	released = false
	takeoff = 3
func distance() -> float:
	return maxf(0.0, float(p.x) - float(data.start.x))
func near_exit() -> bool:
	return not exit_locked and p.lane == data.exit.lane and absf(data.exit.x - p.x) < 30.0 and absf(data.exit.y - p.y) < 24

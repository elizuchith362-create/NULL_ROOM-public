extends RefCounted

const StormBat = preload("res://minigames/dark_ruins/game/storm_bat.gd")
const Pose = preload("res://minigames/dark_ruins/game/skill_pose_data.gd")
const Guard = preload("res://minigames/dark_ruins/game/ruin_poise.gd")
const CHARGES = {"fireball": 4, "rope": 3, "crossbow": 3, "rewind": 2, "roll": 2}
var charges:= CHARGES.duplicate()
var cooldowns: Dictionary = {}
var effects: Array[Dictionary] = []
var sounds: Array[String] = []
var was_ground:= true
var last_rail:= 0
var step_loop:= 0
func cue(key: String) -> void:
	sounds.append(key)
var bolts: Array[Dictionary] = []
var mark: Dictionary = {}
var aiming:= false
var reload:= 0
var aim:= Vector2.RIGHT
var crossbow_release:= Vector2.ZERO
var bow_cancel_ticks:= 0
var bow_cancel_from:= 0.0

static func reload_cel(elapsed: int) -> float:
	if elapsed < 8: return 15.0
	if elapsed < 14: return 16.0
	if elapsed < 24: return 17.0
	if elapsed < 34: return 18.0
	if elapsed < 52: return 19.0
	if elapsed < 74: return 20.0
	if elapsed < 91: return 21.0
	if elapsed < 110: return 22.0
	if elapsed < 125: return 23.0
	if elapsed < 158: return 24.0
	if elapsed < 195: return 25.0
	if elapsed < 213: return 26.0
	return 27.0
var shield:= 0
var flight:= 0
var wing_clock:= 0
var rope_visual: Dictionary = {}
var rope_launch:= 0
var rope_settle:= 0
var rope_fall_start:= 12.0
var rope_lift:= 0.0

var rope_prev_lift:= 0.0
var rope_prev_cel:= 9.0
var rope_release_lift:= 0.0
var rope_release_tick:= -15
var rope_target: Dictionary = {}
var ward:= 0
var rage:= 0
var roll:= 0
var roll_dir:= 1
var rail:= 0
var up:= 0.0
var anchor: Dictionary = {}
var extra:= true
var plunge:= false
var plunge_left:= 0
var dive_contacts: Dictionary = {}
var blocked:= 0
var casts:= 0

const WIND:= {"rope": 9}
const WING_DURATION:= 300
const WING_COOLDOWN:= 600
const WING_SPEED:= 2.15
const WING_BEAT_PERIOD:= 29
const WING_DOWNSTROKE:= 8
const ROLL_DURATION:= 12
const ROLL_SPEED:= 4.3
const SHIELD_LOWER_TICKS:= 10
const SHIELD_MAX_TICKS:= 90
const SHIELD_MIN_TICKS:= 28
const SHIELD_WARNING_TICKS:= 30
var shield_age:= 0
var _shield_held_for_display:= false
var flight_axis:= 0.0
var wall_energy:= 100.0
var wall_height:= 0.0
var kick_delay:= 0
var push:= Vector2.ZERO
var pull_length:= 0.0
var release_vx:= 0.0
var rope_impulse_pending:= false
var on_top: Dictionary = {}
var second_jump_y:= INF
var spike_extra:= false
var roll_contacts: Dictionary = {}
var fire_lock:= 0
var fire_pending:= false
const FOLLOWS:= {"fireball": 31, "crossbow": 44, "shield": 46, "rope": 51, "rewind": 14, "roll": 26, "rage": 42, "double_jump": 32, "wall_jump": 31, "wings": 45, "downslash": 29}
var pending_pose:= ""
var wind_left:= 0
var motion:= ""
var motion_age:= 0

func begin_pose(name: String) -> void:
	motion = name
	motion_age = 0


func rope_frame() -> float:
	var age:= float(rope_visual.get("age", 0))
	if not anchor.is_empty():

		var frame:= 9.0 + 3.0 * smoothstep(0.0, 9.0, age)


		var finish:= clampf(13.0 - (pull_length - 14.0) / 0.35, 0.0, 12.0)
		if finish > 0.0 and rope_reels() and not bool(anchor.get("virtual", false)):
			frame = lerpf(frame, 18.0, smoothstep(0.0, 6.0, finish)) + 6.0 * smoothstep(6.0, 12.0, finish)
			rope_lift = 39.0 * smoothstep(0.0, 12.0, finish) * finish / 12.0
		rope_fall_start = frame
		return frame
	if rope_settle > 0: return 24.0 + 3.0 * smoothstep(0.0, 12.0, 12.0 - rope_settle)
	if rope_visual.get("phase", "") == "cast": return 7.0 + 2.0 * smoothstep(0.0, 8.0, age)
	if rope_visual.get("phase", "") in ["release", "miss"]:
		var start:= 9.0 if rope_visual.phase == "miss" else rope_fall_start


		if start > 13.0: return lerpf(start, 27.0, smoothstep(0.0, 12.0, age))
		return start * (1.0 - smoothstep(0.0, 15.0, age))
	return 27.0


const WING_OPEN_TICKS:= 18
const WING_FOLD_TICKS:= 21
func wings_folding() -> bool:
	var close:= WING_COOLDOWN - int(cooldowns.get("wings", 0))
	return flight == 0 and close >= 0 and close < WING_FOLD_TICKS

func publish_pose(r) -> void:
	var kind:= motion


	rope_lift = rope_release_lift * (1.0 - smoothstep(0.0, 15.0, float(step_loop - rope_release_tick)))
	if rope_prev_lift < 0.0: rope_lift = move_toward(rope_prev_lift, 0.0, 5.5)
	r.p.erase("bow_variant")
	r.p.erase("wing_relaxed")
	r.p.erase("wing_folding")
	var q:= float(motion_age) / maxf(1.0, float(FOLLOWS.get(kind, 32)))
	if not pending_pose.is_empty():
		kind = pending_pose
		q = 7.0 / 27.0 * (1.0 - float(wind_left) / float(WIND[kind]))
	elif kind == "fireball":

		q = lerpf(2.0, 27.0, q) / 27.0
	elif kind == "rewind":

		if r.p.attack > 0: motion = ""; q = 1.0
		else: q = lerpf(1.0, 27.0, q) / 27.0
	elif reload > 0 and kind == "crossbow":
		var frames:= 240 - reload
		q = reload_cel(frames) / 27.0
		if frames < 8:
			var ease_down:= smoothstep(2.0, 8.0, float(frames))
			var low_ready:= Vector2(signf(float(r.p.face)), 0.27).normalized()
			r.p["bow_variant"] = Pose.bow_angle_index(aim.lerp(low_ready, ease_down), true)
	elif bow_cancel_ticks > 0 and kind == "crossbow":
		var t:= 1.0 - float(bow_cancel_ticks) / 16.0
		var cel:= bow_cancel_from * (1.0 - smoothstep(0.0, 1.0, t))
		q = cel / 27.0
		if cel >= 7.0:
			var tilt:= aim.lerp(Vector2(signf(float(r.p.face)), 0.0), smoothstep(0.0, 0.52, t))
			r.p["bow_variant"] = Pose.bow_angle_index(tilt, false)
	elif shield > 0 and kind == "shield":
		q = 0.05 + 0.39 * smoothstep(0.0, 7.0, float(shield_age))
	elif kind == "shield":


		if motion_age >= SHIELD_LOWER_TICKS:
			motion = ""
			q = 1.0
		else:
			q = lerpf(0.63, 0.999, smoothstep(0.0, float(SHIELD_LOWER_TICKS), float(motion_age)))
	elif aiming:
		kind = "crossbow"
		q = minf(12.0, motion_age * 0.78) / 27.0
		if motion_age >= 9:
			var heading:= Vector2(float(r.p.face), 0.0).lerp(aim, smoothstep(8.0, 14.0, float(motion_age)))
			r.p["bow_variant"] = Pose.bow_angle_index(heading, false)
	elif kind == "crossbow":
		q = 1.0
	elif kind in WIND:
		q = 0.44 + q * 0.56
	if kind == "wings" or (kind == "rage" and rage > 0): kind = ""; q = 1.0
	r.p["rage_blade"] = rage > 0
	if kind == "roll" and pending_pose.is_empty():
		q = clampf(float(ROLL_DURATION - roll) / ROLL_DURATION, 0.055, 0.98) if roll > 0 else minf(1.0, 0.92 + float(maxi(0, motion_age - ROLL_DURATION)) * 0.024)
	if not anchor.is_empty() or (kind == "rope" and pending_pose.is_empty()):
		kind = "rope"
		q = rope_frame() / 27.0
		if not anchor.is_empty():

			rope_lift = move_toward(rope_prev_lift, rope_lift, 5.5)
			rope_fall_start = move_toward(rope_prev_cel, rope_fall_start, 2.0)
			q = rope_fall_start / 27.0
	elif flight > 0 and pending_pose.is_empty():
		kind = ""; q = 1.0
		r.p["wing_relaxed"] = true
	elif rail != 0:
		kind = "wall_jump"; q = 0.43 + 0.35 * sin(float(r.clock) * 0.27)
	elif plunge:
		kind = "downslash"; q = clampf(0.46 + motion_age * 0.032, 0.46, 0.95)
	elif kind == "wall_kick":
		q = float(motion_age) / 25.0
	elif kind == "bounce":
		q = float(motion_age) / 20.0
	if wings_folding() and not r.p.ground and (kind.is_empty() or q >= 1.0):
		r.p["wing_relaxed"] = true
		r.p["wing_folding"] = true
	if kind != "crossbow": r.p.erase("bow_variant")
	if not kind.is_empty() and q < 1.0:
		r.p["skill_pose"] = {"name": kind, "progress": clampf(q, 0.0, 1.0)}
	else:
		r.p.erase("skill_pose")

func flash(kind: String, at: Vector2, face: int = 1, life: int = 28) -> void:
	effects.append({"kind": kind, "at": at, "face": face, "time": life, "max": life})

func point(r) -> Vector2: return Vector2(r.p.x, r.p.y)
func spend(id: String) -> bool:
	if int(cooldowns.get(id, 0)) > 0 or int(charges.get(id, 1)) <= 0: return false
	if charges.has(id): charges[id] = int(charges[id]) - 1
	casts += 1
	return true

func fire(r, id: String, dir: Vector2) -> void:
	publish_pose(r)
	var origin:= Pose.crossbow_muzzle(r.p) if id == "crossbow" else Pose.world_socket(r.p, "hands", Vector2(10.0, -20.0))
	bolts.append({"kind": id, "at": origin, "last": origin, "vel": dir * (6.0 if id == "fireball" else 10.5), "left": 160.0 if id == "fireball" else 320.0, "damage": 3.0 if id == "fireball" else (5.0 * (2.0 if rage > 0 else 1.0)), "lane": r.p.lane})
	bolts[-1]["origin"] = origin
	bolts[-1]["launch_feet"] = point(r)
	if id == "crossbow":
		return
	flash(id, origin, int(r.p.face), 18)
	effects[-1]["launch_feet"] = point(r)

# The HUD and the carried shield read the same simulation clock. A released
# tap only guards to the minimum; never count the lowering pose or cooldown.
func shield_ticks_left() -> int:
	if shield <= 0: return 0
	return maxi(0, (SHIELD_MAX_TICKS if _shield_held_for_display else SHIELD_MIN_TICKS) - shield_age)


func shield_warning() -> float:
	var left:= shield_ticks_left()
	if left <= 0 or left >= SHIELD_WARNING_TICKS: return 0.0
	# One soft glint in the final half-second; keep the shield fully opaque.
	var phase:= 1.0 - float(left) / SHIELD_WARNING_TICKS
	return 0.5 - 0.5 * cos(TAU * phase)


func shield_contact(r) -> void:
	blocked += 1
	cue("shield_block")
	flash("shield", Pose.world_socket(r.p, "hands", Vector2(10.0, -17.0)) + Vector2(float(r.p.face) * 5.0, -3.0), r.p.face, 17)



func block_arrow(r, x: float) -> bool:
	var ahead: float = (x - float(r.p.x)) * float(r.p.face)
	if shield <= 0 or ahead < -2.0 or ahead >= 16.0: return false
	shield_contact(r)
	return true

func hurt_filter(r, from: float, melee: bool = true, attacker: Dictionary = {}) -> bool:
	var frontal: bool = (from - float(r.p.x)) * float(r.p.face) > 0.0
	if melee and shield > 0 and frontal:


		var m:= attacker
		if m.is_empty():
			for candidate in r.mobs:
				if candidate.hp > 0 and is_equal_approx(candidate.x, from):
					m = candidate
					break
		if not m.is_empty() and m.hp > 0 and (r.p.x - m.x) * m.face > 0.0 and not Guard.active(m, r.elapsed):
			m.mode = "stagger"; m.age = 0; m.recoil = float(r.p.face) * 3.4
			m["legacy_stun"] = 120
		shield_contact(r)
		return true
	if roll > 0: return true
	if ward > 0:
		ward -= 1; r.p.iframe = 55
		cue("ward_pop")
		flash("rage", point(r) + Vector2(0.0, -16.0), r.p.face)
		return true
	return false



func rear_pass(r, m: Dictionary, from_x: float) -> bool:
	if roll <= 0 or absf(m.x - r.p.x) > r.BODY_SEPARATION + 0.001: return false
	var key: int = r.mobs.find(m)
	if not roll_contacts.has(key):
		roll_contacts[key] = (m.x - from_x) * roll_dir >= 0.0 and int(m.face) == roll_dir
	return roll_contacts[key]

func rolling_through(r, m: Dictionary) -> bool:
	return roll > 0 and not roll_contacts.is_empty() and roll_contacts.get(r.mobs.find(m), false)

func ground_ok() -> bool:
	return rail == 0 and anchor.is_empty()

func special_y() -> bool:
	return flight > 0 or rail != 0 or aiming or not anchor.is_empty()

func wall_side(r, intent: float) -> int:
	if absf(intent) < 0.1: return 0
	var side:= 1 if intent > 0.0 else -1
	# The existing terrain index includes a 64-unit pad and full moving strokes.
	for i: int in r._terrain_at(float(r.p.x)):
		var t: Dictionary = r.platforms[i]
		if t.kind != "floor" or t.lane != r.p.lane: continue
		var edge: float = t.x0 if side == 1 else t.x1
		var dx: float = (edge - float(r.p.x)) * side
		if dx >= 0.0 and dx <= 6.5 and r.p.y > t.y + 3.0 and r.p.y < t.y + 100.0: return side
	return 0


func overhead(r) -> Dictionary:
	var best: Dictionary = {}
	var x:= float(r.p.x)
	var head_y:= float(r.p.y) - 28.0
	var nearest:= 122.0
	for i: int in r._terrain_at(x):
		var t: Dictionary = r.platforms[i]
		if t.lane != r.p.lane or not str(t.kind) in ["shelf", "floor", "moving", "fragile"]: continue
		if x < float(t.x0) + 2.0 or x > float(t.x1) - 2.0: continue
		var height:= head_y - float(t.y)
		if height < 0.0 or height > nearest: continue
		nearest = height
		best = {"at": Vector2(x, t.y), "lane": t.lane, "tile": t, "ratio": inverse_lerp(float(t.x0), float(t.x1), x)}
	if nearest < 5.0 or best.is_empty() or best.tile.kind != "shelf" or best.tile.x1 - best.tile.x0 < 12.0: return {}
	for i: int in r._terrain_at(x):
		var t: Dictionary = r.platforms[i]
		if t != best.tile and t.lane == r.p.lane and t.x0 < x + 5.0 and t.x1 > x - 5.0 and t.y < best.at.y and t.y > best.at.y - 37.0: return {}
	for h in r.data.get("hazards", []):
		if h.lane == r.p.lane and h.x0 < x + 5.0 and h.x1 > x - 5.0 and absf(h.y - best.at.y) < 37.0: return {}
	return best

func release_rope() -> void:
	if anchor.is_empty(): return
	rope_release_lift = rope_lift
	rope_release_tick = step_loop
	rope_visual = {"phase": "release", "age": 0, "at": anchor.at, "virtual": anchor.get("virtual", false)}
	anchor = {}
	cue("rope_release")




func toss_from_rope(r, c: Dictionary) -> void:
	var v:= Vector2(r.p.vx, r.p.vy)
	var steer:= float(c.get("axis", 0.0))
	var facing:= signf(steer) if absf(steer) > 0.12 else float(r.p.face)

	var deadband:= 0.35 if pull_length < 20.0 else 0.25
	var d:= signf(v.x) if absf(v.x) > deadband else facing
	var jumping:= bool(c.get("jump", false))
	release_vx = clampf(v.x * 1.45 + d * maxf(2.6, v.length() * 0.45), -7.5, 7.5)
	var lift:= minf(v.y * 1.35 - 3.2, -4.2)
	if jumping:
		release_vx = clampf(release_vx + d * 1.2, -8.5, 8.5)
		lift -= 1.3

	r.buffer = 0; r.coyote = 0; r.support = -1; r.released = true
	r.p.ground = false; r.p.vx = release_vx; r.p.vy = maxf(-8.5, lift)
	c.jump = false
	rope_impulse_pending = true
	release_rope()

func advance_rope(r, c: Dictionary) -> void:
	rope_prev_cel = rope_fall_start if not anchor.is_empty() else 9.0
	rope_prev_lift = rope_lift
	if not on_top.is_empty():


		rope_prev_lift += on_top.at.y - r.p.y
	rope_settle = maxi(0, rope_settle - 1)
	if not rope_visual.is_empty():
		rope_visual.age += 1
		if rope_visual.phase in ["miss", "release"] and rope_visual.age > 15: rope_visual = {}
	if not anchor.is_empty():
		if not bool(anchor.get("virtual", false)):
			var t: Dictionary = anchor.tile
			anchor.at = Vector2(lerpf(t.x0, t.x1, anchor.ratio), t.y)
		if not bool(c.get("rope_hold", false)) or bool(c.get("jump", false)):
			toss_from_rope(r, c)
		else:
			var rope_age:= int(rope_visual.get("age", 0))
			if rope_age == 4: cue("rope_tension")
	if rope_launch <= 0: return
	rope_launch -= 1
	if rope_launch > 0: return
	var current:= overhead(r) if not rope_target.is_empty() else {}
	var same: bool = not current.is_empty() and current.get("tile", {}) == rope_target.get("tile", {})
	if bool(rope_target.get("virtual", false)):
		same = bool(current.get("virtual", false)) and current.lane == rope_target.lane and absf(float(r.p.x) - rope_target.at.x) < 27.0
	if same and bool(c.get("rope_hold", false)) and spend("rope"):
		release_vx = 0.0; rope_impulse_pending = false
		anchor = rope_target.duplicate()
		pull_length = Vector2(r.p.x, r.p.y - 23.0).distance_to(anchor.at)
		push = Vector2(r.p.vx * 0.8 + float(r.p.face) * 1.2, r.p.vy)
		rope_visual = {"phase": "tight", "age": 0, "virtual": anchor.get("virtual", false)}
		cue("rope_hook")
	else:
		rope_visual = {"phase": "miss", "age": 0, "at": rope_visual.at}
	rope_target = {}

func before(r, original: Dictionary) -> Dictionary:
	var c:= original.duplicate()
	sounds.clear()
	was_ground = bool(r.p.ground)
	last_rail = rail
	step_loop += 1
	bow_cancel_ticks = maxi(0, bow_cancel_ticks - 1)
	if reload == 205: cue("bow_draw")
	if reload == 166: cue("bow_latch")
	if reload == 131: cue("bow_bolt_seat")
	if roll == 1: cue("roll_land")
	if fire_lock > 0: fire_lock -= 1
	kick_delay = maxi(0, kick_delay - 1)
	if rail == 0: wall_energy = minf(100.0, wall_energy + 100.0 / 180.0)
	_shield_held_for_display = bool(c.get("skill_hold", false))
	if shield > 0:
		shield_age += 1
		if shield_age >= SHIELD_MAX_TICKS or (shield_age >= SHIELD_MIN_TICKS and not bool(c.get("skill_hold", false))):
			shield = 0; motion_age = 0; cue("shield_lower")
	if flight > 0: wing_clock += 1
	advance_rope(r, c)
	for k in cooldowns.keys():
		cooldowns[k] = maxi(0, int(cooldowns[k]) - 1)
	if flight == 1: stop_wings(r)
	for i in range(effects.size() - 1, -1, -1):
		effects[i].time -= 1
		if effects[i].time <= 0: effects.remove_at(i)
	if charges.roll < 2 and cooldowns.get("roll_refill", 0) == 0:
		charges.roll += 1
		if charges.roll < 2: cooldowns.roll_refill = 300
	reload = maxi(0, reload - 1)
	flight = maxi(0, flight - 1); roll = maxi(0, roll - 1); rage = maxi(0, rage - 1)
	if rage == 0: ward = 0
	up = clampf(float(c.get("climb_y", 0.0)), -1.0, 1.0)
	flight_axis = clampf(float(c.get("axis", 0.0)), -1.0, 1.0)
	rail = 0
	if plunge_left > 0: plunge_left -= 1
	if plunge_left == 0: plunge = false
	if r.p.ground:
		extra = true; plunge = false; wall_height = 0.0; second_jump_y = INF; spike_extra = false
	if not r.p.ground and bool(c.get("jump", false)) and ((c.get("parkour", "") == "double_jump" and r.coyote <= 0) or spike_extra):
		c.jump = false
		if spike_extra or extra: c.skill = "double_jump"
	if not mark.is_empty(): mark.ttl -= 1
	var k:= str(c.get("skill", ""))
	motion_age += 1
	if r.p.hp <= 0: return c


	if r.p.attack > 0 and k in ["shield", "rope", "roll", "crossbow"]: k = ""
	if not pending_pose.is_empty():
		wind_left -= 1
		if wind_left <= 0:
			k = pending_pose; pending_pose = ""
			begin_pose(k)
		else: k = ""
	elif k == "rope" and anchor.is_empty() and rope_launch == 0 and charges.rope > 0:
		pending_pose = k; wind_left = int(WIND[k]); begin_pose(k); k = ""
	elif k == "crossbow" and cooldowns.get(k, 0) == 0 and charges.crossbow > 0:
		begin_pose(k)
	elif k in ["double_jump", "downslash"] and not r.p.ground:
		begin_pose(k)
	if aiming:
		var desired: Vector2 = c.get("aim", Vector2.ZERO)
		if desired.length_squared() > 0.01: aim = desired.normalized()
		if absf(aim.x) > 0.15: r.p.face = 1 if aim.x > 0.0 else -1
	match k:
		"fireball":
			if r.p.attack == 0 and r.cooldown == 0 and spend(k):
				fire_pending = true; cooldowns[k] = 40; fire_lock = 22; begin_pose(k); cue("fire_cast")
		"crossbow":
			if aiming:
				if spend(k):
					crossbow_release = aim
					cooldowns[k] = 240; reload = 240
				aiming = false
			elif cooldowns.get(k, 0) == 0 and charges.crossbow > 0:
				bow_cancel_ticks = 0
				aiming = true; aim = Vector2(r.p.face, 0)
				cue("bow_lift")
		"cancel":
			if aiming:
				bow_cancel_from = minf(12.0, motion_age * 0.78)
				bow_cancel_ticks = 16
				aiming = false; cooldowns.crossbow = 60; cue("bow_cancel")
		"shield":
			if anchor.is_empty() and spend(k): shield = 1; shield_age = 0; cooldowns[k] = 120; begin_pose(k); cue("shield_lift")
		"rage":
			if spend(k):
				r.p.hp = maxi(0, r.p.hp - 1); r.p.iframe = 28; ward += 2; rage = 1800; cooldowns[k] = 480
				if r.p.hp == 0: r.state = "dead"; r.result = "dead"
				cue("rage_surge")
				flash(k, point(r) + Vector2(0.0, -14.0), r.p.face, 34)
		"roll":
			if roll == 0 and anchor.is_empty() and spend(k):
				begin_pose(k); cue("roll_start"); roll = ROLL_DURATION; roll_dir = int(r.p.face)
				r.p.iframe = maxi(r.p.iframe, 14); roll_contacts.clear()
				if cooldowns.get("roll_refill", 0) == 0: cooldowns.roll_refill = 300
				flash(k, point(r) + Vector2(0.0, -8.0), r.p.face)
		"rewind":
			if mark.is_empty() and charges.rewind > 0:
				begin_pose(k)
				cue("seal_set")
				mark = {"at": point(r), "hp": r.p.hp, "face": r.p.face, "lane": r.p.lane, "ttl": 3600}
				flash(k, point(r) + Vector2(0.0, -17.0), r.p.face)
			elif not mark.is_empty(): recall(r)
		"rope":
			if anchor.is_empty() and rope_launch <= 0 and charges.rope > 0:
				rope_target = overhead(r)
				rope_launch = 8
				rope_settle = 0
				cue("rope_throw")
				rope_visual = {"phase": "cast", "age": 0, "at": rope_target.get("at", point(r) + Vector2(0.0, -97.0)), "virtual": rope_target.get("virtual", false)}
		"wings":
			if flight > 0: stop_wings(r)
			elif spend(k):
				release_rope()
				flight = WING_DURATION; wing_clock = 0; roll = 0; rail = 0; aiming = false
				r.p.ground = false; r.support = -1; r.coyote = 0; r.buffer = 0; r.p.vx = 0.0; r.p.vy = 0.0
				cue("wing_open")
		"double_jump":
			if not r.p.ground and (extra or spike_extra) and flight == 0 and rail == 0 and anchor.is_empty() and not aiming:
				var bounced:= spike_extra
				spike_extra = false; extra = false; r.jump()
				r.p.vy = -4.0 if not bounced else -3.2; second_jump_y = float(r.p.y) - 34.0
				cue("double_jump")
				flash(k, point(r) + Vector2(0.0, -1.0), r.p.face)
		"downslash":
			if not r.p.ground and r.p.vy > 0.0 and not plunge and not aiming and flight == 0 and rail == 0 and anchor.is_empty() and r.cooldown == 0:
				plunge = true; plunge_left = 12; dive_contacts.clear(); r.cooldown = 22; flash(k, point(r) + Vector2(0.0, -6.0), r.p.face, 22); cue("dive_wind")
	if not mark.is_empty() and mark.ttl <= 0: recall(r)
	var willing: bool = bool(c.get("grip", false)) or (c.get("parkour", "") == "wall_jump" and bool(c.get("hold", false)))
	if willing and not r.p.ground and flight == 0 and kick_delay == 0 and not aiming:
		var toward:= float(c.get("axis", 0.0))
		rail = wall_side(r, float(last_rail) if last_rail != 0 else toward) if last_rail != 0 or bool(c.get("jump", false)) or bool(c.get("grip", false)) else 0
		if rail != 0:
			wall_energy = maxf(0.0, wall_energy - 100.0 / 180.0)
			c.jump = false
			if last_rail == 0: cue("wall_grip")
			elif up < 0.0 and wall_energy > 0.0 and step_loop % 21 == 0: cue("wall_climb")
			if k == "wall_jump":
				var outward:= int(signf(toward)) if absf(toward) > 0.1 else - rail
				r.jump(); r.p.vy = -5.4; release_vx = 4.2 * outward; r.p.face = outward; c.axis = outward
				flash("wall_jump", point(r) + Vector2(rail * 4.0, -12.0), - rail); rail = 0; kick_delay = 12
				begin_pose("wall_kick"); cue("wall_kick")
	if flight > 0 or aiming or crossbow_release != Vector2.ZERO or rail != 0 or not anchor.is_empty():
		c.jump = false; c.hold = true; c.down = false; r.buffer = 0
	if aiming or crossbow_release != Vector2.ZERO: c.axis = 0.0
	if flight > 0 and wing_clock % WING_BEAT_PERIOD == WING_DOWNSTROKE:
		cue(["wing_beat", "wing_beat_b", "wing_beat_c"][floori(float(wing_clock) / WING_BEAT_PERIOD) % 3])
	if shield > 0 or not pending_pose.is_empty() or aiming or reload > 0 or cooldowns.get("crossbow", 0) > 0 or fire_lock > 0 or roll > 0 or plunge or rope_launch > 0 or not anchor.is_empty():
		c.attack = false; c.attack_pulse = false; r.attack_wait = 0; r.follow.clear()
	if roll > 0: c.axis = roll_dir
	publish_pose(r)
	return c

func recall(r) -> void:
	var at: Vector2 = mark.at
	if not spend("rewind"): mark.clear(); return
	begin_pose("rewind")
	cue("seal_recall")
	flash("rewind", point(r) + Vector2(0.0, -16.0), r.p.face)
	r.p.x = at.x; r.p.y = at.y; r.p.hp = mark.hp; r.p.face = mark.face; r.p.lane = mark.lane
	r.p.vx = 0.0; r.p.vy = 0.0; r.p.iframe = 45; r.knock = 0; r.support = -1; r.p.ground = false

	r.ignore = -1; r.drop = 0
	release_rope(); release_vx = 0.0; roll = 0
	mark.clear()
	flash("rewind", at + Vector2(0.0, -16.0), r.p.face, 36)

func stop_wings(r) -> void:
	flight = 0
	cooldowns.wings = WING_COOLDOWN
	r.p.vx = 0.0; r.p.vy = 0.0
	cue("wing_close")

func rope_reels() -> bool:
	return true

func velocity(r) -> void:
	if not on_top.is_empty():
		r.p.x = on_top.at.x; r.p.y = on_top.at.y; r.p.vx = 0.0; r.p.vy = 0.0
		on_top = {}
		return
	if shield > 0: r.p.vx = 0.35 * flight_axis * r.SPEED
	if release_vx != 0.0:
		if r.p.ground or r.knock > 0:
			release_vx = 0.0; rope_impulse_pending = false
		elif rope_impulse_pending:

			r.p.vx = release_vx
			rope_impulse_pending = false
		else:
			release_vx *= 0.985
			if release_vx * flight_axis < 0.0:
				release_vx = move_toward(release_vx, 0.0, absf(flight_axis) * 0.25)
			r.p.vx = release_vx + flight_axis * 0.45
			if absf(release_vx) < 0.1: release_vx = 0.0
	if roll > 0: r.p.vx = ROLL_SPEED * roll_dir
	if aiming:
		r.p.vx = 0.0
		r.p.vy = 0.0 if r.p.ground else minf(1.5, float(r.p.vy) + 0.085)
	if rail != 0:
		r.p.vx = 0.0
		r.p.vy = 0.65 if up <= 0.0 else 2.2
		if up < 0.0 and wall_energy > 0.0 and wall_height < 360.0:
			var step:= minf(3.0, 360.0 - wall_height)
			r.p.vy = - step; wall_height += step
	if flight > 0:
		var v:= Vector2(flight_axis, up).limit_length(1.0) * WING_SPEED
		r.p.ground = false; r.support = -1; r.p.vx = v.x; r.p.vy = v.y
		if absf(flight_axis) > 0.1: r.p.face = 1 if flight_axis > 0.0 else -1
	if is_finite(second_jump_y) and float(r.p.y) < second_jump_y and r.p.vy < 0.0: r.p.y = second_jump_y; r.p.vy = 0.0
	if plunge: r.p.vy = maxf(float(r.p.vy), 2.8)
	if not anchor.is_empty():
		var at: Vector2 = anchor.at
		var rel:= point(r) + Vector2(0.0, -23.0) - at
		var normal:= rel.normalized() if rel.length_squared() > 1.0 else Vector2.DOWN
		push = (push + Vector2(0.0, 0.34) + Vector2(normal.y, - normal.x) * flight_axis * 0.28) * 0.996
		if rope_reels(): pull_length = maxf(14.0, pull_length - 0.35)
		var next: Vector2 = (rel + push).limit_length(pull_length)


		var min_y:= 16.0 if rope_reels() else 14.0
		if next.y < min_y:
			next.y = min_y
			var reach:= sqrt(maxf(0.0, pull_length * pull_length - min_y * min_y))
			next.x = clampf(next.x, - reach, reach)
		var v: Vector2 = next - rel
		r.p.ground = false; r.support = -1; r.p.vx = v.x; r.p.vy = v.y; push = v
		if pull_length <= 14.0:
			if bool(anchor.get("virtual", false)):

				release_vx = r.p.vx
				release_rope()
			else:
				on_top = anchor
				rope_settle = 13
				anchor = {}; rope_visual = {}
				cue("rope_release")

func damage(r, m: Dictionary, amount: float, kind: String, at: Vector2, travel: int = 0, incoming_x: float = INF) -> void:

	var facing:= travel if travel != 0 else int(r.p.face)
	cue({"fireball": "fire_explosion", "crossbow": "bow_hit", "downslash": "dive_hit"}.get(kind, "dive_hit"))
	if m.has("oath_hits"):
		# Do not stagger, spend drops or paint a second hit on the temporary
		# target. An earlier projectile keeps its own side if the hero moved.
		var source_x:=float(r.p.x)
		if travel!=0:source_x=float(m.x)-float(travel)
		elif is_finite(incoming_x):source_x=incoming_x # vertical impact
		m.oath_hits.append([amount,0,source_x])
		flash(kind, at, facing, 25)
		return
	var was_alive: bool = m.hp > 0.0
	m.hp = maxf(0.0, m.hp - amount); m.flash = 13
	if was_alive: r.coins.drop_for(r, m, Vector2(float(m.x), float(m.y) - 14.0))
	if not Guard.hit(m, r.elapsed):
		m.mode = "stagger"; m.age = 0; m.recoil = 1.8 * facing
	r.impact_events.append({"at": at, "face": facing, "kind": "hit"})
	var side:= facing
	if not is_zero_approx(m.x - at.x): side = 1 if m.x > at.x else -1
	r.queue_damage_fx(Vector2(m.x - side * 2.5, clampf(at.y, m.y - 24.0, m.y - 9.0)), side, "enemy")
	flash(kind, at, facing, 25)

func after(r) -> void:


	if release_vx != 0.0:
		var at_edge: bool = (r.p.x <= 20.0 and release_vx < 0.0) or (r.p.x >= r.data.length - 20.0 and release_vx > 0.0)
		if r.p.ground or is_zero_approx(r.p.vx) or at_edge:
			release_vx = 0.0
			r.p.vx = clampf(r.p.vx, - r.SPEED, r.SPEED) if r.p.ground else 0.0

	if r.p.ground and flight == 0:
		r.p.erase("wing_relaxed")
		r.p.erase("wing_folding")
	if r.p.ground and not was_ground: cue("boots_land")


	if motion == "rewind" and (not r.p.ground or absf(r.p.vx) > 0.1 or r.p.attack > 0 or r.knock > 0):
		motion = ""
		if r.p.get("skill_pose", {}).get("name", "") == "rewind": r.p.erase("skill_pose")


	if fire_pending:
		fire_pending = false
		fire(r, "fireball", Vector2(r.p.face, 0.0))
	for i in range(bolts.size() - 1, -1, -1):
		var b: Dictionary = bolts[i]
		b.last = b.at
		var actual: Vector2 = b.vel.limit_length(b.left)
		b.at += actual; b.left -= actual.length()
		var remove: bool = b.left <= 0.001 or b.at.x <= 20.0 or b.at.x >= r.data.length - 20.0


		# The final segment was already clipped to the remaining range.
		# Resolve its valid contacts before retiring the projectile.
		var victim: Dictionary = {}
		var closest:= INF
		var contact_y:= 0.0
		# Cheap conservative AABB rejection before the exact swept-circle test.
		var min_x:=minf(b.last.x,b.at.x)-14.0
		var max_x:=maxf(b.last.x,b.at.x)+14.0
		var min_y:=minf(b.last.y,b.at.y)-14.0
		var max_y:=maxf(b.last.y,b.at.y)+14.0
		for m in r.mobs:
			if m.hp <= 0 or m.lane != b.lane: continue
			if m.x<min_x or m.x>max_x:continue
			# Include BOTH the normal body circle and the flyer's lower circle.
			if m.y-7.0<min_y or m.y-15.0>max_y:continue
			var center:= Vector2(m.x, m.y - 15.0)
			var near:= Geometry2D.get_closest_point_to_segment(center, b.last, b.at)
			var touches:= center.distance_to(near) < 14.0
			var bat: bool = m.get("kind", "") == StormBat.ID
			# Keep the original swept test. Add only the low body circle for
			# stormflyers, centered on the rendered pin (m.y - 7).
			if not touches and bat:
				center.y = float(m.y) - 7.0
				near = Geometry2D.get_closest_point_to_segment(center, b.last, b.at)
				touches = center.distance_to(near) < 12.0
			var depth: float = b.last.distance_to(near)
			if not touches or depth >= closest: continue
			if r.wall_between(b.last.x, near.x, near.y): continue
			# A body's radius can overlap the last swept point from behind a
			# solid edge. Reject that occluded overlap, not the whole last step.
			if not r.wall_between(near.x, center.x, near.y):
				victim = m; closest = depth
				contact_y = float(m.y) - (7.0 if bat else 14.0)
		var hit_target: bool = not victim.is_empty()
		if hit_target:
			damage(r, victim, b.damage, b.kind, Vector2(victim.x, contact_y), int(signf(b.vel.x)), b.last.x); remove = true
		elif r.wall_between(b.last.x, b.at.x, b.at.y):
			flash(b.kind, b.at, r.p.face); remove = true
			cue("fire_explosion" if b.kind == "fireball" else "bow_hit")
		if remove: bolts.remove_at(i)


	if crossbow_release != Vector2.ZERO:
		fire(r, "crossbow", crossbow_release)
		crossbow_release = Vector2.ZERO
		cue("bow_shot")
	if plunge:
		for m in r.mobs:
			if m.hp > 0 and m.lane == r.p.lane and absf(m.x - r.p.x) < 14.0 and r.p.y > m.y - 56.0 and r.p.y < m.y:
				# Preserve find() identity/equality semantics, but only for possible hits.
				var key: int = r.mobs.find(m)
				if dive_contacts.has(key):continue
				dive_contacts[key] = true
				damage(r, m, 1.0 + (1.0 if rage > 0 else 0.0), "downslash", Vector2(m.x, m.y - 15.0))
		for sp in r.data.hazards:
			if sp.lane == r.p.lane and r.p.x > sp.x0 - 4.0 and r.p.x < sp.x1 + 4.0 and absf(r.p.y - sp.y) < 8.0:
				r.p.y = sp.y - 0.01
				spike_extra = true; bounce(r); return
		if r.p.ground: plunge = false; flash("downslash", point(r), r.p.face); cue("dive_hit")

func bounce(r) -> void:
	plunge = false; r.jump(); r.p.vy = -9.2; r.p.vx *= 0.35; r.released = true; r.p.iframe = maxi(r.p.iframe, 1)
	begin_pose("bounce"); publish_pose(r)
	cue("dive_bounce")
	flash("downslash", point(r), r.p.face)

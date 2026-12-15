extends RefCounted

const WARNING: = 32
const SPEED: = 2.85
const TAIL: = 9.0

static func phase(shaft: Dictionary, clock: int) -> int:
	return posmod(clock + int(shaft.phase), int(shaft.period))

const SIDE_SPEED: = 4.6
const STONE_DROP: = 20
const STONE_REST: = 21
const STONE_RISE: = 47
const STONE_RESET: = 129
static func rock_y(t: Dictionary, age: int) -> float:
	var step: = age - WARNING
	if step < 0: return t.head
	if step <= STONE_DROP: return lerpf(t.head, t.y, pow(float(step) / STONE_DROP, 1.65))
	if step <= STONE_DROP + STONE_REST: return t.y
	return lerpf(t.y, t.head, smoothstep(0.0, float(STONE_RISE), float(step - STONE_DROP - STONE_REST)))

static func special_step(r, t: Dictionary, i: int) -> void :
	var rock: bool = t.axis == "rock"
	var start: = 0
	var age: = 0
	if rock:
		start = int(r.trap_started.get(i, -1))
		if start < 0 or r.clock - start >= STONE_RESET:

			if t.get("requires_door", false) or absf(t.x - r.p.x) > 58.0: return
			start = r.clock
			r.trap_started[i] = start
		age = r.clock - start
	else:
		age = phase(t, r.clock)
		start = r.clock - age
	if age == 0: r.trap_events.append({"x": t.x, "cue": "shaft_tick"})
	if age == WARNING: r.trap_events.append({"x": t.x, "cue": "shaft_drop"})
	if rock and age == WARNING + STONE_DROP: r.trap_events.append({"x": t.x, "cue": "land"})
	if age < WARNING or r.trap_spent.get(i, -1) == start: return
	if rock:
		var cy: = rock_y(t, age)
		if absf(t.x - r.p.x) < r.HALF + 7.0 and cy + 10.0 > r.p.y - 28.0 and cy - 10.0 < r.p.y:
			if r.hurt(t.x, false, false): r.trap_spent[i] = start
		return
	var distance: float = (age - WARNING) * SIDE_SPEED
	if distance > float(t.range): return
	var tip: float = t.x + t.dir * distance
	if t.y < r.p.y - 28.0 or t.y > r.p.y: return

	var shot_side: float = r.p.x - 36.0 * t.dir
	if absf(tip - r.p.x) < r.HALF + TAIL:
		if r.skills != null and r.skills.block_arrow(r, shot_side):
			r.trap_spent[i] = start
		elif r.p.iframe == 0 and (r.hurt(shot_side, false, false) or r.p.iframe > 0): r.trap_spent[i] = start

static func step(r) -> void :
	for i in range(r.data.get("traps", []).size()):
		var t: Dictionary = r.data.traps[i]
		if t.lane != r.p.lane or absf(t.x - r.p.x) > 360.0 or (t.get("requires_door", false) and not r.storm_door): continue
		if str(t.get("axis", "y")) != "y":
			special_step(r, t, i)
			continue
		var age: = phase(t, r.clock)
		if age == 0: r.trap_events.append({"x": t.x, "cue": "shaft_tick"})
		elif age == WARNING: r.trap_events.append({"x": t.x, "cue": "shaft_drop"})
		var flight: = age - WARNING
		if flight < 0: continue
		var tip: = float(t.head) + float(flight) * SPEED
		if tip > float(t.y) or r.trap_spent.get(i, -1) == r.clock - age: continue
		var top: float = r.p.y - 28.0
		if tip < top or float(r.p.y) <= tip - maxf(TAIL, SPEED): continue


		if r.skills != null and r.skills.block_arrow(r, t.x):
			r.trap_spent[i] = r.clock - age
			continue
		if absf(float(r.p.x) - float(t.x)) > r.HALF + 1.4 or r.p.iframe > 0: continue

		if r.hurt(t.x, false, false) or r.p.iframe > 0: r.trap_spent[i] = r.clock - age

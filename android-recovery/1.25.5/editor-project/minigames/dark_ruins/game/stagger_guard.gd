extends RefCounted


const PROFILES: = {"blade_pursuer": Vector3i(2, 120, 180)}

static func active(m: Dictionary, now: int) -> bool:
	return float(m.get("hp", 0.0)) > 0.0 and now < int(m.get("armor_until", -1))

static func hit(m: Dictionary, now: int) -> bool:
	var kind: = str(m.get("kind", ""))
	if not PROFILES.has(kind) or float(m.get("hp", 0.0)) <= 0.0: return false
	if active(m, now): return true
	var rule: Vector3i = PROFILES[kind]
	var ticks: Array = m.get("armor_hit_ticks", [])
	while not ticks.is_empty() and now - int(ticks[0]) > rule.y:
		ticks.pop_front()
	ticks.append(now)
	if ticks.size() < rule.x:
		m.armor_hit_ticks = ticks
		return false
	m.erase("armor_hit_ticks")
	m.armor_until = now + rule.z
	if m.get("mode", "") == "stagger":
		m.mode = "patrol" if m.get("hunter_ground", true) else "leap"
		m.age = 0
		m.recoil = 0.0
	m.erase("legacy_stun")
	return true

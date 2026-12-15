extends RefCounted
# Keep the shipped pursuit rules as the single source of hit windows,
# recovery and hit-stop timing. The shout is an additional action lock,
# not damage immunity and not a new timed armor charge.
const Native = preload("res://minigames/dark_ruins/game/stagger_guard.gd")

static func channeling(m:Dictionary)->bool:
	return m.hp>0.0 and m.get("mode","") in ["inhale","roar"]

static func active(m:Dictionary, now:int)->bool:
	match m.get("kind",""):
		"ruin_archer","ruin_ram":return false
		"ruin_caller":
			if channeling(m):return true
	return Native.active(m,now)

static func hit(m:Dictionary, now:int)->bool:
	var kind=m.get("kind","")
	match kind:
		"ruin_archer","ruin_ram":
			# No inherited hit window, including when sent to a rally point.
			# Leave legacy_stun intact: it also owns the ram's self-stun.
			m.erase("armor_hit_ticks")
			m.erase("armor_until")
			return false
		"ruin_leaper","ruin_caller":
			# Hits during a protected cast neither build nor refresh the
			# normal counter. Existing windows keep their original deadline.
			var protected_now:bool=kind=="ruin_caller" and channeling(m)
			if not protected_now:
				# Native.hit is synchronous and self-contained. Restore identity
				# immediately before any effects, AI, death or loot callback.
				m.kind="blade_pursuer"
				protected_now=Native.hit(m,now)
				m.kind=kind
			if protected_now:
				# A magic hit can trigger the guard midway through a sword
				# push. Do not let a stale displacement resume upon expiry.
				m.erase("shove_tick")
				m.erase("shove_px")
				return true
			return false
	return Native.hit(m,now)

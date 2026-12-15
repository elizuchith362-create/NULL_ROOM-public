extends "res://minigames/dark_ruins/game/campaign_magic.gd"

# A hook on the screen edge is a pivot, not a ledge. Keep the original
# pendulum, controls, charge and release impulses; only gate the winch.
func rope_reels() -> bool:
	return not bool(anchor.get("virtual", false)) and super.rope_reels()

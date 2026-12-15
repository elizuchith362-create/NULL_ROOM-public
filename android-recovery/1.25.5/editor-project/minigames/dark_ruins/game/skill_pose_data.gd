extends RefCounted
const FRAMES: = 28
const IDS: = ["fireball", "crossbow", "shield", "rope", "rewind", "roll", "rage", "double_jump", "wall_jump", "wings", "downslash", "wall_kick", "bounce"]
const AUTHORED_FOOT: = Vector2(115, 232)
const GAME_PIXELS_PER_ART_PIXEL: = 34.0 / (0.76 * 256.0)
const BOW_STEPS: = 37
const BOW_COLS: = 10
static var table: Dictionary = {}
const BowStance = preload("res://minigames/dark_ruins/game/bow_stance.gd")
const BowMounts = preload("res://minigames/dark_ruins/game/crossbow_angle_mounts.gd")
static func bow_angle_index(heading: Vector2, released: bool) -> int:
	var angle: = rad_to_deg(atan2(heading.y, absf(heading.x)))
	return clampi(roundi((angle + 90.0) / 5.0), 0, BOW_STEPS - 1) + (BOW_STEPS if released else 0)
static func bow_socket(field: String, n: int) -> Vector2:
	if field in ["pins", "muzzles"] and BowStance.active(n): return BowStance.pose(n)[field]
	var arr: Array = []
	match field:
		"pins": arr = BowMounts.PINS
		"muzzles": arr = BowMounts.MUZZLES
		"axis": arr = BowMounts.AXIS
	return arr[n] if n >= 0 and n < arr.size() else Vector2.ZERO
static func index(hero: Dictionary) -> int:
	var p: Dictionary = hero.get("skill_pose", {})
	var name: = str(p.get("name", ""))
	var row: = IDS.find(name)
	if name == "rope" and int(hero.get("face", 1)) < 0: row = IDS.size()
	return -1 if row < 0 else row * FRAMES + clampi(roundi(float(p.get("progress", 0.0)) * float(FRAMES - 1)), 0, FRAMES - 1)
static func socket(field: String, n: int) -> Vector2:
	if table.is_empty():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://minigames/dark_ruins/art/painted/skill_cape_pins.json"))
		if data is Dictionary: table = data
	var arr: Array = table.get(field, [])
	if n < 0 or n >= arr.size(): return Vector2.ZERO
	return Vector2(arr[n][0], arr[n][1])
static func world_socket(hero: Dictionary, field: String, fallback: Vector2) -> Vector2:
	var pos: = Vector2(hero.x, hero.y)
	var d: = 1.0 if hero.face >= 0 else -1.0
	var view: = socket(field, index(hero))
	if view == Vector2.ZERO: return pos + Vector2(fallback.x * d, fallback.y)
	var offset: Vector2 = (view - AUTHORED_FOOT) * GAME_PIXELS_PER_ART_PIXEL
	return pos + Vector2(offset.x * d, offset.y)

static func crossbow_muzzle(hero: Dictionary) -> Vector2:
	var rotated: = bow_socket("muzzles", int(hero.get("bow_variant", -1)))
	if rotated != Vector2.ZERO:
		var offset: Vector2 = (rotated - AUTHORED_FOOT) * GAME_PIXELS_PER_ART_PIXEL
		return Vector2(hero.x + offset.x * (1.0 if hero.face >= 0 else -1.0), hero.y + offset.y)
	return world_socket(hero, "muzzles", Vector2(20.0, -25.0))

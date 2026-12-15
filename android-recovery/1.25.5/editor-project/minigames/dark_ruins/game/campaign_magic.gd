extends "res://minigames/dark_ruins/game/skill_lab_rules.gd"


const POOL: = ["fireball", "rope", "shield", "rewind", "roll", "rage", "crossbow"]
const NAMES: = {"fireball": "火球术", "rope": "绳索", "shield": "盾牌", "rewind": "存档点", "roll": "翻滚", "rage": "热血沸腾", "crossbow": "弩箭"}
const DESC: = {
	"fireball": ["朝前方放出火球，造成 3 倍伤害。", "每关可用 4 次。"], 
	"rope": ["按住勾住正上方的平台；上方空着时可勾屏幕上沿。", "左右摆荡，松手飞出，按跳跃甩得更远。每关 3 次。"], 
	"shield": ["按住举盾，挡下正面攻击。面对面格挡可震晕敌人。", "冷却 2 秒。"], 
	"rewind": ["记录位置和生命，再按一次回到记录时的状态。", "60 秒后自动回溯，每关可用 2 次。"], 
	"roll": ["翻滚时短暂无敌。能从背后穿过敌人，正面只能闪避。", "每 5 秒恢复 1 次，最多保存 2 次。"], 
	"rage": ["消耗 1 点生命，获得 2 点临时生命和 1 点额外伤害。", "持续 30 秒，冷却 8 秒。仅剩 1 点生命时使用会死亡。"], 
	"crossbow": ["点按瞄准，调整方向后再按发射，造成 5 倍伤害。", "共 3 发，射程 20 个身位。装填的 4 秒内不能普攻。"]
}
var equipped: String
var screen_ceiling_y: = INF
var swing_grace: = 0

static func offer() -> Array:
	var pool: = POOL.duplicate()
	pool.shuffle()
	return pool.slice(0, 3)

func _init(key: String, stock: int = -1) -> void :
	equipped = key
	if key in CHARGES and key != "roll" and stock >= 0:
		charges[key] = mini(stock, CHARGES[key])

func stock_left() -> int:
	return -1 if equipped == "roll" else int(charges.get(equipped, -1))

func before(r, original: Dictionary) -> Dictionary:
	var c: = original.duplicate()
	for k in ["grip", "parkour", "climb_y"]: c.erase(k)
	var requested: = str(c.get("skill", ""))
	if requested != equipped and not (aiming and requested == "cancel"): c.erase("skill")
	if aiming and c.has("aim") and not c.aim is Vector2: c.erase("aim")


	if equipped == "rope":
		swing_grace = 3 if absf(float(c.get("axis", 0.0))) > 0.12 else maxi(0, swing_grace - 1)
	return super.before(r, c)

func after(r) -> void :
	super.after(r)


	if not r.p.has("skill_pose") or (r.p.attack <= 0 and r.takeoff <= 0): return
	if motion not in ["shield", "rope", "fireball", "roll"]: return
	if shield > 0 or fire_lock > 0 or roll > 0 or rope_launch > 0 or not pending_pose.is_empty() or not anchor.is_empty(): return
	motion = ""
	r.p.erase("skill_pose")



func overhead(r) -> Dictionary:
	var real: = super.overhead(r)
	if not real.is_empty(): return real
	if equipped != "rope" or not is_finite(screen_ceiling_y): return {}
	var x: = float(r.p.x)
	var head_y: = float(r.p.y) - 28.0
	if screen_ceiling_y > head_y - 10.0: return {}
	for tile: Dictionary in r.platforms:
		if str(tile.kind) in ["shelf", "floor", "moving", "fragile"] and tile.lane == r.p.lane and tile.x0 <= x + 3.0 and tile.x1 >= x - 3.0 and tile.y >= screen_ceiling_y and tile.y <= head_y: return {}
	for hazard: Dictionary in r.data.get("hazards", []):
		if hazard.lane == r.p.lane and hazard.x0 <= x + 3.0 and hazard.x1 >= x - 3.0 and hazard.y >= screen_ceiling_y and hazard.y <= head_y: return {}
	return {"at": Vector2(x, screen_ceiling_y), "lane": r.p.lane, "virtual": true}

func rope_reels() -> bool:


	return absf(flight_axis) <= 0.12 and swing_grace == 0

func status() -> String:
	if aiming: return "瞄准中"
	if not mark.is_empty(): return "回溯 %d 秒" % ceili(mark.ttl / 60.0)
	if rage > 0: return "护盾 %d · %d 秒" % [ward, ceili(rage / 60.0)]
	var cd: = int(cooldowns.get(equipped, 0))
	if cd > 0: return "%.1f 秒" % (cd / 60.0)
	if equipped in charges:
		if equipped == "roll" and charges.roll < 2: return "%d / 2   %.1f 秒" % [charges.roll, cooldowns.get("roll_refill", 0) / 60.0]
		return "%d / %d" % [charges[equipped], CHARGES[equipped]]
	return "就绪"

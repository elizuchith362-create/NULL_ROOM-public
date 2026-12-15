extends RefCounted

const PURSUER = preload("res://minigames/dark_ruins/game/blade_pursuer.gd")
const PICKUP_DELAY: = 9
var drops: Array[Dictionary] = []
var picked: Array[String] = []
var claimed: Dictionary = {}

func reset_world() -> void :
	drops.clear()
	picked.clear()

func drop_for(run, m: Dictionary, at: Vector2) -> void :
	if m.hp > 0 or m.get("coin_dropped", false) or not m.has("coin_spawn"): return
	m.coin_dropped = true
	var quantity: = 2 if m.get("kind", "") == PURSUER.ID else 1
	var direction: = float(run.p.face)
	for i in quantity:
		var key: = "%d:%s:%d" % [int(run.data.get("id", 1)), str(m.coin_spawn), i]
		if claimed.has(key): continue
		drops.append({"id": key, "x": at.x, "y": at.y, "vx": (-1.16 if i == 0 else 1.16) * direction if quantity == 2 else 0.42 * direction, 
			"vy": -2.25 - float(i) * 0.3, "age": 0, "bounces": 0, "floor": -1, "lane": int(m.lane), "offset": 0.0})

func solid_at(tile: Dictionary, tick: int) -> bool:
	var age: = tick - int(tile.get("crack_tick", tick))
	return tile.kind != "rescue" and (age < 29 or age >= 175)

func advance(run) -> void :
	for i in range(drops.size() - 1, -1, -1):
		var c: Dictionary = drops[i]
		c.age += 1
		var support: = int(c.floor)
		if support >= 0:
			var tile: Dictionary = run.platforms[support]

			if solid_at(tile, run.clock) and float(tile.x1) - float(tile.x0) > 0.01:
				c.x = float(tile.x0) + float(c.offset)
				c.y = float(tile.y) - 3.0
			else:
				c.floor = -1
		else:
			var was_y: = float(c.y)
			c.x = clampf(float(c.x) + float(c.vx), 4.0, float(run.data.length) - 4.0)
			c.vy = minf(float(c.vy) + 0.27, 5.5)
			c.y = was_y + float(c.vy)
			var nearest: = INF
			var floor_id: = -1
			if c.vy >= 0.0:
				for j in run.platforms.size():
					var tile: Dictionary = run.platforms[j]
					if tile.lane != c.lane or not solid_at(tile, run.clock) or c.x < tile.x0 or c.x > tile.x1: continue
					var surface: = float(tile.y) - 3.0
					if was_y <= surface + 0.02 and c.y >= surface and surface < nearest:
						nearest = surface
						floor_id = j
				if floor_id >= 0:
					c.y = nearest
					c.bounces += 1
					if c.bounces >= 2 or c.vy < 1.2:
						c.floor = floor_id
						c.offset = float(c.x) - float(run.platforms[floor_id].x0)
						c.vx = 0.0;c.vy = 0.0
					else:
						c.vy = - 0.33 * float(c.vy)
						c.vx = float(c.vx) * 0.57
		if c.y > 980.0:
			drops.remove_at(i)
		elif c.age >= PICKUP_DELAY and run.p.hp > 0 and c.lane == run.p.lane and absf(c.x - run.p.x) <= 8.5 and c.y >= run.p.y - 30.0 and c.y <= run.p.y + 3.0:
			var key: = str(c.id)
			if not claimed.has(key):
				claimed[key] = true
				picked.append(key)
			drops.remove_at(i)

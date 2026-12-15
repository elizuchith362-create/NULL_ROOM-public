extends "res://minigames/dark_ruins/game/ash_gallery_art.gd"

var rocks_started: Dictionary = {}
var rigs: Array[Dictionary] = []
func setup(d: Dictionary) -> void :


	var all: Array = d.traps
	var vertical: Array = all.filter( func(t): return not t.has("axis"))
	var backdrop: = d.duplicate()
	backdrop.traps = vertical
	super.setup(backdrop)
	if d.theme == "windwood":
		for spot in [[360.0, "split_oak", -2.8], [1190.0, "bank_stakes", -1.05], [2458.0, "bank_stakes", -1.25], [3100.0, "arched_roots", -2.65], [4200.0, "bank_stakes", -1.1], [4960.0, "waystone", -1.42]]:
			dress_at(spot[0] + 20.0, spot[1], spot[2], d.platforms)
	for pair in movers:
		var plank: Dictionary = d.platforms[pair[0]]
		if not plank.get("fragile", false): continue
		var crack: = Ink.new()
		var w: float = (plank.x1 - plank.x0) * U
		for fraction in [0.34, 0.68]:
			var gx: float = w * fraction
			crack.limb(Vector3(gx, 0.038, - 0.3), Vector3(gx + 0.064, 0.041, - 0.02), 0.012, 0.015, Color("#382e26"), 4)
			crack.limb(Vector3(gx + 0.064, 0.041, - 0.02), Vector3(gx - 0.1, 0.039, 0.3), 0.015, 0.009, Color("#382e26"), 4)
		attach_mesh(pair[1], crack.to_mesh(unlit))
	for n in range(all.size()):
		var spec: Dictionary = all[n]
		if not spec.has("axis"): continue
		var rock: bool = spec.axis == "rock"
		var o: = Vector3(spec.x * U, - spec.head * U, 0.22)
		var anchor: = Ink.new()
		anchor.limb(o + Vector3( - 0.52, 0.34, - 0.6), o + Vector3(0.26, 0.19, 0.1), 0.12, 0.078, Color("#57553c"), 6)
		anchor.box(o + Vector3( - 0.22, - 0.09, - 0.08), o + Vector3(0.2, 0.11, 0.11), Color("#534d36"))
		anchor.box(o + Vector3( - 0.18, - 0.075, 0.11), o + Vector3(0.15, 0.077, 0.18), Color("#292e27"))
		if rock:


			var below: = Vector3(spec.x * U, - (float(spec.y) + 10.0) * U + 0.022, 0.34)
			for side in [-1.0, 1.0]:
				var mark: = below + Vector3(float(side) * 0.43, 0.0, 0.0)
				var dst: = mark + Vector3( - float(side) * 0.21, 0.004, 0.13)
				anchor.limb(mark, dst, 0.024, 0.018, Color("#bf8a55"), 4)
				anchor.limb(mark, dst + Vector3(0.0, 0.0, - 0.26), 0.024, 0.018, Color("#9e6c42"), 4)
		else:

			for j in [1, 2]:
				var pos0: = o + Vector3(float(spec.dir) * (0.31 + 0.15 * j), - 0.004, 0.15)
				anchor.tri(pos0 + Vector3(float(spec.dir) * 0.1, 0, 0), pos0 + Vector3(0, 0.039, 0), pos0 + Vector3(0, - 0.039, 0), Color("#b17b53"))
		var beacon: = attach_mesh(self, flare_mesh, o + Vector3( - 0.13, 0, 0.2))
		var fixture: = attach_mesh(self, anchor.to_mesh(mat))
		var falling: = Ink.new()
		falling.hull(Vector3.ZERO, Vector3(0.51, 0.62, 0.34), Color("#676653"), 1, 6)
		falling.hull(Vector3(0.045, 0.13, 0.15), Vector3(0.31, 0.13, 0.062), Color("#9b8a6b"), 0, 6)
		falling.limb(Vector3(0, 0.22, 0), Vector3(0, 0.4, 0), 0.047, 0.04, Color("#826747"), 5)
		var mover: = attach_mesh(self, falling.to_mesh(mat) if rock else arrow_mesh)
		if not rock: mover.rotation.z = - PI / 2.0 if spec.dir < 0.0 else PI / 2.0
		rigs.append({"key": n, "spec": spec, "body": mover, "flare": beacon, "fixture": fixture})



func dress_at(x: float, kind: String, z: float, floors: Array) -> void :
	var offset: = INF
	var y: = 0.0
	for p: Dictionary in floors:
		if p.kind != "floor": continue
		var v: = absf(x - clampf(x, p.x0, p.x1))
		if v < offset: offset = v;y = p.y
	_add_bin(Vector2i(floori(x / CX), floori(y / CY)), ["set_dressing", {"x": x, "y": y, "z": z, "kind": kind}], 0)

func _special(b: Ink, k: String, e: Dictionary) -> void :
	if k != "set_dressing": super._special(b, k, e);return
	var o: = Vector3(e.x * U, - e.y * U, e.z)
	var bark: = Color("#554635")
	var core: = Color("#a88b60")
	var moss: = Color("#666b44")
	var iron: = Color("#42494a")
	match str(e.kind):
		"split_oak":
			b.limb(o + Vector3(0, - 0.38, 0), o + Vector3( - 0.23, 3.9, - 0.27), 0.56, 0.24, bark, 7)
			b.limb(o + Vector3( - 0.13, 1.03, 0.01), o + Vector3(1.29, 3.51, - 0.1), 0.35, 0.145, bark.lightened(0.08), 7)
			b.limb(o + Vector3( - 0.23, 3.84, - 0.27), o + Vector3( - 0.28, 3.99, - 0.3), 0.247, 0.124, core, 7)
			b.limb(o + Vector3(0.09, 0.16, 0.21), o + Vector3(1.67, - 0.29, 0.13), 0.31, 0.032, moss, 6)
			b.limb(o + Vector3( - 0.18, 0.1, 0.22), o + Vector3(-1.87, - 0.38, - 0.15), 0.32, 0.028, bark, 6)
			b.limb(o + Vector3( - 0.09, 1.3, 0.31), o + Vector3( - 0.35, 3.75, - 0.02), 0.042, 0.016, core.darkened(0.19), 5)
		"bank_stakes":
			for i in range(5):
				var px: float = float(i) * 0.34 - 0.68
				b.limb(o + Vector3(px, - 0.59, - 0.04), o + Vector3(px + 0.1, 0.26 + 0.09 * cos(i * 2.4), 0), 0.071, 0.048, bark.lightened(0.09), 5)
			b.limb(o + Vector3( - 0.82, 0.14, 0.08), o + Vector3(0.29, 0.05, 0.13), 0.051, 0.036, core.darkened(0.23), 5)
		"arched_roots":
			for s in [-1.0, 1.0]:
				var a: = o + Vector3(s * 2.35, - 0.35, - 0.32)
				var c: = o + Vector3(s * 1.2, 1.36, 0.05)
				var d0: = o + Vector3(s * 0.55, 2.55, - 0.51)
				b.limb(a, c, 0.39, 0.26, bark, 7);b.limb(c, d0, 0.26, 0.115, bark.lightened(0.1), 7)
				b.limb(c + Vector3(0, 0.08, 0.02), o + Vector3(s * 2.58, 2.39, - 0.2), 0.095, 0.018, moss, 5)
		"waystone":
			for i in range(3):
				var v: = o + Vector3(float(i - 1) * 0.45, 0, - float(i) * 0.13)
				var h: = 1.03 if i == 1 else 0.47
				b.limb(v + Vector3(0, - 0.2, 0), v + Vector3( - 0.08, h, 0), 0.22, 0.124, iron.lightened(0.12), 5)
				b.hull(v + Vector3(0.017, h * 0.51, 0.16), Vector3(0.19, 0.05, 0.02), moss, 0, 4)
		"floodline":
			for i in range(4):
				var v: = o + Vector3(float(i) * 0.77 - 1.21, - 0.17, cos(i * 2.7) * 0.25)
				b.hull(v, Vector3(0.99, 0.47, 0.67), iron.lightened(0.07 + i * 0.026), i, 6)
			b.limb(o + Vector3(-1.25, 0.1, 0.27), o + Vector3(1.18, - 0.12, 0.26), 0.115, 0.082, bark, 6)
		"orchard":
			for i in range(3):
				var t: = o + Vector3(float(i - 1) * 1.05, 0, - float(i % 2) * 0.46)
				b.limb(t + Vector3(0, - 0.46, 0), t + Vector3(0.11, 1.48, - 0.06), 0.13, 0.051, bark, 6)
				b.limb(t + Vector3(0.07, 0.92, 0), t + Vector3( - 0.52, 1.72, 0.05), 0.056, 0.012, bark, 5)
				b.limb(t + Vector3(0.1, 1.24, - 0.03), t + Vector3(0.61, 1.87, - 0.14), 0.048, 0.01, bark, 5)
				b.hull(t + Vector3(0.01, 1.49, - 0.09), Vector3(1.12, 0.75, 0.73), moss.darkened(0.22), i, 6)
		"boundary_wall":
			for i in range(11):
				var v: = o + Vector3(float(i % 6) * 0.54 - 1.32, float(i / 6) * 0.18 - 0.17, 0.0)
				if i > 5: v.x += 0.24
				b.hull(v, Vector3(0.61, 0.31, 0.52), iron.lightened(0.09 + sin(float(i) * 2.42) * 0.084), i, 6)
		"roof_drain":
			b.limb(o + Vector3(0.02, - 0.13, 0.0), o + Vector3(0.02, 1.05, - 0.04), 0.039, 0.049, iron, 6)
			b.limb(o + Vector3(0.02, 1.05, - 0.04), o + Vector3(0.21, 1.26, - 0.15), 0.049, 0.043, iron, 6)
			b.limb(o + Vector3( - 0.46, - 0.15, 0.18), o + Vector3( - 0.46, 0.11, 0.18), 0.2, 0.26, bark, 8)
			b.limb(o + Vector3( - 0.46, 0.025, 0.18), o + Vector3( - 0.46, 0.074, 0.18), 0.232, 0.238, iron, 8)

func section_sun(index: int) -> Color:
	return Color("#e9dcac").lerp(Color("#b6c8b0"), float(index) / 3.0)

func paint(cx: float, cy: float, tick: int, platforms: Array, lane: int = 0) -> void :

	var blocked: = spent_arrows
	var filtered: Dictionary = {}
	var index: = 0
	for key in range(rigs.size() + gallery.size()):
		if rigs.any( func(row): return row.key == key): continue
		if blocked.has(key): filtered[index] = blocked[key]
		index += 1
	spent_arrows = filtered
	super.paint(cx, cy, tick, platforms, lane)
	spent_arrows = blocked
	for item: Dictionary in rigs:
		var spec: Dictionary = item.spec
		var nearby: = absf(cx - spec.x) < 380.0
		item.fixture.visible = nearby
		var started: int = rocks_started.get(item.key, -1)
		var rock: bool = spec.axis == "rock"
		var age: = tick - started if rock and started >= 0 else (0 if rock else Arrows.phase(spec, tick))
		item.flare.visible = nearby and age < Arrows.WARNING and ( not rock or started >= 0)
		item.flare.scale = Vector3.ONE * (0.7 + 0.24 * sin(float(age) * 0.54))
		if rock:
			item.body.visible = nearby
			var y: = Arrows.rock_y(spec, age)
			item.body.position = Vector3(spec.x * U, - y * U, 0.2)
		else:
			var traveled: float = float(age - Arrows.WARNING) * Arrows.SIDE_SPEED
			item.body.visible = nearby and traveled >= 0.0 and traveled <= spec.range and blocked.get(item.key, -1) != tick - age
			item.body.position = Vector3((spec.x + spec.dir * traveled) * U, - spec.y * U, 0.2)
	for pair in movers:
		var tile: Dictionary = platforms[pair[0]]
		if not tile.get("fragile", false): continue
		var age: = tick - int(tile.get("crack_tick", tick))
		if age >= 29: pair[1].visible = false
		elif age > 0: pair[1].position.y += sin(float(age) * 1.7) * 0.027

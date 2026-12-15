extends RefCounted


const ORIGIN: = 20.0

static func trim(data: Dictionary, free_scale: float) -> Dictionary:
	var protected: Array[Vector2] = [Vector2(0.0, 115.0), Vector2(float(data.exit.s) - 45.0, float(data.length) - ORIGIN)]
	for g in data.gaps:
		protected.append(Vector2(g.a - 48.0, g.a + g.width + 49.0))
	for h in data.hazards:
		protected.append(Vector2(h.x0 - ORIGIN - 42.0, h.x1 - ORIGIN + 48.0))
	for m in data.enemies:
		protected.append(Vector2(m.minx - ORIGIN - 42.0, m.maxx - ORIGIN + 45.0))
	for r in data.rises:
		protected.append(Vector2(r.s - 44.0, r.s + (92.0 if r.before - r.after > 8.0 else 30.0)))
	for p in data.platforms:
		if p.kind == "shelf":
			protected.append(Vector2(p.s0 - 5.0, p.s1 + 5.0))
	for c in data.checks:
		protected.append(Vector2(c.x - ORIGIN - 22.0, c.x - ORIGIN + 20.0))
	for c in data.signs:
		protected.append(Vector2(c.x - ORIGIN - 19.0, c.x - ORIGIN + 20.0))
	for label in ["mage_start", "mage_end"]:
		if data.has(label):
			var s: float = data[label].x - ORIGIN
			protected.append(Vector2(s - 52.0, s + 46.0))
	protected.sort_custom( func(a: Vector2, b: Vector2): return a.x < b.x)
	var merged: Array[Vector2] = []
	for span in protected:
		if not merged.is_empty() and merged[-1].y >= span.x:
			merged[-1].y = maxf(merged[-1].y, span.y)
		else:
			merged.append(span)
	var blanks: Array[Vector2] = []
	for i in range(1, merged.size()):
		blanks.append(Vector2(merged[i - 1].y, merged[i].x))
	var along: = func(s: float) -> float:
		var lost: = 0.0
		for gap in blanks:
			if s <= gap.x: break
			lost += minf(s - gap.x, gap.y - gap.x) * (1.0 - free_scale)
		return s - lost
	var world_x: = func(px: float) -> float: return ORIGIN + along.call(px - ORIGIN)
	for p in data.platforms:
		for key in ["x0", "x1", "home_x0", "home_x1", "return_x"]:
			if p.has(key): p[key] = world_x.call(p[key])
		p.s0 = along.call(p.s0)
		p.s1 = along.call(p.s1)
	for h in data.hazards:
		h.x0 = world_x.call(h.x0)
		h.x1 = world_x.call(h.x1)
		h.s = along.call(h.s)
	for m in data.enemies:
		for key in ["x", "minx", "maxx"]: m[key] = world_x.call(m[key])

	for g in data.gaps: g.a = along.call(g.a)
	for r in data.rises: r.s = along.call(r.s)
	for region in data.regions:
		region.x0 = world_x.call(region.x0)
		region.x1 = world_x.call(region.x1)
	var start: float = world_x.call(data.start.x)
	for list in [data.sections, data.checks, data.signs]:
		for mark in list:
			mark.x = world_x.call(mark.x)
			if mark.has("s"): mark.s = along.call(mark.s)
			if mark.has("route"): mark.route = mark.x - start
	for label in ["start", "exit", "mage_start", "mage_end"]:
		if data.has(label):
			data[label].x = world_x.call(data[label].x)
			if data[label].has("s"): data[label].s = along.call(data[label].s)
	data.length = world_x.call(data.length)
	data.route = data.exit.x - start
	return data

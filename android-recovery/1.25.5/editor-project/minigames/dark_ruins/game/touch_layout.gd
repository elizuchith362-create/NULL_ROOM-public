extends RefCounted


const CONFIG: = "user://dark_ruins_touch_v1.cfg"
const LOW: = 0.7
const HIGH: = 3.0
const NAMES: = {"left": "向左", "right": "向右", "stick": "摇杆", "down": "下穿", "jump": "跳跃", "attack": "普通攻击", "interact": "交互", "magic": "技能", "aim": "瞄准", "pause": "暂停"}
const SIZES: = {"left": Vector2(59, 39), "right": Vector2(59, 39), "stick": Vector2(80, 64), "down": Vector2(43, 35), "jump": Vector2(63, 51), "attack": Vector2(52, 48), "interact": Vector2(43, 40), "magic": Vector2(56, 51), "aim": Vector2(68, 68), "pause": Vector2(34, 31)}
const IDLE: = -2
var saved: = {"buttons": {}, "stick": {}}
var draft: Dictionary = {}
var editing: = false
var mode: = "buttons"
var selected: = "attack"
var tools: Dictionary = {}
var preview: = Rect2()
var track: = Rect2()
var owner: = IDLE
var sliding: = false
var offset: = Vector2.ZERO
var save_failed: = false
var _cache: = {}
var _last_size: = Vector2.ZERO

func _init() -> void :
	var cfg: = ConfigFile.new()
	if cfg.load(CONFIG) != OK: return
	for m in saved:
		for id in NAMES:
			if not cfg.has_section_key(m, id): continue
			var rec: Variant = cfg.get_value(m, id)
			if not rec is Vector3 or not rec.is_finite(): continue
			saved[m][id] = rec.clamp(Vector3(0, 0, LOW), Vector3(1, 1, HIGH))

func begin(hud) -> void :
	draft = saved.duplicate(true)
	mode = hud.scheme
	selected = "attack"
	save_failed = false
	editing = true
	_cache.clear()
	tools.clear()
	hud.buttons = []
	hud.clear_touches()
	hud.queue_redraw()

func close(hud, commit: bool) -> void :
	cancel_drag()
	if commit:
		var cfg: = ConfigFile.new()
		cfg.set_value("layout", "version", 1)
		for m in draft:
			for id in draft[m]: cfg.set_value(m, id, draft[m][id])
		if cfg.save(CONFIG) != OK:
			save_failed = true
			return
		saved = draft
	draft = {}
	editing = false
	_cache.clear()
	tools.clear()
	hud.buttons = []
	hud.clear_touches()
	hud.folio.focus = 1
	hud.folio.pointer = Vector2(-1, -1)
	if commit and hud.scheme != mode: hud.command.emit("scheme")
	hud.queue_redraw()

func cancel_drag() -> void :
	owner = IDLE
	sliding = false

func ratio(m: String, id: String) -> float:
	var profile: Dictionary = draft[m] if editing else saved[m]
	return profile[id].z if profile.has(id) else 1.0

func extent(id: String, s: float) -> Vector2:

	return (Vector2(51, 59) if id == "interact" else SIZES[id]) * 0.5 * s

func _fit(pos: Vector2, id: String, s: float, dim: Vector2, others: Dictionary, m: String) -> Vector2:
	var pad: = extent(id, s) + Vector2(12, 12)
	var hi: = (dim - pad).max(pad)
	var target: = pos.clamp(pad, hi)


	var zones: Array[Rect2] = []
	var xs: Array[float] = [target.x]
	var ys: Array[float] = [target.y]
	var collides: = false
	for k in others:
		if k == id: continue
		var gap: = extent(id, s) + extent(k, ratio(m, k)) + Vector2.ONE * 6.0
		var zone: = Rect2(others[k] - gap, gap * 2.0)
		zones.append(zone)
		if zone.has_point(target): collides = true
		xs.append(zone.position.x - 1.0)
		xs.append(zone.end.x + 1.0)
		ys.append(zone.position.y - 1.0)
		ys.append(zone.end.y + 1.0)
	if not collides: return target
	var best: = target
	var score: = INF
	for x in xs:
		if x < pad.x or x > hi.x: continue
		for y in ys:
			if y < pad.y or y > hi.y: continue
			var candidate: = Vector2(x, y)
			var cost: = candidate.distance_squared_to(target)
			if cost >= score: continue
			var free: = true
			for zone in zones:
				if zone.has_point(candidate):
					free = false
					break
			if free:
				score = cost
				best = candidate
	return best

func centers(m: String, dim: Vector2) -> Dictionary:
	if dim != _last_size:
		_cache.clear()
		_last_size = dim
		cancel_drag()
	if _cache.has(m): return _cache[m]
	var w: = dim.x
	var h: = dim.y
	var base: = {"stick": Vector2(115, h - 98)} if m == "stick" else {"left": Vector2(63, h - 76), "right": Vector2(159, h - 76)}
	base.merge({"jump": Vector2(w - 66, h - 77), "attack": Vector2(w - 155, h - 94), "down": Vector2(w - 237, h - 65), "interact": Vector2(w - 68, h - 175), "magic": Vector2(w - 155, h - 184), "aim": Vector2(w - 250, h - 168), "pause": Vector2(w - 44.5, 40)})
	var profile: Dictionary = draft[m] if editing else saved[m]
	var points: = {}


	for id in base:
		if not profile.has(id): points[id] = base[id]
	for id in profile:
		if not base.has(id): continue
		var rec: Vector3 = profile[id]
		points[id] = _fit(Vector2(rec.x, rec.y) * dim, id, rec.z, dim, points, m)
	_cache[m] = points
	return points

func place(dim: Vector2, pos: Vector2, s: float) -> void :
	s = clampf(snappedf(s, 0.05), LOW, HIGH)
	var group: Dictionary = centers(mode, dim).duplicate()
	pos = _fit(pos, selected, s, dim, group, mode)
	group[selected] = pos
	_cache[mode] = group
	var uv: = pos / dim
	draft[mode][selected] = Vector3(uv.x, uv.y, s)

func hit_id(m: String, points: Dictionary, p: Vector2, editor: = false) -> String:
	var best: = ""
	var score: = INF
	for k in points:
		var s: = ratio(m, k)
		var delta: Vector2 = p - points[k]
		var radius: = (52.0 if k == "stick" else (43.0 if k in ["left", "right", "jump"] else 36.0)) * s
		if editor: radius = maxf(radius, 32.0)

		var half: Vector2 = SIZES[k] * s * 0.5
		var inside: bool = delta.abs().x <= half.x and delta.abs().y <= half.y
		if not inside and delta.length_squared() > radius * radius: continue
		var cost: = delta.length_squared() / (radius * radius) + (0.0 if inside else 10.0)
		if cost < score:
			best = k
			score = cost
	return best

func _button(hud, id: String, label: String, r: Rect2, chosen: = false) -> void :
	tools[id] = r
	var c: = r.get_center()
	var fill: = Color("#5c402a") if chosen else Color("#11232b")
	hud.plate(r.grow(-2.0), Color(fill, 0.9), hud.GOLD if chosen else Color(hud.BRONZE, 0.58), 6.0, 0.22 if chosen else 0.04)
	hud.title_text(label, c.x, c.y + 5.5, 16, hud.CREME if chosen else hud.PARCHMENT, false)

func paint(hud, dim: Vector2) -> void :
	var w: = dim.x
	var h: = dim.y
	var points: = centers(mode, dim)
	var s: = ratio(mode, selected)
	tools.clear()
	hud.draw_rect(Rect2(Vector2.ZERO, dim), Color(0.018, 0.046, 0.058, 0.8))
	var left: = maxf(20.0, (w - 1070.0) * 0.5)
	var right: = w - left
	hud.letters("按键布局", left + 56.0, 37, 21, 4, hud.GOLD, true)
	_button(hud, "buttons", "方向键", Rect2(left + 140, 9, 100, 43), mode == "buttons")
	_button(hud, "stick", "摇杆", Rect2(left + 242, 9, 100, 43), mode == "stick")
	_button(hud, "reset", "恢复默认", Rect2(right - 322, 9, 114, 43))
	_button(hud, "cancel", "取消", Rect2(right - 206, 9, 94, 43))
	_button(hud, "save", "保存", Rect2(right - 110, 9, 110, 43), true)
	_button(hud, "prev", "‹", Rect2(left, 57, 48, 43))
	_button(hud, "next", "›", Rect2(left + 158, 57, 48, 43))
	hud.title_text(NAMES[selected], left + 103, 84, 17, hud.CREME, false)
	hud.title_text("大小", left + 253, 84, 15, hud.PARCHMENT, false)
	_button(hud, "minus", "-", Rect2(left + 284, 57, 48, 43))
	_button(hud, "plus", "+", Rect2(right - 132, 57, 48, 43))
	track = Rect2(left + 350, 57, right - left - 500.0, 43)
	var a: = Vector2(track.position.x, 78.0)
	var b: = Vector2(track.end.x, 78.0)
	var dot: = a.lerp(b, inverse_lerp(LOW, HIGH, s))
	hud.stroke(a, b, Color(hud.BRONZE, 0.6), 2.0)
	hud.stroke(a, dot, hud.GOLD, 3.0)
	for value in [1.0, 2.0, 3.0]:
		var p: = a.lerp(b, inverse_lerp(LOW, HIGH, value))
		hud.stroke(p - Vector2(0, 5), p + Vector2(0, 5), hud.BRONZE)
	hud.diamond(dot, 9.0, 11.0, hud.GOLD)
	hud.diamond(dot, 4.0, 6.0, hud.INK)
	hud.title_text("%.2f×" % s, right - 42.0, 84.0, 18, hud.GOLD, false)


	var z: = minf((h - 129.0) / h, (w - 32.0) / w)
	preview = Rect2(Vector2((w - w * z) * 0.5, 112), dim * z)
	hud.plate(preview, Color(0.042, 0.108, 0.121, 0.57), Color(hud.BRONZE, 0.76), 8.0, 0.15)
	for i in range(1, 4):
		var x: = preview.position.x + preview.size.x * i / 4.0
		var y: = preview.position.y + preview.size.y * i / 4.0
		hud.stroke(Vector2(x, preview.position.y), Vector2(x, preview.end.y), Color(hud.BRONZE, 0.14))
		hud.stroke(Vector2(preview.position.x, y), Vector2(preview.end.x, y), Color(hud.BRONZE, 0.14))
	var mid: = preview.get_center()
	hud.title_text("保存失败，请重试" if save_failed else "拖动按键调整位置", mid.x, mid.y + 5.0, 16, hud.VERMILION if save_failed else Color(hud.PARCHMENT, 0.78), false, true)
	for id in points:
		var center: Vector2 = preview.position + points[id] * z
		var scale: = ratio(mode, id) * z
		if selected == id:
			var rect: = Rect2(center - Vector2(SIZES[id]) * scale * 0.5, Vector2(SIZES[id]) * scale).grow(6.0)
			hud.plate(rect, Color(hud.GOLD, 0.14), hud.GOLD, 8.0, 0.26)
			for sign_ in [-1.0, 1.0]:
				hud.diamond(center + Vector2(sign_ * rect.size.x * 0.5, 0), 4.0, 5.0, hud.GOLD)
		hud.draw_touch_key(id, center, scale, true)

func _choose(hud, id: String) -> void :
	match id:
		"buttons", "stick":
			mode = id
			if not centers(mode, hud.size).has(selected): selected = "stick" if mode == "stick" else "left"
		"prev", "next":
			var keys: = centers(mode, hud.size).keys()
			selected = keys[posmod(keys.find(selected) + (1 if id == "next" else -1), keys.size())]
		"reset":
			draft[mode] = {}
			_cache.erase(mode)
		"minus", "plus":
			place(hud.size, centers(mode, hud.size)[selected], ratio(mode, selected) + (0.05 if id == "plus" else - 0.05))
		"cancel", "save": close(hud, id == "save")

func _move(hud, pos: Vector2) -> void :
	if sliding:
		var value: = lerpf(LOW, HIGH, clampf((pos.x - track.position.x) / track.size.x, 0.0, 1.0))
		place(hud.size, centers(mode, hud.size)[selected], value)
	else:
		place(hud.size, (pos - preview.position) / preview.size * Vector2(hud.size) + offset, ratio(mode, selected))

func handle(hud, event: InputEvent) -> void :
	if event is InputEventKey:
		if event.pressed and not event.echo:
			var key: Key = event.physical_keycode if event.physical_keycode else event.keycode
			if key in [KEY_ESCAPE, KEY_BACKSPACE]: close(hud, false)
			elif key in [KEY_ENTER, KEY_KP_ENTER]: close(hud, true)
			elif key == KEY_TAB: _choose(hud, "prev" if event.shift_pressed else "next")
			elif key in [KEY_PLUS, KEY_EQUAL, KEY_MINUS]: _choose(hud, "minus" if key == KEY_MINUS else "plus")
		return
	var screen: = event is InputEventScreenTouch or event is InputEventScreenDrag
	var pointer: = event is InputEventMouseButton or event is InputEventMouseMotion
	if not screen and not pointer: return
	if pointer and (OS.has_feature("mobile") or event.device == InputEvent.DEVICE_ID_EMULATION): return
	if event is InputEventMouseButton and event.button_index != MOUSE_BUTTON_LEFT: return
	var idx: int = event.index if screen else -1
	var pos: Vector2 = event.position
	if event is InputEventScreenDrag or event is InputEventMouseMotion:
		if idx == owner: _move(hud, pos)
		return
	if not event.pressed or event.canceled:
		if owner == idx: cancel_drag()
		return
	if owner != IDLE or tools.is_empty(): return
	for id in tools:
		if tools[id].has_point(pos):
			_choose(hud, id)
			return
	if track.grow(12.0).has_point(pos):
		sliding = true
		owner = idx
		_move(hud, pos)
	elif preview.has_point(pos):
		var p: Vector2 = (pos - preview.position) / preview.size * Vector2(hud.size)
		var points: = centers(mode, hud.size)
		var hit: = hit_id(mode, points, p, true)
		if not hit.is_empty():
			selected = hit
			owner = idx
			offset = points[selected] - p

extends RefCounted


const PAINTING = preload("res://minigames/dark_ruins/art/title_flooded_cloister.jpg")
const LETTERING = preload("res://minigames/dark_ruins/art/dark_ruins_wordmark.svg")
const WIND = preload("res://minigames/dark_ruins/game/title_mist.gdshader")
const INK: = Color("#090f13")
const BONE: = Color("#f7eed8")
const GILT: = Color("#ecbf82")
const CLOTH: = Color("#c14b3a")
const INACTIVE: = Color("#d1d6ca")
var scene: TextureRect
var frame_size: = Vector2.ZERO
var focus: = 0
var pointer: = Vector2(-1, -1)
var was_open: = false
var key_navigation: = false
var settings_open: = false
var chapters_open: = false

func mount(hud: Control) -> void :
	scene = TextureRect.new()
	scene.name = "ForestThreshold"
	scene.texture = PAINTING
	scene.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scene.show_behind_parent = true
	scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scene.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var effect: = ShaderMaterial.new()
	effect.shader = WIND
	scene.material = effect
	hud.add_child(scene)
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scene.hide()

func sync(open: bool, dim: Vector2) -> void :
	if open != was_open:
		was_open = open
		settings_open = false
		chapters_open = false
		scene.visible = open
		focus = 0
		pointer = Vector2(-1, -1)
		key_navigation = false
	if not open or frame_size == dim or dim.y < 1.0: return
	frame_size = dim
	var ratio: = dim.aspect() / PAINTING.get_size().aspect()

	var crop: = Vector2(clampf(ratio, 0.76, 1.0), clampf(1.055 / ratio, 0.79, 1.0))
	(scene.material as ShaderMaterial).set_shader_parameter("crop", crop)

func set_page(hud, page: String) -> void :
	settings_open = page == "settings"
	chapters_open = page == "chapters"
	focus = 0
	if page.ends_with("_back"):
		focus = (2 if hud.info.get("has_save", false) else 1) + int(page == "settings_back")
	pointer = Vector2(-1, -1)

	hud.buttons = []
	hud.queue_redraw()

func navigate(event: InputEvent, hud) -> bool:
	if event is InputEventMouseMotion and not hud.touch:
		pointer = event.position
		key_navigation = false
	if event is InputEventScreenTouch:
		pointer = Vector2(-1, -1)
		key_navigation = false
	if not (event is InputEventKey and event.pressed): return false
	var key: Key = event.physical_keycode if event.physical_keycode else event.keycode
	if (settings_open or chapters_open) and key in [KEY_ESCAPE, KEY_BACKSPACE]:
		if not event.echo: hud.command.emit("chapters_back" if chapters_open else "settings_back")
		return true
	if hud.buttons.is_empty(): return key in [KEY_ENTER, KEY_E, KEY_SPACE, KEY_KP_ENTER]
	if settings_open and key in [KEY_LEFT, KEY_RIGHT, KEY_A, KEY_D]:
		focus = 0
		key_navigation = true
		if not event.echo: hud.command.emit("scheme")
		return true
	if key in [KEY_UP, KEY_W, KEY_DOWN, KEY_S]:
		focus = posmod(focus + (-1 if key in [KEY_UP, KEY_W] else 1), hud.buttons.size())
		key_navigation = true
		return true
	if key in [KEY_ENTER, KEY_KP_ENTER, KEY_E, KEY_SPACE]:
		if not event.echo:
			hud.command.emit(hud.buttons[clampi(focus, 0, hud.buttons.size() - 1)].id)
		return true
	return false

func paint(hud, w: float, h: float) -> void :
	var scale: = minf(w / 865.0, h / 540.0)
	var cx: = roundf(w * 0.256)
	var cy: = h * 0.5
	var t: float = hud.now
	var save: bool = hud.info.get("has_save", false)
	var level: = clampi(int(hud.info.get("resume_level", 1)), 1, 5)
	var rows: = []
	if chapters_open:
		for i in level:
			rows.append(["replay_%d" % (i + 1), ["第一关 · 薄明苔径", "第二关 · 雾沉林", "第三关 · 赤杉密林", "第四关 · 折枝林", "第五关 · 暴雨林"][i]])
		rows.append(["chapters_back", "返回"])
	elif settings_open:
		rows = [["scheme", "摇杆" if hud.scheme == "stick" else "方向键"], ["touch_layout", "按键布局"], ["settings_back", "返回"]]
	else:
		if save: rows.append(["continue", ["继续旅程", "继续 · 第二关", "继续 · 第三关", "继续 · 第四关", "继续 · 第五关"][level - 1]])
		rows.append(["start", "开始新旅程" if save else "开始旅程"])
		rows.append(["chapters", "重玩关卡"])
		rows.append(["settings", "设置"])
		if hud.embedded: rows.append(["room", "退出"])
	var lift: = 11.0 if save else 0.0
	var width: = minf(w * 0.405, h * 0.772)
	var logo: = Rect2(Vector2(cx - width * 0.5, cy - (190.0 + lift) * scale), Vector2(width, width * 0.425))
	var row_h: = (45.0 if rows.size() == 5 else 51.0) * scale
	var menu_y: = cy + (34.0 if save else 57.0) * scale
	if settings_open: menu_y = cy + (90.0 - lift) * scale
	if chapters_open:
		row_h = (40.0 if level == 5 else 46.0) * scale
		menu_y = cy + ((25.0 if level == 5 else (43.0 if level == 4 else 92.0)) - lift) * scale
	var band: = Vector2(minf(w * 0.38, (290.0 if settings_open or chapters_open else 254.0) * scale), row_h)
	var active: = clampi(focus, 0, rows.size() - 1) if key_navigation else 0
	for i in rows.size():
		var center: = Vector2(cx, menu_y + row_h * i)
		var bounds: = Rect2(center - band * 0.5, band)
		if not key_navigation and bounds.has_point(pointer): active = i
		hud.buttons.append({"rect": bounds, "id": rows[i][0], "label": rows[i][1]})
	focus = active

	for i in 24:
		var u: = fposmod(0.61803 * i + t * (0.005 + 0.001 * (i % 4)), 1.0)
		var v: = fposmod(0.376 * i + t * (0.012 + 0.002 * (i % 5)), 1.0)
		var pos: = Vector2(w * (0.395 + 0.6 * u), h * (v + 0.017 * sin(i + t * 0.49)))
		var a: = sin(v * PI) * sin(u * PI) * (0.42 + 0.27 * cos(t * 0.81 + i))
		hud.draw_circle(pos, (0.72 + 0.32 * (i % 3)) * scale, Color(0.99, 0.9, 0.65, a))
	hud.draw_texture_rect(LETTERING, Rect2(logo.position + Vector2(0, 3) * scale, logo.size), false, Color(0.0, 0.0, 0.0, 0.62))
	hud.draw_texture_rect(LETTERING, logo, false)
	var cn_y: = logo.end.y + 23.0 * scale
	hud.letters("黑暗遗迹", cx, cn_y, maxi(12, roundi(17.0 * scale)), 10.0 * scale, GILT, true)
	if chapters_open:
		paint_chapters(hud, Vector2(cx, menu_y), scale, active)
		return
	if settings_open:
		paint_settings(hud, Vector2(cx, menu_y), scale, active)
		return
	for i in rows.size():
		var center: Vector2 = hud.buttons[i].rect.get_center()
		var selected: = i == active
		var label: String = rows[i][1]
		var size: = maxi(13, roundi((21.0 if rows[i][0] in ["start", "continue"] else 17.0) * scale))
		var tint: = BONE if selected else INACTIVE
		if selected:
			var pulse: = 0.5 + 0.5 * sin(t * 2.1)
			for side in [-1.0, 1.0]:
				var dir: = Vector2(side, 0.0)
				var mark: = center + dir * (89.0 + pulse * 2.0) * scale
				hud.stroke(mark + dir * 7.0 * scale, mark + dir * 25.0 * scale, Color(GILT, 0.66), 1.1 * scale)
				hud.diamond(mark, 7.0 * scale, 3.3 * scale, GILT, false)
				hud.diamond(mark, 3.8 * scale, 1.9 * scale, CLOTH)
		hud.title_text(label, center.x, center.y + size * 0.36, size, tint, true, true)

func paint_settings(hud, o: Vector2, s: float, active: int) -> void :


	var r: = Rect2(o - Vector2(150, 68) * s, Vector2(300, 200) * s)
	hud.plate(r, Color(INK, 0.72), Color(GILT, 0.56), 9.0 * s, 0.14)
	hud.letters("设置", o.x, o.y - 36.0 * s, roundi(19.0 * s), 6.0 * s, GILT, true)
	for side in [-1.0, 1.0]:
		var a: = o + Vector2(side * 48.0, -43.0) * s
		hud.diamond(a, 5.0 * s, 2.4 * s, GILT, false)
		hud.stroke(a + Vector2(side * 6.0, 0) * s, a + Vector2(side * 74.0, 0) * s, Color(GILT, 0.5))
	var left: = o + Vector2(-67, 6) * s
	var right: = o + Vector2(64, 6) * s
	hud.title_text("移动方式", left.x, left.y, roundi(17.0 * s), BONE if active == 0 else INACTIVE, true)
	hud.title_text(hud.buttons[0].label, right.x, right.y, roundi(18.0 * s), GILT if active == 0 else INACTIVE, true)
	for side in [-1.0, 1.0]:
		hud.glyph("right" if side > 0 else "left", right + Vector2(side * 48.0, -6.0) * s, GILT if active == 0 else INACTIVE, 0.72 * s)
	hud.stroke(o + Vector2(-122, 25.5) * s, o + Vector2(122, 25.5) * s, Color(GILT, 0.26))
	for i in [1, 2]:
		var p: Vector2 = hud.buttons[i].rect.get_center()
		var on: bool = active == i
		hud.letters(hud.buttons[i].label, p.x, p.y + 6.0 * s, roundi(17.0 * s), 4.0 * s, BONE if on else INACTIVE, true)
		if i == 1: hud.stroke(p + Vector2(-122, 25.5) * s, p + Vector2(122, 25.5) * s, Color(GILT, 0.26))
		if on:
			for side in [-1.0, 1.0]:
				var dot: = p + Vector2(side * (64.0 if i == 1 else 44.0), 0.0) * s
				hud.diamond(dot, 6.0 * s, 3.2 * s, GILT, false)
				hud.diamond(dot, 3.0 * s, 1.5 * s, CLOTH)

func paint_chapters(hud, o: Vector2, s: float, active: int) -> void :
	var count: int = hud.buttons.size() - 1
	var card: = Rect2(o - Vector2(150, 67) * s, Vector2(300, 94 + count * (40 if count == 5 else 46)) * s)
	hud.plate(card, Color(INK, 0.79), Color(GILT, 0.56), 9.0 * s, 0.14)
	hud.letters("重玩关卡", o.x, o.y - 41.0 * s, roundi(18.0 * s), 4.0 * s, GILT, true)
	hud.title_text("从起点出发，保留最远进度", o.x, o.y - 23.0 * s, roundi(12.0 * s), INACTIVE, false)
	for i in count:
		var center: Vector2 = hud.buttons[i].rect.get_center()
		var lit: = i == active
		if lit:
			hud.draw_rect(Rect2(center - Vector2(141, 18) * s, Vector2(282, 36) * s), Color(GILT, 0.11))
			hud.diamond(center - Vector2(129, 0) * s, 5.0 * s, 3.0 * s, GILT)
		var status: = "已通关" if i < int(hud.info.cleared) else ("进行中" if hud.info.get("in_progress", false) else "可挑战")
		hud.ink_txt(hud.buttons[i].label, center + Vector2(-116, 6) * s, roundi(17.0 * s), BONE if lit else INACTIVE, true)
		hud.title_text(status, center.x + 95.0 * s, center.y + 5.0 * s, roundi(14.0 * s), GILT if lit else INACTIVE, false)
		hud.stroke(center + Vector2(-125, 23) * s, center + Vector2(125, 23) * s, Color(GILT, 0.23))
	var back: Vector2 = hud.buttons[count].rect.get_center()
	hud.letters("返回", back.x, back.y + 6.0 * s, roundi(17.0 * s), 4.0 * s, BONE if active == count else INACTIVE, true)
	if active == count:
		for side in [-1.0, 1.0]: hud.diamond(back + Vector2(side * 44.0, 0.0) * s, 5.0 * s, 3.0 * s, GILT)

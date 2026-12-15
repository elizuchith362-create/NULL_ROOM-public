extends RefCounted

const INK: = Color("#10191b")
const SLATE: = Color("#202f31")
const DIM: = Color("#a7a997")
const BRASS: = Color("#be9c60")
const GOLD: = Color("#e4c78b")
const PAPER: = Color("#f5ebd4")
const RED: = Color("#b96a58")
const JADE: = Color("#96b8a4")
const START_PUNCT: = "，。！？、：；…）】」』》,.!?:;"
var line: Dictionary = {}
var page: = -1
var choice_cursor: = -1
var picked: = ""
var count: = 0
var visible_chars: = 0
var history: Array[Dictionary] = []
var viewing_history: = false
var history_page: = 0
var automatic: = false
var timer: = 0.0
var read_time: = 0.0
var last_input_frame: = -1
var panel: = Rect2()
var line_box: = Rect2()
var history_panel: = Rect2()

func sync(p: Dictionary) -> void :
	if p.is_empty() or not bool(p.get("with_mage", false)):
		if page >= 0:
			history.clear()
			viewing_history = false
			automatic = false
		page = -1
		line = {}
		return
	var index: = int(p.page)
	if index == page and line == p: return
	if index == 0 or index <= page:
		history.clear()
		viewing_history = false
		automatic = false
	line = p.duplicate()
	page = index
	count = int(p.count)
	visible_chars = 0
	choice_cursor = -1
	picked = ""
	timer = 0.0
	read_time = 0.0

func complete() -> bool:
	return visible_chars >= String(line.get("text", "")).length()

func reveal() -> void :
	visible_chars = String(line.get("text", "")).length()
	remember()

func remember() -> void :
	if page >= 0 and history.size() == page:
		history.append(line.duplicate())

func step(dt: float) -> bool:
	if page < 0 or viewing_history: return false
	var words: = String(line.text)
	if not complete():
		timer += minf(dt, 0.1)
		while visible_chars < words.length():
			var ch: = words[visible_chars]
			var delay: = 0.032 + (0.08 if ch in "。！？…；" else (0.033 if ch in "，、：" else 0.0))
			if timer < delay: break
			timer -= delay
			visible_chars += 1
		if complete(): remember()
		return false
	remember()
	if not option_list().is_empty() or not automatic or page + 1 >= count or line.get("next") != "继续": return false
	read_time += minf(dt, 0.1)
	return read_time >= clampf(words.length() * 0.045 + 0.9, 1.25, 3.8)

func option_list() -> Array:
	return line.get("options", [])

func choose(index: int) -> bool:
	var opts: = option_list()
	if viewing_history or not complete() or index < 0 or index >= opts.size(): return false
	picked = String(opts[index])
	remember()
	history[page].response = picked
	return true

func handle(cmd: String) -> bool:
	if page < 0: return cmd == "say"
	var frame: = Engine.get_process_frames()
	if frame == last_input_frame: return false
	last_input_frame = frame
	match cmd:
		"dialogue_history":
			if viewing_history:
				viewing_history = false
			elif not history.is_empty():
				viewing_history = true
				history_page = history.size() - 1
		"dialogue_close": viewing_history = false
		"dialogue_prev": history_page = maxi(0, history_page - 1)
		"dialogue_next": history_page = mini(history.size() - 1, history_page + 1)
		"dialogue_auto":
			automatic = not automatic
			read_time = 0.0
		"dialogue_choice_up", "dialogue_choice_down":
			if not viewing_history and complete() and not option_list().is_empty():
				var size: = option_list().size()
				choice_cursor = posmod(choice_cursor + (-1 if cmd.ends_with("_up") else 1), size) if choice_cursor >= 0 else (size - 1 if cmd.ends_with("_up") else 0)
		"say":
			if viewing_history: viewing_history = false
			elif not complete(): reveal()
			elif option_list().is_empty(): return true
			elif option_list().size() == 1: return choose(0)
			elif choice_cursor >= 0: return choose(choice_cursor)
	if cmd.begins_with("dialogue_pick_") and cmd.right(1).is_valid_int(): return choose(cmd.right(1).to_int())
	return false

func wrap_rows(font: Font, text: String, max_w: float, fs: int) -> Array[String]:
	var rows: Array[String] = [""]
	for ch in text:
		if ch == "\n":
			rows.append("")
			continue
		var i: = rows.size() - 1
		if not rows[i].is_empty() and font.get_string_size(rows[i] + ch, 0, -1, fs).x > max_w:
			if ch in START_PUNCT and rows[i].length() > 1:
				var final: = rows[i].right(1)
				rows[i] = rows[i].left(-1)
				rows.append(final + ch)
			else: rows.append(ch)
		else: rows[i] += ch
	return rows

func _button(hud: Control, label: String, id: String, r: Rect2, highlight: bool = false, enabled: bool = true) -> void :
	var hover: bool = enabled and not hud.touch and r.has_point(hud.get_local_mouse_position())
	hud.plate(r, Color("#313832") if hover else (Color("#383527") if highlight else Color("#1d2728")), hud.alpha(GOLD if highlight or hover else BRASS, 0.83 if enabled else 0.23), 5.0, 0.36 if highlight else 0.14)
	hud.title_text(label, r.get_center().x, r.get_center().y + 5.0, 16 if highlight else 13, PAPER if enabled else hud.alpha(DIM, 0.6), true)
	if enabled: hud.buttons.append({"id": id, "rect": r})

func _edge(hud: Control, r: Rect2, col: Color) -> void :
	hud.plate(r.grow(5.0), Color(0.021, 0.033, 0.034, 0.6), Color(0.52, 0.43, 0.28, 0.19), 13.0)
	hud.plate(r, INK, hud.alpha(BRASS, 0.86), 10.0, 0.58)
	hud.draw_rect(Rect2(r.position + Vector2(11, 6), Vector2(r.size.x - 22, 1.0)), hud.alpha(col, 0.38))
	hud.filigree(r.position + Vector2(1, 1), 0.68, Vector2.ONE, 0.8)
	hud.filigree(r.end - Vector2(1, 1), 0.68, - Vector2.ONE, 0.8)

func paint(hud: Control, w: float, h: float) -> void :
	var width: = minf(w - 28.0, 820.0)
	var tight: = width < 470.0
	var gutter: = 18.0 if tight else 28.0
	var fs: = 18 if tight else 22
	var step_y: = float(fs) + 7.0
	var lh: = 42.0 if tight else 44.0
	var words: = String(line.text)
	var rows: = wrap_rows(hud.font, words, width - gutter * 2.0, fs)
	var choices: = option_list()
	var choice_rows: Array[Array] = []
	var choice_space: = 0.0
	for option in choices:
		var wrapped: = wrap_rows(hud.font, String(option), width - gutter * 2.0 - 62.0, 15)
		choice_rows.append(wrapped)
		choice_space += maxf(36.0, wrapped.size() * 20.0 + 10.0) + 4.0
	var height: = 54.0 + maxf(2.0, float(rows.size())) * step_y + lh + 17.0 + choice_space
	panel = Rect2((w - width) * 0.5, h - height - (13.0 if tight else 22.0), width, height)
	var start: = panel.position
	var right: = panel.end.x
	var speaker: = String(line.speaker)
	var col: = JADE if speaker == "魔法师" else RED
	hud.draw_texture_rect(hud.shading, Rect2(0, 0, w, h), false, Color(0.72, 0.78, 0.77, 0.87))
	hud.draw_rect(Rect2(0, 0, w, h), Color(0.02, 0.033, 0.032, 0.21))
	hud.dialogue_portraits(panel, w, h)
	_edge(hud, panel, col)

	var tag: = Rect2(start + Vector2(gutter, -17.0), Vector2(126.0 if tight else 154.0, 37.0))
	hud.plate(tag, SLATE, hud.alpha(col, 0.86), 6.0, 0.4)
	hud.lantern(tag.position + Vector2(17, 18), 0.62, col)
	hud.ink_txt(speaker, tag.position + Vector2(32, 25), 18, PAPER, true, true)
	var y: = start.y + 34.0
	hud.stroke(Vector2(start.x + gutter, y), Vector2(right - gutter, y), hud.alpha(BRASS, 0.31))
	var marker: = "%02d / %02d" % [page + 1, count]
	hud.ink_txt(marker, Vector2(right - gutter - 53.0, y - 9.0), 14, GOLD, false)
	if not tight:
		hud.ink_txt("DIALOGUE", Vector2(right - gutter - 153.0, y - 9.0), 10, DIM, true)
	line_box = Rect2(start + Vector2(gutter, y - start.y + 7.0), Vector2(width - gutter * 2, step_y * rows.size()))
	var offset: = 0
	var baseline: = y + step_y + 4.0
	for i in rows.size():
		var s: = rows[i]
		var n: = clampi(visible_chars - offset, 0, s.length())
		hud.ink_txt(s.left(n), Vector2(start.x + gutter, baseline + step_y * i), fs, PAPER, false)
		offset += s.length()
		if offset < words.length() and words[offset] == "\n": offset += 1
	var footer_y: = panel.end.y - lh - 10.0
	hud.stroke(Vector2(start.x + gutter, footer_y - 8), Vector2(right - gutter, footer_y - 8), hud.alpha(BRASS, 0.34))
	var gap: = 8.0
	var aux: = minf(98.0 if not tight else 74.0, (width - gutter * 2.0 - gap * 2.0) * 0.23)
	var log_r: = Rect2(start.x + gutter, footer_y, aux, lh)
	var auto_r: = Rect2(log_r.end.x + gap, footer_y, aux, lh)
	var left: = auto_r.end.x + gap
	var caption: = String(line.next) if complete() else "显示全文"
	var target_width: = maxf(136.0, hud.font.get_string_size(caption, 0, -1, 16).x + 37.0)
	var action_w: = minf(right - gutter - left, target_width)
	_button(hud, "记录", "dialogue_history", log_r, false, not history.is_empty())
	_button(hud, "自动 开" if automatic else "自动", "dialogue_auto", auto_r, automatic)
	if choices.is_empty() or not complete():
		_button(hud, caption, "say", Rect2(right - gutter - action_w, footer_y, action_w, lh), true)
	if complete() and not choices.is_empty():
		var choice_y: = footer_y - 12.0 - choice_space
		for j in choice_rows.size():
			var rr: = Rect2(start.x + gutter, choice_y, width - gutter * 2.0, maxf(36.0, choice_rows[j].size() * 20.0 + 10.0))
			var hot: bool = j == choice_cursor or ( not hud.touch and rr.has_point(hud.get_local_mouse_position()))
			hud.plate(rr, Color("#383527") if hot else SLATE, hud.alpha(GOLD if hot else BRASS, 0.85), 5.0, 0.3)
			hud.ink_txt(str(j + 1), rr.position + Vector2(13, 22), 13, GOLD, true)
			for l in choice_rows[j].size():
				hud.ink_txt(choice_rows[j][l], rr.position + Vector2(36, 21.0 + l * 20.0), 15, PAPER)
			hud.buttons.append({"id": "dialogue_pick_%d" % j, "rect": rr})
			choice_y += rr.size.y + 4.0
	if not tight and not hud.touch and right - gutter - action_w - left > 134.0:
		hud.ink_txt("E / 回车   ·   H 记录", Vector2(left + 11.0, footer_y + 28.0), 11, DIM)
	if viewing_history: paint_history(hud, w, h)

func paint_history(hud: Control, w: float, h: float) -> void :
	hud.buttons.clear()
	hud.draw_rect(Rect2(0, 0, w, h), Color(0.012, 0.02, 0.019, 0.74))
	var width: = minf(w - 26.0, 760.0)
	var fs: = 18 if width < 460.0 else 22
	var entry: = history[history_page]
	var rows: = wrap_rows(hud.font, String(entry.text), width - 48.0, fs)
	var response: = String(entry.get("response", ""))
	var reply_rows: Array = wrap_rows(hud.font, response, width - 48.0, fs) if not response.is_empty() else []
	var height: = minf(h - 32.0, maxf(248.0, 157.0 + (rows.size() + reply_rows.size()) * (fs + 9.0)))
	history_panel = Rect2((w - width) * 0.5, (h - height) * 0.5, width, height)
	var p: = history_panel.position
	var end: = history_panel.end
	_edge(hud, history_panel, GOLD)
	hud.ink_txt("对话记录", p + Vector2(24, 38), 24, PAPER, true)
	hud.ink_txt("%02d / %02d" % [history_page + 1, history.size()], Vector2(end.x - 83.0, p.y + 36), 14, GOLD)
	hud.stroke(p + Vector2(24, 50), Vector2(end.x - 24.0, p.y + 50), hud.alpha(BRASS, 0.5))
	hud.ink_txt(String(entry.speaker), p + Vector2(24, 80), 17, JADE if entry.speaker == "魔法师" else RED, true)
	for i in rows.size():
		hud.ink_txt(rows[i], p + Vector2(24, 111.0 + i * (fs + 9.0)), fs, PAPER)
	for i in reply_rows.size():
		hud.ink_txt(reply_rows[i], p + Vector2(24, 121.0 + (i + rows.size()) * (fs + 9.0)), fs, GOLD)
	var bw: = minf(107.0, (width - 65.0) / 3.0)
	_button(hud, "上一句", "dialogue_prev", Rect2(p.x + 22, end.y - 56, bw, 42), false, history_page > 0)
	_button(hud, "下一句", "dialogue_next", Rect2(p.x + 30 + bw, end.y - 56, bw, 42), false, history_page + 1 < history.size())
	_button(hud, "返回", "dialogue_close", Rect2(end.x - 22 - bw, end.y - 56, bw, 42), true)

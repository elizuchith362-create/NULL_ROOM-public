extends Control
## Pure story pages. The host owns graph navigation, scene art, music and
## pausing; ordinary battle conversations keep their own dialogue_folio.
signal advanced(choice_index: int)
signal glyph_tick

const GOLD := Color("#e8c685")
const DUST := Color("#a4906d")
const IVORY := Color("#f8edd4")
const INK := Color("#0b2026ee")
const DIM := Color("#bfccbf")
const IDLE := -9
const MAX_LOG_PAGES := 100

var history: Array[Dictionary] = []
var _node: Dictionary
var _mode := "story"
var _font: Font
var _title: Font
var _portrait: Texture2D
var _portraits := preload("res://minigames/dark_ruins/game/story_portraits.gd").new()
var _area := Rect2()
var _plate := Rect2()
var _face := Rect2()
var _auto_hit := Rect2()
var _log_hit := Rect2()
var _close_hit := Rect2()
var _prev_hit := Rect2()
var _next_hit := Rect2()
var _journal := Rect2()
var _body_origin := Vector2.ZERO
var _text_width := 0.
var _font_size := 20
var _leading := 26.
var _pages: Array[String] = []
var _lines: Array = []
var _options: Array = []
var _choice_hits: Array[Rect2] = []
var _choice_px := 18
var _choice_leading := 23.
var _choice_lines: Array = []
var _page := 0
var _focus := -1
var _auto := false
var _logging := false
var _log_index := 0
var _log_pages: Array = []
var _active := false
var _foreground := true
var _revealed := 0
var _char_delay := 0.
var _clock := 0.
var _voice := 0.
var _preface := 0.
var _dwell := 0.
var _down := IDLE
var _target := ""
var _start := Vector2.ZERO

func install(_host: Node) -> void:
	name = "StoryFolio"
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fallback := load("res://assets/fonts/null_room_cjk_ui_subset.ttf") as Font
	_font = fallback if fallback else ThemeDB.fallback_font
	_title = _font
	var face := load("res://minigames/dark_ruins/fonts/title.otf") as Font
	if face:
		_title = face.duplicate() as Font
		_title.fallbacks = [_font]
	resized.connect(_layout)
	hide()

func show_line(node: Dictionary, presentation: String = "story") -> void:
	_node = node
	_mode = presentation
	_options = node.get("choices", []).slice(0,3)
	if _mode == "toast" and not _options.is_empty():
		_mode = "dialogue"
	process_mode = Node.PROCESS_MODE_PAUSABLE if _mode == "toast" else Node.PROCESS_MODE_ALWAYS
	_portrait = null if _mode == "toast" else _portraits.for_graph(str(node.get("portrait","")),node.get("_portrait_theme","")=="opening")
	_active = true
	_logging = false
	_down = IDLE
	_focus = -1
	_preface = maxf(0., float(node.get("_preface",0.)))
	_char_delay = maxf(0.,float(node.get("typeMs",36.))) / 1000.
	_page = 0
	_revealed = 0
	_pages.clear()
	show()
	_layout()
	_start_page()

func dismiss() -> void:
	_active = false
	_auto = false
	_down = IDLE
	history.clear()
	_log_pages.clear()
	_portrait = null
	_portraits.clear()
	hide()

# Use Godot text shaping once on the complete sentence, not the growing
# substring. A newly revealed character can never move previous words.
func _wrap(words: String, width: float, px: int) -> Array[String]:
	var rows: Array[String] = []
	var para := TextParagraph.new()
	para.width = maxf(1.,width-2.)
	para.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	para.add_string(words,_font,px)
	var cursor := 0
	for i in para.get_line_count():
		var end := para.get_line_range(i).y
		rows.append(words.substr(cursor,end-cursor))
		cursor = end
	if cursor < words.length() or rows.is_empty():
		rows.append(words.substr(cursor))
	return rows

func _layout() -> void:
	if not _active or size.x <= 0. or size.y <= 0.:
		return
	var seen := _revealed
	for i in _page:
		seen += _pages[i].length()
	_area = Rect2(Vector2.ZERO,size)
	if OS.has_feature("mobile"):
		var inset := get_screen_transform().affine_inverse() * Rect2(DisplayServer.get_display_safe_area())
		if inset.has_area() and inset.intersects(_area):
			_area = _area.intersection(inset)
	var w := _area.size.x
	var h := _area.size.y
	var margin := maxf(12.,w*.06)
	var compact := _mode == "dialogue"
	var toast := _mode == "toast"
	var plate_height := 90. if toast else (122. if compact else 140.)
	var bottom := _area.end.y-maxf(16.,h*.047)
	var width := minf(w-2.*margin, 790. if toast else 1050.)
	_plate = Rect2(_area.get_center().x-width*.5,bottom-plate_height,width,plate_height)
	_face = Rect2()
	_font_size = 18 if compact or toast else 20
	_leading = 24. if compact or toast else 26.
	var inset_x := 28.
	var inset_r := 50.
	if _portrait:
		var mage: bool = _node.get("portrait","") == "mage"
		var aspect := _portrait.get_size().aspect()
		var fw := minf(_plate.size.x*.22,h*(.52 if compact else .685)*aspect)
		var fx := _plate.end.x-fw-10. if mage else _plate.position.x+10.
		_face = Rect2(fx,bottom-fw/aspect,fw,fw/aspect)
		if mage: inset_r += fw
		else: inset_x += fw
	_body_origin = _plate.position + Vector2(inset_x, 24. if toast else (40. if compact else 45.))
	_text_width = width-inset_x-inset_r
	var controls := _area.position+Vector2(w-margin-88.,maxf(12.,h*.033))
	_auto_hit = Rect2(controls,Vector2(88,46))
	_log_hit = Rect2(controls-Vector2(93,0),Vector2(88,46))
	_journal = Rect2(_area.get_center().x-width*.5,_area.position.y+h*.11,width,h*.78)
	_close_hit = Rect2(_journal.end.x-110.,_journal.position.y+8.,96.,46.)
	_prev_hit = Rect2(_journal.position.x+18.,_journal.end.y-60.,110.,48.)
	_next_hit = Rect2(_journal.end.x-128.,_journal.end.y-60.,110.,48.)
	_pages.clear()
	_lines.clear()
	var words_to_show := str(_node.get("body",""))
	if toast and not str(_node.get("speaker","")).is_empty():
		words_to_show = str(_node.speaker) + "：" + words_to_show
	var rows := _wrap(words_to_show,_text_width,_font_size)
	var capacity := 2 if toast else 3
	for j in range(0,rows.size(),capacity):
		var part := rows.slice(j,j+capacity)
		_pages.append("".join(part))
		_lines.append(part)
	_page = 0
	while _page < _pages.size()-1 and seen > _pages[_page].length():
		seen -= _pages[_page].length()
		_page += 1
	_revealed = seen
	_arrange_choices()
	if _logging: _make_log()
	_down = IDLE
	queue_redraw()

func _arrange_choices() -> void:
	# Reserve the visible portrait even at maximum option length. Never let
	# its silhouette cover a choice or leave an invisible target underneath.
	var left := _plate.position.x
	var right := _plate.end.x
	if _portrait:
		if _node.get("portrait","") == "mage": right = _face.position.x-12.
		else: left = _face.end.x+12.
	var max_w := minf(right-left,740.)
	var labels: Array[String] = []
	var longest := 0.
	for choice in _options:
		var label := " ".join(str(choice.label).replace("\r","").replace("\t"," ").split("\n",false))
		labels.append(label)
		longest = maxf(longest,_font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x)
	var ow := clampf(longest+78.,minf(max_w,304.),max_w)
	var ox := clampf(_plate.get_center().x-ow*.5,left,right-ow)
	for px in [18,17,16,15,14]:
		_choice_hits.clear()
		_choice_lines.clear()
		_choice_px = px
		_choice_leading = float(px)+5.
		var anchor := _plate.position.y-15.
		for k in range(labels.size()-1,-1,-1):
			var lines := _wrap(labels[k],ow-74.,px)
			var oh := maxf(48.,lines.size()*_choice_leading+16.)
			anchor -= oh
			_choice_hits.push_front(Rect2(ox,anchor,ow,oh))
			_choice_lines.push_front(lines)
			anchor -= 7.
		if anchor >= _auto_hit.end.y: break

func _start_page() -> void:
	_revealed = 0 if _char_delay > 0. else _pages[_page].length()
	_clock = 0.
	_voice = 0.
	_dwell = 0.
	queue_redraw()

func _revealed_all() -> bool:
	return _revealed >= _pages[_page].length()

func _selecting() -> bool:
	return _revealed_all() and _page == _pages.size()-1 and not _options.is_empty()

func _process(delta: float) -> void:
	if not _active or not _foreground or _logging or _pages.is_empty() or not is_visible_in_tree():
		return
	delta = minf(delta,.1)
	if _preface > 0.:
		_preface = maxf(0., _preface-delta)
		if _preface == 0.:queue_redraw()
		return
	if not _revealed_all():
		_clock += delta
		_voice = maxf(0.,_voice-delta)
		var upto := mini(floori(_clock/_char_delay),_pages[_page].length())
		if upto > _revealed:
			_revealed = upto
			queue_redraw()
			if _voice <= 0. and not _pages[_page][upto-1] in " \n\t，。！？、…：；,.?!":
				_voice = .09
				glyph_tick.emit()
		return
	if _selecting() or (not _auto and _mode != "toast"):
		return
	_dwell += delta
	var delay := clampf(1.65+_revealed*.038,2.,6.)
	if _page == _pages.size()-1:
		delay += maxf(0.,float(_node.get("wait",0.)))
	if _dwell >= delay:
		_accept()

func _accept(choice: int = -1) -> void:
	if not _active or not _foreground or _logging or _preface > 0.:
		return
	if not _revealed_all():
		_revealed = _pages[_page].length()
		queue_redraw()
		return
	if _page < _pages.size()-1:
		_page += 1
		_start_page()
		return
	if not _options.is_empty() and (choice < 0 or choice >= _options.size()):
		return
	history.append({"speaker":str(_node.get("speaker","")),"body":str(_node.get("body",""))})
	if choice >= 0:
		history.append({"speaker":"选择","body":str(_options[choice].label)})
	while history.size()>MAX_LOG_PAGES: history.pop_front()
	_active = false
	_down = IDLE
	hide()
	advanced.emit(choice)

func _make_log() -> void:
	var log_rows: Array = []
	var visible_body := ""
	for j in _page: visible_body+=_pages[j]
	visible_body += _pages[_page].left(_revealed)
	var entries := history.duplicate()
	entries.append({"speaker":str(_node.get("speaker","")),"body":visible_body})
	for entry in entries:
		if not str(entry.speaker).is_empty(): log_rows.append([str(entry.speaker),true])
		for txt in _wrap(str(entry.body),_journal.size.x-80.,18):
			log_rows.append([txt,false])
	var capacity := maxi(1,floori((_journal.size.y-143.)/26.))
	_log_pages.clear()
	for j in range(0,log_rows.size(),capacity):
		_log_pages.append(log_rows.slice(j,j+capacity))
	_log_index = _log_pages.size()-1

func _act(action: String) -> void:
	if action == "log":
		_logging = not _logging
		if _logging: _make_log()
	elif _logging:
		if action == "prev": _log_index=maxi(0,_log_index-1)
		elif action == "next": _log_index=mini(_log_pages.size()-1,_log_index+1)
	elif action == "auto":
		_auto = not _auto
		_dwell = 0.
	elif action == "say":
		_accept()
	elif action.is_valid_int() and _selecting():
		_accept(int(action))
	queue_redraw()

func _pick(pos: Vector2) -> String:
	if _logging:
		if _close_hit.has_point(pos): return "log"
		if _prev_hit.has_point(pos): return "prev"
		if _next_hit.has_point(pos): return "next"
		return ""
	if _log_hit.has_point(pos): return "log"
	if _auto_hit.has_point(pos): return "auto"
	if _selecting():
		for i in _choice_hits.size():
			if _choice_hits[i].has_point(pos): return str(i)
		return ""
	return "say"

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:
		_foreground = false
		_down = IDLE
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_APPLICATION_RESUMED]:
		_foreground = true

func _input(event: InputEvent) -> void:
	if not _active or _mode == "toast" or not is_visible_in_tree():
		return
	get_viewport().set_input_as_handled()
	if not _foreground or _preface > 0. or _pages.is_empty():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.keycode
		if key == KEY_H or (key == KEY_ESCAPE and _logging):
			_act("log")
		elif _logging:
			if key in [KEY_UP, KEY_LEFT, KEY_PAGEUP]: _act("prev")
			if key in [KEY_DOWN, KEY_RIGHT, KEY_PAGEDOWN]: _act("next")
		elif key == KEY_A:
			_act("auto")
		elif key in [KEY_1,KEY_2,KEY_3] and _selecting():
			_act(str(key-KEY_1))
		elif key in [KEY_UP,KEY_DOWN] and _selecting():
			_focus = posmod(_focus + (-1 if key == KEY_UP else 1),_options.size()) if _focus>=0 else (0 if key==KEY_DOWN else _options.size()-1)
			queue_redraw()
		elif key in [KEY_ENTER,KEY_SPACE,KEY_KP_ENTER,KEY_E,KEY_J]:
			_accept(_focus if _selecting() else -1)
		return
	var touch := event is InputEventScreenTouch
	if not touch and not (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT):
		return
	if not touch and event.device == InputEvent.DEVICE_ID_EMULATION: return
	var pointer: int = event.index if touch else -1
	var pos := get_global_transform_with_canvas().affine_inverse()*Vector2(event.position)
	if event.pressed and _down == IDLE:
		_down = pointer
		_start = pos
		_target = _pick(pos)
		if _target.is_valid_int():
			_focus = int(_target)
			queue_redraw()
	elif not event.pressed and pointer == _down:
		_down = IDLE
		if event.canceled: return
		if _logging and absf(pos.y-_start.y) > 40.:
			_act("prev" if pos.y>_start.y else "next")
		elif _target == _pick(pos) and pos.distance_to(_start)<36.:
			_act(_target)

func _h(x:float, x2:float, y:float, color:Color) -> void:
	if x2>x: draw_line(Vector2(x,y),Vector2(x2,y),color,1.,true)

func _diamond(pt:Vector2, r:float, color:Color, filled:=false) -> void:
	var dx := Vector2(r,0)
	var dy := Vector2(0,r)
	var pts := PackedVector2Array([pt-dx,pt-dy,pt+dx,pt+dy,pt-dx])
	if filled: draw_colored_polygon(pts,color)
	else: draw_polyline(pts,color,1.,true)

func _bevel(r: Rect2, notch: float) -> PackedVector2Array:
	var a := r.position
	var b := r.end
	var x := Vector2(notch,0)
	var y := Vector2(0,notch)
	return PackedVector2Array([a+x,Vector2(b.x,a.y)-x,Vector2(b.x,a.y)+y,
		b-y,b-x,Vector2(a.x,b.y)+x,Vector2(a.x,b.y)-y,a+y,a+x])

func _shell(rect: Rect2, tone: Color, edge: Color, n:float=9.) -> void:
	var outline := _bevel(rect,n)
	draw_colored_polygon(outline,tone)
	draw_polyline(outline,edge,1.,true)

func _script(text:String, p: Vector2, px:int, color:Color, face:Font=null, center:=false) -> void:
	if not face: face = _font
	text = text.replace("\n","").replace("\r","")
	if center: p.x -= face.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5
	p.y += (face.get_ascent(px)-face.get_descent(px))*.5
	draw_string(face,p.round(),text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _small(rect:Rect2, caption:String, on:=false) -> void:
	_shell(rect.grow(-4.),Color("#233f42f6") if on else Color("#061017bc"),GOLD if on else Color("#b4ab857d"),6.)
	_script(caption,rect.get_center(),16,GOLD if on else IVORY,null,true)

func _draw() -> void:
	if not _active or _preface > 0. or _pages.is_empty():
		return
	if _logging:
		draw_rect(Rect2(Vector2.ZERO,size),Color("#020c12a8"))
		_shell(_journal,INK,DUST)
		_script("剧情回顾",_journal.position+Vector2(36.,32.),21,GOLD,_title)
		_small(_close_hit,"返回")
		_h(_journal.position.x+30.,_journal.end.x-30.,_journal.position.y+64.,DUST)
		var p := _journal.position+Vector2(40.,88.)
		for row in _log_pages[_log_index]:
			_script(row[0],p,18,GOLD if row[1] else IVORY,_title if row[1] else _font)
			p.y += 26.
		_small(_prev_hit,"上一页",_log_index>0)
		_small(_next_hit,"下一页",_log_index<_log_pages.size()-1)
		_script("%d / %d" % [_log_index+1,_log_pages.size()],Vector2(_journal.get_center().x,_next_hit.get_center().y),16,DIM,null,true)
		return
	var toast := _mode == "toast"
	if _mode == "story":
		var band := size.y*.021
		draw_rect(Rect2(0,0,size.x,band),Color("#030b0fea"))
		draw_rect(Rect2(0,size.y-band,size.x,band),Color("#030b0fea"))
	if not toast:
		_small(_log_hit,"回顾")
		_small(_auto_hit,"自动中" if _auto else "自动",_auto)
	if _selecting():
		draw_rect(Rect2(Vector2.ZERO,size),Color("#07141c38"))
		for i in _options.size():
			var hit := _choice_hits[i]
			var text_lines: Array = _choice_lines[i]
			var tone := GOLD if i==_focus else IVORY
			_shell(hit,Color("#203c3efa") if i==_focus else Color("#0b2026f6"),GOLD if i==_focus else DUST)
			_diamond(Vector2(hit.position.x+19.,hit.get_center().y),5.,GOLD,i==_focus)
			var y := hit.get_center().y-(text_lines.size()-1)*_choice_leading*.5
			for line in text_lines:
				_script(line,Vector2(hit.get_center().x,y),_choice_px,tone,null,true)
				y += _choice_leading
	_shell(_plate,INK,DUST)
	draw_polyline(_bevel(_plate.grow(-5.),6.),Color("#c4a4783a"),1.,true)
	if _portrait:
		draw_texture_rect(_portrait,_face,false)
		_h(_face.position.x,_face.end.x,_face.end.y,DUST)
	var speaker := str(_node.get("speaker","")).replace("\n"," ").replace("\t"," ")
	var x := _body_origin.x
	var first_y := _body_origin.y+_leading*.5
	if _lines[_page].size() == 1: first_y += 9.
	if not toast and not speaker.is_empty():
		var y := _plate.position.y+(24. if _mode=="dialogue" else 27.)
		if _lines[_page].size() == 1: y += 5.
		var px := 21
		while px>14 and _title.get_string_size(speaker,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>_text_width-34.:px-=1
		_diamond(Vector2(x+6.,y),6.,GOLD)
		_diamond(Vector2(x+6.,y),2.4,GOLD,true)
		_script(speaker,Vector2(x+24.,y),px,GOLD,_title)
		var start := x+40.+_title.get_string_size(speaker,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		_h(start,x+_text_width+18.,y,Color("#b6925c80"))
		_diamond(Vector2(x+_text_width+21.,y),3.,DUST,true)
	elif not toast:
		first_y = _plate.get_center().y-(_lines[_page].size()-1)*_leading*.5
		_diamond(Vector2(x-9.,first_y),3.,GOLD,true)
	var limit := _revealed
	for line in _lines[_page]:
		if limit<=0: break
		_script(line.left(limit),Vector2(x,first_y),_font_size,IVORY)
		limit -= line.length()
		first_y += _leading
	if _revealed_all() and not _selecting() and not toast:
		var p := Vector2(x+_text_width+22.,_plate.end.y-24.)
		_diamond(p,7.,GOLD)
		_diamond(p,2.7,GOLD,true)

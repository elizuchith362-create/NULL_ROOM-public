# A restrained, ink-and-moonlight overlay for the bedroom only. Each mark is a
# mouse-transparent child. The original touch rectangles, accessible button
# labels and input routing stay on their hosts. No postprocess or 3D viewport.
extends Control

enum Part { RING, THUMB, FOCUS, ACTION, KEY, PAUSE, SWIPE }

const INK := Color("050a12")
const SILVER := Color("c8d5e0")
const PAPER := Color("f3f1e9")
const BRASS := Color("e5ca97")

var part: Part
var direction := Vector2.ZERO
var held := false
var title := ""
var symbol := ""
var _lettering: FontVariation


func mount(host: Control, kind: Part) -> void:
	part = kind
	name = "MoonInk"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	host.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if part in [Part.ACTION, Part.KEY]:
		_lettering = FontVariation.new()
		_lettering.base_font = host.get_theme_font("font")
		_lettering.spacing_glyph = 1


func present(value: String, motif: String) -> void:
	if title == value and symbol == motif:
		return
	title = value
	symbol = motif
	queue_redraw()


func hold(value: bool) -> void:
	if held != value:
		held = value
		queue_redraw()


func steer(value: Vector2) -> void:
	if direction != value:
		direction = value
		queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	match part:
		Part.RING: _pad(c)
		Part.THUMB: _thumb(c)
		Part.FOCUS: _focus_mark(c)
		Part.ACTION: _action(c)
		Part.KEY: _keyboard(c)
		Part.PAUSE: _pause_mark(c)
		Part.SWIPE: _swipe(c)


# Feather the contrast behind small white details. No time-based redraws:
# Godot caches these instructions until the corresponding state changes.
func _shade(c: Vector2, r: float, a: float) -> void:
	for i in 6:
		draw_circle(c,r*(1.0-0.10*i),Color(INK,a*(i+1)/21.0),true,-1.0,true)


func _cut(c: Vector2, radius: float, angle: float, span: float, color: Color, w := 1.0) -> void:
	draw_arc(c,radius,angle-span*0.5,angle+span*0.5,ceili(radius*span*0.26)+3,color,w,true)


func _diamond(c: Vector2, side: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([c+Vector2(0,-side),c+Vector2(side*0.73,0),c+Vector2(0,side),c+Vector2(-side*0.73,0)]),color)


func _pad(c: Vector2) -> void:
	var moving := direction.length_squared() > 0.015
	var edge := 0.61 if moving else 0.41
	draw_circle(c,75.0,Color(INK,0.16),true,-1.0,true)
	for i in 4:
		var a := PI*0.5*i
		var outward := Vector2.from_angle(a)
		_cut(c,75.0,a+PI*0.25,1.365,Color(INK,0.45),2.5)
		_cut(c,75.0,a+PI*0.25,1.365,Color(SILVER,edge))
		var active := moving and direction.normalized().dot(outward) > 0.75
		var tone := BRASS if active else Color(SILVER,edge+0.20)
		var at := c+outward*75.0
		draw_line(at-outward*4.5,at+outward*4.5,Color(INK,0.58),2.8,true)
		draw_line(at-outward*4.5,at+outward*4.5,tone,1.3,true)
		draw_circle(c+outward*61.0,1.25,tone,true,-1.0,true)
	if moving:
		_cut(c,89.0,direction.angle(),0.41,Color(INK,0.75),3.0)
		_cut(c,89.0,direction.angle(),0.41,Color(BRASS,0.92),1.6)
		_diamond(c,3.5,Color(SILVER,0.58))


func _thumb(c: Vector2) -> void:
	_shade(c,36.0,0.38)
	if held:
		draw_circle(c,26.5,Color(INK,0.85),true,-1.0,true)
	draw_circle(c,26.5,Color(SILVER,0.16 if held else 0.105),true,-1.0,true)
	draw_circle(c,26.5,Color(INK,0.48),false,3.0,true)
	draw_circle(c,26.5,Color(BRASS if held else PAPER,0.89 if held else 0.70),false,1.25,true)
	_cut(c,23.0,-1.97,1.28,Color(PAPER,0.28))
	_diamond(c,5.5,Color(INK,0.8))
	_diamond(c,4.0,Color(BRASS if held else PAPER,0.87))


func _focus_mark(c: Vector2) -> void:
	if held:
		for a in [0.0,PI]:
			_cut(c,8.5,a,2.09,Color(INK,0.80),3.0)
			_cut(c,8.5,a,2.09,Color(BRASS,0.95),1.25)
	draw_circle(c,3.4,Color(INK,0.75),true,-1.0,true)
	draw_circle(c,2.15,BRASS if held else Color(PAPER,0.95),true,-1.0,true)


func _pause_mark(c: Vector2) -> void:
	_shade(c,32.0,0.48)
	for side in [-1.0,1.0]:
		_cut(c,20.5,side*PI*0.5,2.27,Color(SILVER,0.46))
		var p := c+Vector2(side*4,0)
		draw_line(p-Vector2(0,8),p+Vector2(0,8),Color(INK,0.80),5.0,true)
		draw_line(p-Vector2(0,8),p+Vector2(0,8),Color(PAPER,0.90),2.5,true)


func _swipe(c: Vector2) -> void:
	for side in [-1.0,1.0]:
		var p := c+Vector2(side*16,0)
		var v := Vector2(side,0)
		var tip := PackedVector2Array([p-v*4.5+Vector2(0,4),p,p-v*4.5-Vector2(0,4)])
		draw_polyline(tip,Color(INK,0.70),3.0,true)
		draw_polyline(tip,Color(SILVER,0.86),1.3,true)
		draw_line(c+v*5,p,Color(SILVER,0.76),1.0,true)
	_diamond(c,3.5,BRASS)


func _stroke(c: Vector2, xy: Array, col: Color, w := 1.5) -> void:
	var pts := PackedVector2Array()
	for i in range(0,xy.size(),2):
		pts.append(c+Vector2(xy[i],xy[i+1]))
	draw_polyline(pts,col,w,true)


func _icon(c: Vector2, col: Color) -> void:
	match symbol:
		"computer":
			_stroke(c,[-13,6,-13,-10,13,-10,13,6,-13,6],col)
			_stroke(c,[-5,11,5,11],col)
			_stroke(c,[0,6,0,11],col)
			_stroke(c,[-9,-3,-5,-6],BRASS,1.3)
		"lamp":
			_stroke(c,[-11,1,-6,-11,6,-11,11,1,-11,1],col)
			_stroke(c,[0,1,0,11],col)
			_stroke(c,[-6,11,6,11],col)
			_stroke(c,[6,1,6,5],BRASS,1.2)
			draw_circle(c+Vector2(6,6),1.5,BRASS,true,-1.0,true)
		"curtain":
			_stroke(c,[-12,-10,12,-10],col)
			_stroke(c,[-10,-10,-10,0,10,0,10,-10],col)
			_stroke(c,[-10,-5,10,-5],col)
			_stroke(c,[0,0,0,7],BRASS,1.25)
			_diamond(c+Vector2(0,9),2.6,BRASS)
		"drawer":
			_stroke(c,[-12,9,-12,-3,-7,-9,7,-9,12,-3,12,9,-12,9],col)
			_stroke(c,[-12,-3,12,-3],col)
			_stroke(c,[-3,2,3,2],BRASS)
		"wardrobe":
			_stroke(c,[-10,12,-10,-11,10,-11,10,12,-10,12],col)
			_stroke(c,[0,12,0,-11],col)
			for x in [-3,3]:
				_stroke(c,[x,-1,x,3],BRASS)
		_:
			# Inspection is an eye rather than an action-game pickup target.
			var outer := PackedVector2Array()
			for i in 33:
				var x := float(i)/16.0-1.0
				outer.append(c+Vector2(x*14.0,(x*x-1.0)*8.3))
			for i in 33:
				var x := 1.0-float(i)/16.0
				outer.append(c+Vector2(x*14.0,(1.0-x*x)*8.3))
			draw_polyline(outer,col,1.5,true)
			draw_circle(c,4.6,col,false,1.3,true)
			draw_circle(c,1.9,BRASS,true,-1.0,true)


func _caption(c: Vector2, px: int, width: float) -> void:
	var baseline := roundf(c.y+(_lettering.get_ascent(px)-_lettering.get_descent(px))*0.5)
	var at := Vector2(roundf(c.x-width*0.5),baseline)
	draw_string_outline(_lettering,at,title,HORIZONTAL_ALIGNMENT_CENTER,width,px,4,Color(INK,0.81))
	draw_string(_lettering,at,title,HORIZONTAL_ALIGNMENT_CENTER,width,px,PAPER)


func _action(c: Vector2) -> void:
	var p := c-Vector2(0,18)
	_shade(p,49.0,0.75)
	if held:
		draw_circle(p,30,Color(BRASS,0.21),true,-1.0,true)
	for a in [0.0,PI]:
		_cut(p,31.0,a,2.78,Color(INK,0.63),3.0)
		_cut(p,31.0,a,2.78,Color(BRASS,0.99 if held else 0.75),1.2)
	_diamond(p-Vector2(0,31),3.7,BRASS)
	_icon(p,BRASS if held else PAPER)
	var px := 19
	while px > 12 and _lettering.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > size.x-4.0:
		px -= 1
	_caption(c+Vector2(0,36),px,size.x-4.0)


func _keyboard(c: Vector2) -> void:
	var w := minf(_lettering.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x, size.x-48)
	var p := (c-Vector2(w*0.5+7.0,0)).round()
	var key := Rect2(p-Vector2(13,13),Vector2(26,26))
	draw_rect(key,Color(INK,0.73))
	draw_rect(key,Color(BRASS,0.84),false,1.0)
	var font := ThemeDB.fallback_font
	draw_string(font,p+Vector2(-12,5),"E",HORIZONTAL_ALIGNMENT_CENTER,24,15,PAPER)
	_caption(c+Vector2(20,0),18,w+2)

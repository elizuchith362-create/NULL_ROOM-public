extends Control
## An etched oath-reader over the diorama; all UI artwork is analytic CanvasItem geometry.
signal command(value: String)

const CREME:=Color("#f8edd4")
const PARCHMENT:=Color("#d5d1bb")
const GOLD:=Color("#e8c685")
const BRONZE:=Color("#a4906d")
const GOLD_SHADE:=Color("#675845")
const GOLD_DUST:=Color("#a38b60")
const INK:=Color("#10272c")
const SHADOW:=Color("#0b2026")
const DARK:=Color("#102d33")
const MOSS:=Color("#a2c0b1")
const SEAL:=Color("#a64542")
const RUBY:=Color("#ca5854")
const VERMILION:=Color("#f18d79")

const Gifts=preload("res://minigames/dark_ruins/game/campaign_magic.gd")
const Icons=preload("res://minigames/dark_ruins/game/legacy_magic_icons.gd")
var magic:Gifts
var magic_offers:Array=[]
var magic_preview:=-1
var magic_tap:=false
var magic_icons:Dictionary={}
var font:Font
var serif:Font
var info:Dictionary={}
var slots:Dictionary={}
var layout:=preload("res://minigames/dark_ruins/game/safe_touch_layout.gd").new()
var thumb:Dictionary={}
var touch:bool=false
var embedded:=false
var story_exit_only:=false
var dialogue_line:Dictionary={}
var dialogue_focused:=true
var dialogue_folio:=preload("res://minigames/dark_ruins/game/dialogue_folio.gd").new()
var dialogue_portraits_store:=preload("res://minigames/dark_ruins/game/story_portraits.gd").new()
var drawn_hero_expression:="neutral"
var dialogue_hero_bounds:=Rect2()
var dialogue_mage:Texture2D
var dialogue_mage_bounds:=Rect2()
# Speaker lighting only: the active page still owns the expression and input.
const PORTRAIT_FOCUS_TIME:=.15
const PORTRAIT_LISTEN:=Color(.765,.795,.785,1.)
var _hero_focus:=-1.
const DIALOGUE_MAGE_PATH := "res://minigames/dark_ruins/art/mage_dialogue.png"
var scheme:="buttons"
var tutorial:Dictionary={}
var section:Dictionary={}
var buttons:Array=[]
var touch_axis:=0.0
var hold:=false
var jump_tap:=false
var attack_tap:=false
var drop_tap:=false
var enter_tap:=false
var down_hold:=false
var now:=0.0
var vitality_hp:=-1
var vitality_loss:=-1
var vitality_until:=0.0
var folio := preload("res://minigames/dark_ruins/game/title_folio.gd").new()
var shading:Texture2D
var current_visual_state:=""
var practice_console:Control

func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	font=ThemeDB.fallback_font
	serif=ThemeDB.fallback_font
	if ResourceLoader.exists("res://minigames/dark_ruins/fonts/text.otf"): font=load("res://minigames/dark_ruins/fonts/text.otf")
	if ResourceLoader.exists("res://minigames/dark_ruins/fonts/title.otf"): serif=load("res://minigames/dark_ruins/fonts/title.otf")
	const CJK:="res://assets/fonts/null_room_cjk_ui_subset.ttf"
	if ResourceLoader.exists(CJK):
		var fallback:=load(CJK) as Font
		font=font.duplicate() as Font
		serif=serif.duplicate() as Font
		font.fallbacks=[fallback]
		serif.fallbacks=[fallback]
	touch=DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	folio.mount(self)
	shading=make_wash(true)

func make_wash(overlay:bool) -> Texture2D:
	var image:=Image.create(96,64,false,Image.FORMAT_RGBA8)
	for y in 64:
		for x in 96:
			var u:float=x/95.0
			var v:float=y/63.0
			var edge:=pow(maxf(absf(u-.5)*1.62,absf(v-.45)*1.72),2.2)*.58
			var focus:=exp(-6.0*pow(u-.47,2.0)-9.9*pow(v-.50,2.0))
			var weight:=clampf((.19+edge+.44*focus) if overlay else edge*.92+.46*focus+.10*maxf(0.,.5-u),0.,.87)
			image.set_pixel(x,y,Color(.026+.032*v,.081+.027*v,.103+.031*v,weight))
	return ImageTexture.create_from_image(image)

# Keep CanvasItem's retained drawing only for a static touch pause sheet.
# Mouse hover, vitality flash, dialogue, and layout transitions remain live.
var _pause_sheet_key:Array=[]

func _process(dt:float) -> void:
	now+=dt
	if dialogue_focused and bool(info.get("active",true)) and dialogue_folio.step(dt):command.emit("say")
	_step_portrait_focus(dt)
	folio.sync(info.get("state","")=="title" and dialogue_line.is_empty(),size)
	update_vitality()
	if touch and current_visual_state=="pause" and info.get("state","")=="pause" and dialogue_line.is_empty() and now>=vitality_until and not layout.editing:
		var key:Array=[size,scheme,int(info.get("level",1)),pause_page,pause_focus,pause_setting_error,_pause_pressed,_pause_inside]
		if _pause_sheet_key==key:return
		_pause_sheet_key=key
	else:
		_pause_sheet_key.clear()
	queue_redraw()

func alpha(c:Color,a:float) -> Color:
	return Color(c.r,c.g,c.b,c.a*a)

func stroke(a:Vector2,b:Vector2,c:Color,w:float=1.0) -> void:
	draw_line(a,b,c,w,false)

func vertices(local:Array,o:Vector2=Vector2.ZERO,m:float=1.0) -> PackedVector2Array:
	var arr:=PackedVector2Array()
	for a in local: arr.append(o+Vector2(a[0],a[1])*m)
	return arr

func shape(local:Array,o:Vector2,s:float,c:Color) -> void:
	draw_colored_polygon(vertices(local,o,s),c)

func polyline(local:Array,o:Vector2,s:float,c:Color,thick:float=1.0) -> void:
	draw_polyline(vertices(local,o,s),c,thick,false)

func box_outline(r:Rect2,cut:float) -> PackedVector2Array:
	var a:=r.position
	var z:=r.end
	return PackedVector2Array([a+Vector2(cut,0),Vector2(z.x-cut,a.y),Vector2(z.x,a.y+cut),Vector2(z.x,z.y-cut),z-Vector2(cut,0),Vector2(a.x+cut,z.y),Vector2(a.x,z.y-cut),Vector2(a.x,a.y+cut),a+Vector2(cut,0)])

func plate(r:Rect2,base:Color,edge:Color,cut:float=7.,gloss:float=.0) -> void:
	draw_colored_polygon(box_outline(r,cut).slice(0,8),base)
	draw_polyline(box_outline(r,cut),edge,1.0,false)
	if gloss>.005:
		var hi:=r.grow(-3.5)
		draw_polyline(box_outline(hi,maxf(2.,cut-2.)).slice(0,3),alpha(GOLD,gloss),1.0,false)
		stroke(Vector2(hi.position.x+cut,hi.end.y),Vector2(hi.end.x-cut,hi.end.y),alpha(GOLD,gloss*.50))

func diamond(p:Vector2,rx:float,ry:float,c:Color,fill:bool=true) -> void:
	var b:=PackedVector2Array([p+Vector2(0,-ry),p+Vector2(rx,0),p+Vector2(0,ry),p+Vector2(-rx,0),p+Vector2(0,-ry)])
	if fill: draw_colored_polygon(b.slice(0,4),c)
	else: draw_polyline(b,c,1.,false)

func ink_txt(t:String, p:Vector2, sz:int, col:Color=CREME, display:bool=false, shad:bool=false) -> void:
	var f:=serif if display else font
	if shad: draw_string_outline(f,p,t,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,3,alpha(SHADOW,.75*col.a))
	draw_string(f,p,t,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,col)

func _control_scale_label() -> String:
	# TouchLayout stores 0.05 steps in a single-precision Vector3. Read its
	# unformatted scale and recover the step before rounding a 1.15 or 2.65
	# tie. Do not snap the size, hit box, drag data or saved preference.
	var steps := roundi(layout.ratio(layout.mode, layout.selected) * 20.0)
	return "%.1f×" % (roundf(steps / 2.0) * 0.1)


func title_text(t:String,x:float,y:float,s:int,col:Color=CREME,display:bool=true,shad:bool=false) -> void:
	# The compiled layout sends its scale through this one text entry point.
	# Format before measuring so the centered readout never shifts sideways.
	if layout.editing and t.ends_with("×"):
		t = _control_scale_label()
	var f:=serif if display else font
	var w:=f.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,s).x
	ink_txt(t,Vector2(x-w*.5,y),s,col,display,shad)

func letters(word:String,x:float,y:float,sz:int,gap:float,col:Color=GOLD,display:bool=false) -> void:
	var f:=serif if display else font
	var width:float=0
	var strides:Array[float]=[]
	for c in word:
		var a:=f.get_string_size(c,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x+gap
		width+=a
		strides.append(a)
	var px:=x-(width-gap)*.5
	for i in word.length():
		ink_txt(word[i],Vector2(px,y),sz,col,display)
		px+=strides[i]

func scroll_rule(x:float,y:float,w:float,a:float=1.0) -> void:
	var o:=Vector2(x,y)
	var side:=w*.5
	stroke(o+Vector2(-side+5.,0),o+Vector2(-16.,0),alpha(BRONZE,.69*a))
	stroke(o+Vector2(16.,0),o+Vector2(side-5.,0),alpha(BRONZE,.69*a))
	stroke(o+Vector2(-48.,2.7),o+Vector2(-24.,2.7),alpha(GOLD_DUST,.39*a))
	stroke(o+Vector2(24.,2.7),o+Vector2(48.,2.7),alpha(GOLD_DUST,.39*a))
	diamond(o,10.,4.6,alpha(BRONZE,.87*a),false)
	diamond(o,3.,1.9,alpha(GOLD,.93*a))
	diamond(o+Vector2(-side+3.,0),2.,2.,alpha(GOLD_DUST,.92*a))
	diamond(o+Vector2(side-3.,0),2.,2.,alpha(GOLD_DUST,.92*a))

func compass(o:Vector2,r:float,a:float=1.0) -> void:
	draw_arc(o,r,0.,TAU,48,alpha(GOLD_DUST,.55*a),1.0,false)
	draw_arc(o,r*.79,PI*.20,PI*.80,18,alpha(BRONZE,.63*a),1.0,false)
	draw_arc(o,r*.79,PI*1.20,PI*1.80,18,alpha(BRONZE,.63*a),1.0,false)
	for i in range(16):
		var d:=Vector2.from_angle(TAU*i/16)
		var q:=.12 if i%4==0 else .055
		stroke(o+d*(r-r*q),o+d*(r+r*q),alpha(GOLD,(.91 if i%4==0 else .48)*a))
	for i in range(8):
		var d:=Vector2.from_angle(i*PI*.25)
		var side:=d.orthogonal()
		var depth:=.66 if i%2==0 else .37
		var d1:=o+d*r*depth
		var d2:=o+side*r*.13
		draw_colored_polygon(PackedVector2Array([o,d1,d2]),alpha(GOLD_DUST,(.84 if i%2==0 else .57)*a))
		# The other half is cut ink, not filled; it gives the compass an engraved bevel.
		stroke(d1,o-side*r*.13,alpha(GOLD,(.77 if i%2==0 else .30)*a))
	diamond(o,2.6,2.6,alpha(CREME,.75*a))

func filigree(p:Vector2,s:float,m:Vector2,a:float=1.) -> void:
	var points:=[Vector2(2,28),Vector2(2,13),Vector2(13,2),Vector2(45,2)]
	var inner:=[Vector2(5,34),Vector2(5,18),Vector2(19,5),Vector2(34,5)]
	for i in range(3):
		stroke(p+points[i]*m*s,p+points[i+1]*m*s,alpha(BRONZE,.84*a))
		stroke(p+inner[i]*m*s,p+inner[i+1]*m*s,alpha(GOLD_DUST,.50*a))
	var terminal:=p+Vector2(48,2)*m*s
	diamond(terminal,2.2*s,1.7*s,alpha(GOLD,.91*a))
	diamond(p+Vector2(12,12)*m*s,3.3*s,3.3*s,alpha(GOLD,.82*a),false)

func lantern(o:Vector2,s:float,c:Color) -> void:
	polyline([[0,-13],[0,-9],[8,-5],[6,6],[0,10],[-6,6],[-8,-5],[0,-9]],o,s,c,1.15)
	polyline([[-8,-5],[8,-5]],o,s,c,.89)
	polyline([[-6,6],[6,6]],o,s,c,.85)
	polyline([[0,10],[0,13]],o,s,c,1.05)
	diamond(o,.90*s,3.0*s,c)

func seal(o:Vector2,s:float,a:float=1.0) -> void:
	var frame:=Rect2(o-Vector2(14,14)*s,Vector2(28,28)*s)
	plate(frame,alpha(SEAL,.59*a),alpha(VERMILION,.63*a),4.5*s,.0)
	lantern(o,s*.73,alpha(CREME,.90*a))
	stroke(o+Vector2(-7,10)*s,o+Vector2(7,10)*s,alpha(VERMILION,.66*a))

func action(t:String,id:String,r:Rect2,accent:bool=false) -> void:
	var hover:=r.has_point(get_local_mouse_position()) and not touch
	var o:=r.get_center()
	var over:=accent or hover
	var fill:=alpha(DARK,.93 if hover else (.83 if accent else .59))
	plate(r,fill,alpha(GOLD if over else BRONZE,.86 if over else .57),8.0,.44 if over else .17)
	if over:
		stroke(Vector2(r.position.x+16.,r.position.y+3.),Vector2(r.end.x-16.,r.position.y+3.),alpha(GOLD,.38))
		draw_line(Vector2(o.x-21.,r.end.y+3.),Vector2(o.x+21.,r.end.y+3.), alpha(GOLD,.44),1.,false)
	diamond(Vector2(r.position.x+14.,o.y),4.5,2.5,alpha(GOLD,.88 if over else .45),false)
	diamond(Vector2(r.end.x-14.,o.y),4.5,2.5,alpha(GOLD,.88 if over else .45),false)
	title_text(t,o.x,o.y+5.6,17 if accent else 15,CREME if over else PARCHMENT,true)
	buttons.append({"id":id,"rect":r})

func scheme_action(r:Rect2) -> void:
	var h:=r.has_point(get_local_mouse_position()) and not touch
	var o:=r.get_center()
	title_text("触屏 · "+("摇杆" if scheme=="stick" else "方向键"),o.x,o.y+4,12,GOLD if h else PARCHMENT,false)
	stroke(o+Vector2(-65,10),o+Vector2(65,10),alpha(BRONZE,.60 if h else .32))
	diamond(o+Vector2(-72,10),2.,1.7,alpha(GOLD_DUST,.85))
	diamond(o+Vector2(72,10),2.,1.7,alpha(GOLD_DUST,.85))
	buttons.append({"id":"scheme","rect":r})

func controls() -> void:
	slots=layout.centers(scheme,size).duplicate()
	slots.erase("pause")
	if magic==null:slots.erase("magic")
	if magic==null or not magic.aiming:
		slots.erase("aim")
		thumb.erase("aim")

func glyph(id:String,o:Vector2,c:Color,scale:float=1.) -> void:
	match id:
		"left","right":
			var d:float=-1.0 if id=="left" else 1.0
			var s:=scale
			shape([[11*d,0],[-1*d,-8],[-5*d,-8],[3*d,0],[-5*d,8],[-1*d,8]],o,s,c)
			polyline([[-3*d,-5],[-9*d,0],[-3*d,5]],o,s,alpha(c,.6),1.)
		"jump":
			polyline([[-10,5],[-4,-3],[0,-11],[4,-3],[10,5]],o,scale,c,1.6)
			polyline([[-7,7],[0,3],[7,7]],o,scale,c,1.4)
			polyline([[-3,9],[0,11],[3,9]],o,scale,alpha(c,.55),1.)
			diamond(o+Vector2(0,-6)*scale,1.05,2.1,c)
		"attack":
			shape([[10,-12],[9,-6],[-1,6],[-5,2]],o,scale,c)
			polyline([[2,-3],[-5,4]],o,scale,alpha(SHADOW,.88),1.)
			polyline([[-8,1],[0,9]],o,scale,c,1.35)
			polyline([[-4,5],[-9,10]],o,scale,c,1.7)
			diamond(o+Vector2(-9,10)*scale,1.9,1.9,c)
			polyline([[8,7],[12,3],[13,-2]],o,scale,alpha(c,.67),1.)
		"down":
			polyline([[-10,-8],[-6,-8],[0,-3],[6,-8],[10,-8]],o,scale,c,1.4)
			polyline([[-7,-1],[0,6],[7,-1]],o,scale,c,1.47)
			polyline([[-7,9],[7,9]],o,scale,alpha(c,.54),.95)
		"interact":
			polyline([[-8,9],[-8,-4],[-5,-9],[5,-9],[8,-4],[8,9]],o,scale,c,1.3)
			polyline([[-11,9],[11,9]],o,scale,c,1.13)
			polyline([[-3,8],[-3,-3],[3,-3],[3,8]],o,scale,alpha(c,.61),1.)
			diamond(o+Vector2(0,-9)*scale,2.2,2.2,c)
		"pause":
			polyline([[-4,-7],[-4,7]],o,scale,c,2.1)
			polyline([[4,-7],[4,7]],o,scale,c,2.1)
		"stick":
			compass(o,8.9*scale,.84)

func tact_key(o:Vector2,id:String,dim:Vector2,down:bool=false,primary:bool=false) -> void:
	var rect:=Rect2(o-dim*.5,dim)
	var edge:=alpha(GOLD if (down or primary) else BRONZE, .90 if down else (.70 if primary else .52))
	plate(rect,alpha(DARK,.85 if down else (.66 if primary else .51)),edge,minf(dim.x,dim.y)*.24,.46 if down else .19)
	var icon:=CREME if (down or primary) else PARCHMENT
	var il:float=1.05 if id=="jump" else (1.0 if id in ["left","right","attack"] else .79)
	glyph(id,o,icon,il)
	var fl:float=dim.x*.22
	var t:=o-Vector2(0,dim.y*.5)
	var b:=o+Vector2(0,dim.y*.5)
	stroke(t+Vector2(-fl,0),t+Vector2(fl,0),alpha(GOLD,.58 if down else .36))
	stroke(b+Vector2(-fl,0),b+Vector2(fl,0),alpha(GOLD,.83 if down else .42))
	if id=="jump" or id=="attack":
		var color:=GOLD if id=="jump" else VERMILION
		diamond(b-Vector2(0,2.),3.,1.65,alpha(color,.90 if primary or down else .69))
	if down:
		draw_polyline(box_outline(rect.grow(-3.5),4.5),alpha(GOLD,.41),1.,false)

func control_sheet() -> void:
	controls()
	for id in slots:
		draw_touch_key(id,slots[id],layout.ratio(scheme,id))

# Preview and play share one drawing path, including the icon, press state
# and all decorations. Scale about the key centre, never the HUD origin.
func draw_touch_key(id:String,center:Vector2,factor:float,preview:=false) -> void:
	draw_set_transform(center,0.,Vector2.ONE*factor)
	var o:=Vector2.ZERO
	var dim:Vector2=layout.SIZES[id]
	var active:=not preview and thumb.has(id)
	match id:
		"stick":
			var r:=Rect2(-dim*.5,dim)
			plate(r,alpha(DARK,.66 if active else .46),alpha(BRONZE,.61 if active else .45),16.,.29)
			glyph("left",Vector2(-29,0),alpha(BRONZE,.91),.49)
			glyph("right",Vector2(29,0),alpha(BRONZE,.91),.49)
			glyph("down",Vector2(0,22),alpha(BRONZE,.87),.45)
			var pos:=Vector2.ZERO if preview else Vector2(touch_axis*27,19 if down_hold else 0)
			diamond(pos,13.,12.,alpha(DARK,.98 if active else .85))
			diamond(pos,13.,12.,alpha(GOLD,.86 if active else .59),false)
			glyph("stick",pos,GOLD,.82)
		"magic":
			tact_key(o,id,dim,active,true)
			magic_icon("fireball" if preview else magic.equipped,o,34.)
		"aim":
			draw_circle(o,34.,alpha(SHADOW,.72))
			draw_arc(o,34.,0.,TAU,44,BRONZE,1.2,false)
			diamond(Vector2.ZERO if preview else magic.aim*20.,9.,9.,GOLD)
		"interact":
			if not preview and magic!=null and magic.aiming:
				tact_key(o,"cancel",Vector2(51,40),active)
				title_text("取消",0.,5.,14,CREME,false)
			else:
				var near:=not preview and bool(info.get("near_exit",false))
				tact_key(o,id,dim,active,near)
				if near:
					var a:=.52+.29*sin(now*6.)
					diamond(Vector2(0,-27),3.4,2.3,alpha(GOLD,a))
					diamond(Vector2(0,27),3.4,2.3,alpha(GOLD,a))
		_:
			if id=="down" and not preview:active=down_hold
			tact_key(o,id,dim,active,id=="jump")
	draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)

func update_vitality()->void:
	var st:=str(info.get("state","title"))
	if st=="title":
		vitality_hp=-1; vitality_loss=-1; vitality_until=0.
		return
	var hp:=clampi(int(info.get("hp",5)),0,5)
	if vitality_hp>=0 and hp<vitality_hp:
		vitality_loss=vitality_hp
		vitality_until=now+.48
	elif hp>vitality_hp:
		vitality_loss=-1
		vitality_until=0.
	vitality_hp=hp

func vitality(p:Vector2,hp:int)->void:
	var low:=hp<=1
	var flare:=clampf((vitality_until-now)/.48,0.,1.)
	for i in 5:
		var at:=p+Vector2(i*20.,0.)
		var r:=Rect2(at,Vector2(17.,11.))
		var is_full:=i<hp
		var gone:=not is_full and i<vitality_loss and flare>.0
		var fill:=Color("#963f42") if is_full else Color("#172328")
		var edge:=Color("#b5a681") if not is_full else (Color("#ffb98d") if low else Color("#df9680"))
		if gone: fill=fill.lerp(Color("#ffb38f"),flare*.88)
		plate(r,fill,alpha(edge,.91 if is_full or gone else .55),2.3,0.)
		if is_full:
			draw_rect(Rect2(at+Vector2(3.,2.),Vector2(11.,3.)),Color("#db655b"))
			stroke(at+Vector2(3.,7.),at+Vector2(14.,7.),alpha(Color("#602932"),.58),1.)
		else:
			stroke(at+Vector2(4.,5.5),at+Vector2(13.,5.5),alpha(BRONZE,.54),1.)

func coin_badge()->void:
	var r:=Rect2(25.,92.,78.,28.)
	plate(r,alpha(SHADOW,.88),alpha(BRONZE,.65),6.,.14)
	var at:=r.position+Vector2(17.,14.)
	var disk:=PackedVector2Array()
	for i in 8:disk.append(at+Vector2.from_angle(TAU*float(i)/8.+PI/8.)*8.)
	draw_colored_polygon(disk,Color("#885c2e"))
	draw_circle(at,5.7,Color("#e3b257"))
	draw_circle(at+Vector2(-1.2,-1.3),4.4,Color("#f4d38a"))
	diamond(at,1.55,3.0,Color("#9b6932"))
	stroke(at+Vector2(-3.,-4.),at+Vector2(2.,-4.),Color("#fff1b7"))
	title_text(str(info.get("coins",0)),r.position.x+52.,r.position.y+19.,15,GOLD,false)


func field_hud(w:float,st:String) -> void:
	var hp:=clampi(int(info.get("hp",5)),0,5)
	var low:=hp<=1
	var r:=Rect2(25,18,217,68)
	plate(r,alpha(SHADOW,.90),alpha(VERMILION,.80) if low else alpha(BRONZE,.71),9.,.22)
	filigree(r.position+Vector2(-4,-4),.51,Vector2.ONE,.89)
	filigree(r.end+Vector2(4,4),.51,-Vector2.ONE,.78)
	if info.has("lives"):
		var tint:=Color("#ffb98d") if int(info.lives)<=1 else GOLD
		lantern(Vector2(44,39),.87,tint)
		title_text("×%d"%int(info.lives),44,69,15,tint,false,true)
	else:
		lantern(Vector2(44,48),.83,alpha(VERMILION,.91) if low else alpha(GOLD,.79))
	stroke(Vector2(62,28),Vector2(62,72),alpha(BRONZE,.55))
	letters("DARK RUINS",111,37,10,1.5,CREME)
	title_text("%02d / %02d" % [int(info.get("section",0))+1,int(info.get("sections_total",8))],211,37,11,PARCHMENT,false)
	vitality(Vector2(73,47),hp)
	title_text("%d / 5"%hp,204,58,15,Color("#ffc29f") if low else CREME,false)
	var frac:=clampf(float(info.get("progress",0.)),0.,1.)
	var o:=Vector2(73,72)
	stroke(o,o+Vector2(150,0),alpha(BRONZE,.39))
	stroke(o,o+Vector2(150.*frac,0),alpha(GOLD,.85),1.15)
	for i in 9:
		diamond(o+Vector2(float(i)*18.75,0),1.3,1.3,alpha(GOLD,.78 if float(i)/8.<=frac else .33))
	diamond(o+Vector2(150.*frac,0),2.45,2.65,GOLD)
	coin_badge()
	var pin:Vector2 = layout.centers(scheme,size).pause if touch else Vector2(w-44.5,40)
	var unit:float = layout.ratio(scheme,"pause") if touch else 1.
	var stop:=Rect2(pin-Vector2(20.5,18)*unit,Vector2(41,36)*unit)
	draw_touch_key("pause",pin,unit)
	if st=="play": buttons.append({"id":"pause","rect":stop})

func chapter(w:float) -> void:
	var a:=clampf(float(section.get("alpha",0.)),0.,1.)
	if a<=.01 or w<415.: return
	var cx:=w*.5
	var st:="ACT %02d" % (int(info.get("section",0))+1)
	compass(Vector2(cx-70.,45.),9.9,.80*a)
	letters(st,cx,48.,9,2.50,alpha(GOLD,a))
	title_text(str(section.get("title","")),cx,83.,25,alpha(CREME,a),true,true)
	scroll_rule(cx,93.,188.,a*.73)
	title_text(str(section.get("sub","")),cx,112.,12,alpha(PARCHMENT,a),false,true)

func guide_key(key:String) -> String:
	if not touch: return key
	match key:
		"A / D": return "方向"
		"K", "K / 空格": return "跳跃"
		"S / 下": return "下穿"
		"J": return "挥剑"
		"K / J": return "跳跃 / 挥剑"
		"E", "E / 交互": return "交互"
		"▼": return "下落"
	return key

func guide(w:float,h:float) -> void:
	var cx:=w*.5
	var note:=str(tutorial.get("text",""))
	var key:=guide_key(str(tutorial.get("key","")))
	var yy:=h-(157.0 if touch else 74.0)
	var fsize:=14
	if w<620.: fsize=13
	var fw:=font.get_string_size(note,HORIZONTAL_ALIGNMENT_LEFT,-1,fsize).x
	var has_key:=not key.is_empty()
	var width:=clampf(fw+82.,185.,maxf(185.,minf(w-64.,513.)))
	var parts:Array[String]=[""]
	var room:=width-48.
	for ch in note:
		var i:=parts.size()-1
		if font.get_string_size(parts[i]+ch,HORIZONTAL_ALIGNMENT_LEFT,-1,fsize).x>room: parts.append(ch)
		else: parts[i]+=ch
	var he:float=(48. if has_key else 32.)+float(parts.size()-1)*14.
	var r:=Rect2(cx-width*.5,yy-he*.5,width,he)
	plate(r,alpha(SHADOW,.76 if has_key else .67),alpha(BRONZE,.69),7.0,.16)
	lantern(Vector2(r.position.x+18.,r.get_center().y),.69,alpha(GOLD,.85))
	stroke(Vector2(r.position.x+32.,r.position.y+7.),Vector2(r.position.x+32.,r.end.y-7.),alpha(BRONZE,.48))
	var txtcx:=cx+16.
	if key=="✦":
		diamond(Vector2(txtcx,r.position.y+13.),4.6,4.6,alpha(GOLD,.94),false)
		diamond(Vector2(txtcx,r.position.y+13.),1.65,1.65,GOLD)
	elif has_key:
		letters(key,txtcx,r.position.y+16.,10,1.,GOLD)
	var base:=r.end.y-9.0
	for i in parts.size(): title_text(parts[i],txtcx,base-float(parts.size()-i-1)*14.0,fsize,CREME,false)
	diamond(Vector2(r.end.x-12.,r.get_center().y),2.,2.,alpha(GOLD_DUST,.74))

# Pause is a page stack above the same run, never a second title scene.
const PAUSE_CHAPTERS := ["薄明苔径","雾沉林","赤杉密林","折枝林","暴雨林","守望者"]
const PAUSE_PAGES := {
	"menu":["pause","pause_settings","pause_ask_exit"],
	"settings":["pause_scheme","touch_layout","pause_back"],
	"exit":["pause_back","pause_exit"],
}
var pause_page := "menu"
var pause_focus := -1
var pause_setting_error := false
var _pause_pointer := -1
var _pause_pressed := ""
var _pause_inside := false


func clear_pause_pointer() -> void:
	_pause_pointer=-1
	_pause_pressed=""
	_pause_inside=false
	queue_redraw()


func set_pause_page(value:String) -> void:
	if not PAUSE_PAGES.has(value): return
	pause_page=value
	pause_focus=-1
	pause_setting_error=false
	buttons.clear()
	clear_pause_pointer()


func _pause_caption(t:String, place:Vector2, width:float, s:int, col:Color) -> void:
	# Keep a translated name well inside its button, including at short aspect.
	while s>10 and font.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,s).x>width:
		s-=1
	ink_txt(t,place,s,col)


func _pause_row(r:Rect2, id:String, text:String, trail:String, kind:int, scale:float) -> void:
	var order:Array=PAUSE_PAGES[pause_page]
	var hovered:=not touch and r.has_point(get_local_mouse_position())
	var down:=_pause_pressed==id and _pause_inside
	var focused:=order.find(id)==pause_focus or hovered or down
	var tint:=Color("#a46455") if kind==2 else (GOLD if kind==1 else BRONZE)
	var base:=Color("#381e1e") if kind==2 else (Color("#263c39") if kind==1 else Color("#142c32"))
	if focused: base=base.lightened(.12 if down else .065)
	plate(r,base,alpha(CREME,.94) if focused else alpha(tint,.94 if kind==1 else .76),8.*scale,.38 if focused or kind==1 else .16)
	var x:=r.position.x
	var mid:=r.get_center().y
	diamond(Vector2(x+19.*scale,mid),3.4*scale,3.4*scale,alpha(tint,.94),kind==1)
	var trail_x:=r.end.x-21.*scale
	if not trail.is_empty():
		var ps:=maxi(11,roundi(13.*scale))
		var measured:=font.get_string_size(trail,HORIZONTAL_ALIGNMENT_LEFT,-1,ps).x
		ink_txt(trail,Vector2(trail_x-measured,mid+4.*scale),ps,alpha(PARCHMENT,.91))
		trail_x-=measured+12.*scale
	_pause_caption(text,Vector2(x+40.*scale,mid+6.*scale),trail_x-x-43.*scale,maxi(14,roundi(19.*scale)),CREME if kind!=2 or focused else Color("#ffd7cb"))
	buttons.append({"id":id,"rect":r})


func pause_sheet(w:float,h:float) -> void:
	draw_rect(Rect2(0,0,w,h),Color(.025,.056,.068,.48))
	draw_texture_rect(shading,Rect2(0,0,w,h),false)
	var sc:=clampf(minf((w-36.)/466.,(h-38.)/414.),.38,1.)
	var cx:=w*.5
	var panel:=Rect2(Vector2(cx-233.*sc,(h-414.*sc)*.5),Vector2(466,414)*sc)
	var top:=panel.position.y
	var x:=panel.position.x
	plate(panel.grow(4.*sc),Color(.016,.038,.043,.90),alpha(BRONZE,.33),16.*sc)
	plate(panel,Color("#10272c"),alpha(BRONZE,.85),13.*sc,.27)
	filigree(panel.position+Vector2(9,9)*sc,.56*sc,Vector2.ONE,.82)
	filigree(panel.end-Vector2(9,9)*sc,.56*sc,-Vector2.ONE,.73)
	compass(Vector2(panel.end.x-53.*sc,top+66.*sc),28.*sc,.27)
	seal(Vector2(x+53.*sc,top+63.*sc),.73*sc)
	letters("DARK RUINS",cx,top+35.*sc,maxi(9,roundi(11.*sc)),2.5*sc,GOLD,true)
	var heading:=str({"menu":"暂停","settings":"设置","exit":"返回标题"}[pause_page])
	title_text(heading,cx,top+84.*sc,maxi(20,roundi(36.*sc)),CREME,true)
	var stage:=clampi(int(info.get("level",1)),1,6)
	var caption:=("%02d  ·  %s"%[stage,PAUSE_CHAPTERS[stage-1]]) if pause_page=="menu" else ("触控与操作" if pause_page=="settings" else "将结束本次游玩")
	if pause_page=="menu" and info.has("lives"):caption+="   ·   剩余 %d 条命"%int(info.lives)
	title_text(caption,cx,top+112.*sc,maxi(10,roundi(14.*sc)),PARCHMENT,false)
	scroll_rule(cx,top+133.*sc,370.*sc,.64)
	var left:=x+45.*sc
	var width:=376.*sc
	if pause_page=="menu":
		_pause_row(Rect2(left,top+155.*sc,width,56.*sc),"pause","继续游戏","",1,sc)
		_pause_row(Rect2(left,top+224.*sc,width,56.*sc),"pause_settings","设置","触控",0,sc)
		stroke(Vector2(left,top+303.*sc),Vector2(left+width,top+303.*sc),alpha(BRONZE,.38))
		_pause_row(Rect2(left,top+321.*sc,width,52.*sc),"pause_ask_exit","返回标题","",2,sc)
	elif pause_page=="settings":
		_pause_row(Rect2(left,top+154.*sc,width,56.*sc),"pause_scheme","移动方式","摇杆" if scheme=="stick" else "方向键",1,sc)
		_pause_row(Rect2(left,top+224.*sc,width,56.*sc),"touch_layout","编辑触控键位","位置 / 大小",0,sc)
		if pause_setting_error:
			title_text("设置未保存，已保留原设置。",cx,top+306.*sc,maxi(10,roundi(13.*sc)),VERMILION,false)
		_pause_row(Rect2(left,top+321.*sc,width,52.*sc),"pause_back","返回暂停","",0,sc)
	else:
		title_text("未保存的进度不会保留。",cx,top+182.*sc,maxi(12,roundi(18.*sc)),CREME,false)
		title_text("已记录的进度不受影响。",cx,top+215.*sc,maxi(10,roundi(14.*sc)),PARCHMENT,false)
		_pause_row(Rect2(left,top+242.*sc,width,56.*sc),"pause_back","取消","",1,sc)
		_pause_row(Rect2(left,top+321.*sc,width,52.*sc),"pause_exit","确认返回标题","",2,sc)
	if not touch:
		title_text("↑ / ↓  选择     Enter  确定     Esc  返回",cx,top+395.*sc,maxi(9,roundi(12.*sc)),alpha(PARCHMENT,.84),false)
	else:
		diamond(Vector2(cx,top+392.*sc),3.*sc,2.*sc,alpha(BRONZE,.72))


func _pause_button_at(at:Vector2) -> String:
	if current_visual_state!="pause":return ""
	for b in buttons:
		if b.id in PAUSE_PAGES[pause_page] and b.rect.has_point(at):return b.id
	return ""


func _pause_point(index:int, at:Vector2, pressed:bool, canceled:bool) -> void:
	if index==_pause_pointer:
		var choice:=_pause_pressed
		clear_pause_pointer()
		if not pressed and not canceled and _pause_button_at(at)==choice:
			command.emit(choice)
	elif pressed and not canceled and _pause_pointer==-1:
		var choice:=_pause_button_at(at)
		if not choice.is_empty():
			_pause_pointer=index
			_pause_pressed=choice
			_pause_inside=true
			pause_focus=-1
			queue_redraw()


func pause_input(event:InputEvent) -> void:
	var order:Array=PAUSE_PAGES[pause_page]
	var move:=0
	var accept:=false
	var back:=false
	if event is InputEventKey and event.pressed and not event.echo:
		var k:Key=event.physical_keycode if event.physical_keycode!=0 else event.keycode
		move=-1 if k==KEY_UP else (1 if k==KEY_DOWN else 0)
		accept=k in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_E]
		back=k==KEY_ESCAPE
	elif event is InputEventJoypadButton and event.pressed:
		move=-1 if event.is_action_pressed("ui_up") else (1 if event.is_action_pressed("ui_down") else 0)
		accept=event.is_action_pressed("ui_accept")
		back=event.is_action_pressed("ui_cancel") or event.button_index==JOY_BUTTON_START
	elif event is InputEventScreenTouch:
		touch=true
		_pause_point(event.index,event.position,event.pressed,event.canceled)
	elif event is InputEventMouseButton and not OS.has_feature("mobile") and event.button_index==MOUSE_BUTTON_LEFT:
		_pause_point(-2,event.position,event.pressed,false)
	elif (event is InputEventScreenDrag and event.index==_pause_pointer) or (event is InputEventMouseMotion and _pause_pointer==-2):
		_pause_inside=not _pause_pressed.is_empty() and _pause_button_at(event.position)==_pause_pressed
		queue_redraw()
	if back:
		command.emit("pause_back")
	elif move!=0:
		clear_pause_pointer()
		pause_focus=posmod(pause_focus+move,order.size()) if pause_focus>=0 else (0 if move>0 else order.size()-1)
		queue_redraw()
	elif accept:
		clear_pause_pointer()
		command.emit(order[maxi(0,pause_focus)])


func menu_sheet(w:float,h:float,st:String) -> void:
	draw_texture_rect(shading,Rect2(0,0,w,h),false)
	var cx:=w*.5
	var yy:=h*.415
	var radius:=minf(135.,h*.26)
	compass(Vector2(cx,yy+18.),radius,.18)
	for sign_value in [-1.,1.]:
		filigree(Vector2(cx+sign_value*minf(241.,w*.43),yy-102.),.80,Vector2(-sign_value,1.),.70)
		filigree(Vector2(cx+sign_value*minf(241.,w*.43),yy+181.),.80,Vector2(-sign_value,-1.),.70)
	seal(Vector2(cx,yy-93.),.83)
	var chapter:=clampi(int(info.get("level",1)),1,6)
	var leave_game:=embedded and int(info.get("selected_chapter",0))==0
	var chapter_label:=("ACT %02d"%chapter) if st=="won" else "DAWNFALL"
	letters(chapter_label,cx,yy-57.,10,2.85,GOLD)
	var label:String=(["遗迹门已开启","遗迹深处","赤杉密林","折枝林","暴雨林","守望塔顶"][chapter-1] if st=="won" else "晨光尚未熄灭")
	var exhausted:=st=="dead" and int(info.get("lives",-1))==0
	if exhausted:label="灯火已尽"
	title_text(label,cx,yy,clampi(int(w*.063),34,45),CREME,true,true)
	scroll_rule(cx,yy+14.,minf(307.,w*.61))
	if bool(info.get("win_save_pending",false)):
		title_text("保存失败，请重试",cx,yy+46.,15,PARCHMENT,false,true)
		action("重新保存","retry_save",Rect2(cx-108.,yy+67.,216.,48.),true)
		return
	if st=="dead":
		var tip:="重新开始试炼"
		if exhausted:tip="本关生命已耗尽，须从关卡起点重来"
		elif info.has("lives"):
			var where:="最近的石灯" if info.get("has_lamp",false) else "关卡起点"
			tip="在%s起身   ·   剩余 %d 条命"%[where,int(info.lives)]
		title_text(tip,cx,yy+44.,14,PARCHMENT,false,true)
		action("重试本关" if exhausted else "重新起身","retry",Rect2(cx-108.,yy+60.,216.,44.),true)
		action("返回电脑" if leave_game else "返回标题","room" if leave_game else "title",Rect2(cx-108.,yy+116.,216.,37.))
	elif st=="won":
		var sec:=int(float(info.get("elapsed",0))/60.)
		title_text(["第一章完成","第二章完成","第三章完成","第四章完成","第五章完成","第六章完成"][chapter-1]+"   /   %d:%02d" % [floori(float(sec)/60.),sec%60],cx,yy+46.,15,PARCHMENT,false,true)
		if int(info.get("selected_chapter",0))!=0:
			action("返回标题","title",Rect2(cx-108.,yy+67.,216.,48.),true)
		else:
			action("关掉游戏" if story_exit_only else "返回房间","room",Rect2(cx-108.,yy+67.,216.,48.),true)

func portrait_bounds(person:Texture2D, area:Rect2, w:float, h:float, on_right:bool)->Rect2:
	var natural:=person.get_size()
	# Keep the two-line folio's stage stable when short options stack over
	# the lower silhouettes. The panel and its actual hit targets never move
	# for the portraits. A tall wrapped line may require raising/shrinking.
	var dock:=area.end.y-(163. if area.size.x<470. else 173.)
	var max_h:=maxf(1.,(area.position.y-28.)/.43)
	var portrait_h:=minf(minf(h*.56,318.),max_h)
	var portrait_w:=minf(portrait_h*natural.aspect(),maxf(65.,width_for_portrait(area,w)))
	portrait_h=portrait_w/natural.aspect()
	var desired_x:=area.end.x-18.-portrait_w if on_right else area.position.x+18.
	var x:=clampf(desired_x,14.,maxf(14.,w-portrait_w-14.))
	# Both chins end within the upper 43%; leave room for the speaker tab.
	var reserve:=clampf(.57*portrait_h-38.,0.,120.)
	var top_limit:=minf(dock-reserve,area.position.y)-20.-portrait_h*.43
	var y:=maxf(8.,minf(dock+28.-portrait_h,top_limit))
	return Rect2(x,y,portrait_w,portrait_h)


func width_for_portrait(area:Rect2,w:float)->float:
	return minf(w*.32, (area.size.x-45.)*.45)


func protagonist_expression() -> Texture2D:
	var image := dialogue_portraits_store.for_hero(str(dialogue_line.get("hero_expression","neutral")))
	drawn_hero_expression = dialogue_portraits_store.resolved_id
	return image


func _step_portrait_focus(dt:float)->void:
	if dialogue_folio.page<0 or not dialogue_line.get("with_mage",false):
		_hero_focus=-1.
		return
	var target:=0. if dialogue_line.get("speaker","")=="魔法师" else 1.
	if _hero_focus<0.:
		_hero_focus=target
	elif dialogue_focused and info.get("active",true) and not dialogue_folio.viewing_history:
		_hero_focus=move_toward(_hero_focus,target,minf(dt,1./30.)/PORTRAIT_FOCUS_TIME)


func dialogue_portraits(area:Rect2, w:float, h:float)->void:
	var speaker:=str(dialogue_line.get("speaker",""))
	var with_mage:=bool(dialogue_line.get("with_mage",false))
	# Modulate a single texture per actor. Do not blend two sets of eyes.
	var focus:=smoothstep(0.,1.,_hero_focus) if _hero_focus>=0. else (0. if speaker=="魔法师" else 1.)
	# The box overlaps only lower torsos; neither drawing creates a hit area.
	var hero_art := protagonist_expression()
	if hero_art!=null:
		dialogue_hero_bounds=portrait_bounds(hero_art,area,w,h,false)
		draw_texture_rect(hero_art,dialogue_hero_bounds,false,PORTRAIT_LISTEN.lerp(Color.WHITE,focus) if with_mage else Color.WHITE)
	if with_mage:
		if dialogue_mage==null and ResourceLoader.exists(DIALOGUE_MAGE_PATH):
			dialogue_mage=load(DIALOGUE_MAGE_PATH) as Texture2D
		if dialogue_mage!=null:
			dialogue_mage_bounds=portrait_bounds(dialogue_mage,area,w,h,true)
			draw_texture_rect(dialogue_mage,dialogue_mage_bounds,false,Color.WHITE.lerp(PORTRAIT_LISTEN,focus))


func dialogue_sheet(w:float,h:float)->void:
	# Same ink plate, brass trim and type as the tutorial. A separate speaker
	# row and a reply affordance support longer story copy on a phone.
	var width:=minf(w-40.,685.)
	var fs:=15 if w>=620. else 13
	var words:=str(dialogue_line.get("text",""))
	var lines:Array[String]=[""]
	for ch in words:
		var i:=lines.size()-1
		if font.get_string_size(lines[i]+ch,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>width-61.:
			lines.append(ch)
		else:lines[i]+=ch
	var height:float=112.+float(maxi(0,lines.size()-1))*22.
	var area:=Rect2((w-width)*.5,h-height-29.,width,height)
	plate(area,alpha(SHADOW,.88),alpha(BRONZE,.83),8.,.17)
	lantern(area.position+Vector2(22.,26.),.75,alpha(GOLD,.84))
	stroke(area.position+Vector2(39.,10.),area.position+Vector2(39.,44.),alpha(BRONZE,.49))
	ink_txt(str(dialogue_line.get("speaker","")),area.position+Vector2(51.,31.),15,GOLD,true,true)
	stroke(area.position+Vector2(51.,39.),Vector2(area.end.x-16.,area.position.y+39.),alpha(BRONZE,.39))
	for i in range(lines.size()):
		ink_txt(lines[i],area.position+Vector2(26.,63.+i*22.),fs,CREME,false,true)
	var caption:=str(dialogue_line.get("next","继续"))
	var bw:=minf(width-30.,maxf(111.,font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+40.))
	action(caption,"say",Rect2(area.end.x-bw-15.,area.end.y-38.,bw,31.),true)
	if not touch and width>340.:
		ink_txt("E / 回车",Vector2(area.position.x+25.,area.end.y-16.),11,alpha(PARCHMENT,.70),false,true)


func magic_icon(key:String,o:Vector2,side:float)->void:
	if not magic_icons.has(key):magic_icons[key]=Icons.texture(key)
	if magic_icons[key]!=null:
		draw_texture_rect(magic_icons[key],Rect2(o-Vector2.ONE*side*.5,Vector2.ONE*side),false)


func magic_sheet(w:float,h:float)->void:
	var cx:=w*.5
	var cy:=h*.5
	draw_texture_rect(shading,Rect2(0,0,w,h),false)
	var sheet:=Rect2(cx-319.,cy-196.,638.,392.)
	plate(sheet,alpha(SHADOW,.92),alpha(BRONZE,.83),17.,.32)
	filigree(sheet.position-Vector2(5,5),.92,Vector2.ONE)
	filigree(sheet.end+Vector2(5,5),.92,-Vector2.ONE)
	letters("V    /    暴雨林" if int(info.get("level",3))==5 else ("IV    /    折枝林" if int(info.get("level",3))==4 else "III    /    赤杉密林"),cx,cy-162.,13,2.,GOLD)
	letters("选择你的魔法",cx,cy-120.,28,4.,CREME,true)
	scroll_rule(cx,cy-101.,481.)
	for i in magic_offers.size():
		var x:=cx+(i-1)*180.
		var r:=Rect2(x-81.,cy-80.,162.,129.)
		var key:String=magic_offers[i]
		var chosen:=i==magic_preview
		var hot:=not touch and r.has_point(get_local_mouse_position())
		plate(r,Color("#204749") if chosen else alpha(DARK,.81),GOLD if chosen or hot else alpha(BRONZE,.53),10.,.55 if chosen else .13)
		if not touch:ink_txt(str(i+1),r.position+Vector2(14.,23.),13,GOLD if chosen else BRONZE)
		draw_circle(Vector2(x,cy-34.),33.,alpha(SHADOW,.77))
		draw_arc(Vector2(x,cy-34.),33.,0.,TAU,52,alpha(GOLD,.75 if chosen else .32),1.,false)
		magic_icon(key,Vector2(x,cy-34.),48.)
		title_text(Gifts.NAMES[key],x,cy+31.,20,GOLD if chosen else CREME)
		if chosen:diamond(Vector2(x,r.end.y),7.,4.5,GOLD)
		buttons.append({"id":"magic_"+str(i),"rect":r})
	if int(info.get("selected_chapter",0))!=0:
		action("返回标题","title",Rect2(cx-282.,cy+127.,146.,44.))
	var confirm:=Rect2(cx-109.,cy+126.,218.,47.)
	if magic_preview<0:
		title_text("点选一项魔法查看效果" if touch else "按 1 / 2 / 3 查看效果，再按回车确认",cx,cy+94.,17,PARCHMENT,false)
		plate(confirm,alpha(DARK,.43),alpha(BRONZE,.31))
		title_text("确认选择",cx,cy+155.,17,alpha(PARCHMENT,.48))
		return
	var desc:Array=Gifts.DESC[magic_offers[magic_preview]]
	title_text(desc[0],cx,cy+81.,17,CREME,false)
	title_text(desc[1],cx,cy+107.,15,PARCHMENT,false)
	action("确认选择","magic_confirm",confirm,true)


# Six simulation ticks are one tenth of a second. Round at the point of
# display, before the format string can choose half-even or float truncation.
static func display_seconds(ticks: int) -> float:
	return roundf(ticks / 6.0) * 0.1


func _stock_status() -> String:
	# Keep the campaign's translated status text, stock and state priorities.
	# Only replace the numeric run in a timed status, not its saved template.
	var text := magic.status()
	if magic.aiming or not magic.mark.is_empty() or magic.rage > 0:
		return text
	var ticks := int(magic.cooldowns.get(magic.equipped, 0))
	if ticks <= 0 and magic.equipped == "roll" and magic.charges.roll < 2:
		ticks = int(magic.cooldowns.get("roll_refill", 0))
	if ticks > 0:
		text = text.replace("%.1f" % (ticks / 60.0), "%.1f" % display_seconds(ticks))
	return text


func rage_timers() -> Array[String]:
	var duration := maxi(0,int(magic.rage))
	var cooldown := maxi(0,int(magic.cooldowns.get("rage",0)))
	return [
		"持续 %.1f 秒" % display_seconds(duration) if duration>0 else "持续 未生效",
		"冷却 %.1f 秒" % display_seconds(cooldown) if cooldown>0 else "冷却 就绪"
	]


func crossbow_timers() -> Array[String]:
	var rounds := maxi(0,int(magic.charges.get("crossbow",0)))
	var remaining := int(magic.cooldowns.get("crossbow",0))
	var phase := "就绪" if rounds>0 else "弹药已用完"
	if magic.aiming:
		phase="瞄准中"
	elif magic.reload>0:
		phase="装填 %.1f 秒" % display_seconds(magic.reload)
	elif remaining>0:
		phase="取消冷却 %.1f 秒" % display_seconds(remaining)
	return ["弩箭 %d / 3"%rounds,phase]


func shield_status() -> void:
	var left := magic.shield_ticks_left()
	var cooldown := maxi(0, int(magic.cooldowns.get("shield",0)))
	var light := magic.shield_warning()
	var edge := alpha(BRONZE,.55).lerp(GOLD,light)
	# The coin counter occupies x25..103. Keep the skill and its cooldown in
	# one stable row next to it; the second row only exists while guarding.
	plate(Rect2(108,91,192,58 if left>0 else 39),alpha(SHADOW,.87),edge,7.)
	magic_icon("shield", Vector2(129,110),26.)
	if light > 0.0:
		draw_arc(Vector2(129,110),15.,0.,TAU,36,alpha(GOLD,light),1.5,false)
	ink_txt(("" if touch else "F  ")+str(Gifts.NAMES.shield),Vector2(150.,116.),15,CREME)
	var label := "冷却 %.1f 秒" % display_seconds(cooldown) if cooldown>0 else "冷却 就绪"
	ink_txt(label, Vector2(211.,116.),13,PARCHMENT if cooldown>0 else GOLD)
	if left<=0: return
	ink_txt("持续 %.1f 秒" % display_seconds(left),Vector2(122.,140.),14,CREME)
	var start := Vector2(206.,135.)
	var end := start+Vector2.RIGHT*80.
	var head := start.lerp(end,clampf(float(left)/Gifts.SHIELD_MAX_TICKS,0.,1.))
	var tint := GOLD.lerp(VERMILION,light)
	stroke(start,end,alpha(BRONZE,.45),2.)
	stroke(start,head,tint,2.)
	diamond(head,2.8,3.6,tint)


func magic_status()->void:
	if magic.equipped=="shield":
		shield_status()
		return
	if magic.equipped=="rage":
		plate(Rect2(25,91,268,60),alpha(SHADOW,.87),alpha(BRONZE,.55),7.)
		magic_icon(magic.equipped,Vector2(46,110),26.)
		ink_txt(("" if touch else "F  ")+str(Gifts.NAMES[magic.equipped]),Vector2(67.,116.),15,CREME)
		if magic.rage>0:ink_txt("护盾 %d"%int(magic.ward),Vector2(209.,116.),13,GOLD)
		stroke(Vector2(39,121),Vector2(278,121),alpha(BRONZE,.44))
		var labels:=rage_timers()
		ink_txt(labels[0],Vector2(41,140),13,GOLD)
		ink_txt(labels[1],Vector2(165,140),13,CREME)
		return
	if magic.equipped=="crossbow":
		var labels:=crossbow_timers()
		plate(Rect2(25,91,268,39),alpha(SHADOW,.87),alpha(BRONZE,.55),7.)
		magic_icon(magic.equipped,Vector2(46,110),26.)
		ink_txt(("" if touch else "F  ")+labels[0],Vector2(67.,116.),15,CREME)
		ink_txt(labels[1],Vector2(164.,116.),13,GOLD)
		if magic.aiming and not touch:ink_txt("WASD 瞄准    F 发射    Q 取消",Vector2(28,151),14,CREME,false,true)
		return
	if magic.equipped=="rewind":
		plate(Rect2(25,91,268,39),alpha(SHADOW,.87),alpha(BRONZE,.55),7.)
		magic_icon(magic.equipped,Vector2(46,110),26.)
		ink_txt(("" if touch else "F  ")+"存档点",Vector2(67.,116.),15,CREME)
		var state:="可记录" if int(magic.charges.rewind)>0 else "次数用完"
		if not magic.mark.is_empty():state="待读取 %.1f 秒"%display_seconds(int(magic.mark.ttl))
		ink_txt("%d / 2 · %s"%[int(magic.charges.rewind),state],Vector2(142.,116.),13,GOLD)
		return
	plate(Rect2(25,91,217,39),alpha(SHADOW,.84),alpha(BRONZE,.55),7.)
	magic_icon(magic.equipped,Vector2(46,110),26.)
	ink_txt(("" if touch else "F  ")+str(Gifts.NAMES[magic.equipped]),Vector2(67.,116.),15,CREME)
	title_text(_stock_status(),194.,116.,13,GOLD,false)
	if magic.aiming and not touch:ink_txt("WASD 瞄准    F 发射    Q 取消",Vector2(28,151),14,CREME,false,true)


func _draw() -> void:
	dialogue_hero_bounds=Rect2()
	dialogue_mage_bounds=Rect2()
	if info.is_empty(): return
	var w:=size.x
	var h:=size.y
	var st:=str(info.get("state","title"))
	buttons=[]
	current_visual_state=st
	if st=="magic_select":
		magic_sheet(w,h)
		return
	if not dialogue_line.is_empty():
		current_visual_state="dialogue"
		if dialogue_folio.page>=0:dialogue_folio.paint(self,w,h)
		else:dialogue_sheet(w,h)
		return
	if st=="story_hold":return
	if st=="title":
		if layout.editing:layout.paint(self,size)
		else:
			folio.paint(self,w,h)
			if folio.chapters_open and int(info.get("resume_level",1))>=6:
				action("06  守望者","replay_6",Rect2(w*.5-99.,h*.87,198.,38.),false)
		return
	if st=="pause":
		if layout.editing:layout.paint(self,size)
		else:pause_sheet(w,h)
		return
	if st=="play":
		field_hud(w,st)
		if magic!=null:magic_status()
		if not section.is_empty(): chapter(w)
		if not tutorial.is_empty(): guide(w,h)
		if info.has("boss"): watcher_bar(w,h,info.boss)
		if touch:
			control_sheet()
		elif int(info.get("level",1))==1:
			stroke(Vector2(27,h-39),Vector2(277,h-39),alpha(BRONZE,.51))
			ink_txt("A/D 移动    K/空格 跳跃    J 攻击    S 下穿    E 交互",Vector2(27,h-19),11,alpha(CREME,.85),false,true)
	else: menu_sheet(w,h,st)

func tap_ui(pos:Vector2) -> bool:
	# Paused menu actions belong to the press-and-release router, not gameplay.
	if (current_visual_state=="pause" and not layout.editing) or current_visual_state!=str(info.get("state","")): return false
	for b in buttons:
		if b.rect.has_point(pos):
			command.emit(b.id)
			return true
	return false

func clear_touches() -> void:
	clear_pause_pointer()
	layout.cancel_drag()
	magic_tap=false
	thumb={}; touch_axis=0.0; hold=false; down_hold=false
	jump_tap=false; attack_tap=false; drop_tap=false; enter_tap=false

func press(idx:int,pos:Vector2) -> void:
	if tap_ui(pos): return
	if info.get("state","")!="play" or current_visual_state=="pause":return
	controls()
	var hit:=layout.hit_id(scheme,slots,pos)
	# The first thumb owns its key until it lifts, including on the sticks.
	if hit.is_empty() or thumb.has(hit):return
	thumb[hit]={"idx":idx,"pos":pos}
	if hit=="magic":magic_tap=true
	if hit=="jump": jump_tap=true
	if hit=="attack": attack_tap=true
	if hit=="interact": enter_tap=true
	if hit=="down": drop_tap=true
	poll_thumb()

func poll_thumb() -> void:
	touch_axis=float(thumb.has("right"))-float(thumb.has("left"))
	hold=thumb.has("jump")
	var was_down:=down_hold
	down_hold=thumb.has("down")
	if thumb.has("stick") and slots.has("stick"):
		var v:Vector2=(thumb.stick.pos-slots.stick)/layout.ratio(scheme,"stick")
		touch_axis=clampf(v.x/39.0,-1,1) if absf(v.x)>7 else 0.0
		down_hold=down_hold or v.y>=20.0 # The down glyph is centered at +22.
	if down_hold and not was_down: drop_tap=true

func release(idx:int,canceled:=false) -> void:
	for k in thumb.keys():
		if thumb[k].idx!=idx:continue
		thumb.erase(k)
		# A normal sub-frame tap is intentional. Android CANCEL is not.
		if canceled:
			match k:
				"attack":attack_tap=false
				"jump":jump_tap=false
				"magic":magic_tap=false
				"interact":enter_tap=false
				"down","stick":
					if not thumb.has("down"):drop_tap=false
	poll_thumb()

func drag(idx:int,pos:Vector2) -> void:
	for k in thumb.keys():
		if thumb[k].idx!=idx: continue
		if k in ["stick","aim"]:
			thumb[k].pos=pos
		elif k in ["left","right"]:
			var other:="right" if k=="left" else "left"
			if slots.has(other) and layout.hit_id(scheme,slots,pos)==other:
				thumb.erase(k)
				if not thumb.has(other):thumb[other]={"idx":idx,"pos":pos}
		break
	poll_thumb()

func _notification(what:int)->void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:
		dialogue_focused=false
		clear_pause_pointer()
	if what==NOTIFICATION_RESIZED and _pause_pointer!=-1:clear_pause_pointer()
	if what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_APPLICATION_RESUMED]:dialogue_focused=true

func _input(event:InputEvent) -> void:
	if not info.get("active",true):return
	if is_instance_valid(practice_console):
		if practice_console.shown():
			if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
				practice_console.close_panel()
				get_viewport().set_input_as_handled()
			return
		if practice_console.title_input(event,self):
			get_viewport().set_input_as_handled()
			return
		if practice_console.can_open() and event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_F8 and dialogue_line.is_empty():
			practice_console.show_panel()
			get_viewport().set_input_as_handled()
			return
		if practice_console.menu_button.visible and practice_console.can_open() and event is InputEventScreenTouch and event.pressed and practice_console.menu_button.get_global_rect().has_point(event.position):
			if event.pressed and not event.canceled:practice_console.show_panel()
			get_viewport().set_input_as_handled()
			return
	if layout.editing:
		if info.get("state","")=="pause" and event is InputEventKey and event.pressed and not event.echo and (event.keycode==KEY_ESCAPE or event.physical_keycode==KEY_ESCAPE):
			command.emit("pause_back")
		else:layout.handle(self,event)
		get_viewport().set_input_as_handled()
		return
	if info.get("state","")=="pause" and dialogue_line.is_empty():
		pause_input(event)
		get_viewport().set_input_as_handled()
		return
	if current_visual_state=="title" and info.get("state","")=="title" and folio.navigate(event,self):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch:
		touch=true
		if event.pressed and not event.canceled: press(event.index,event.position)
		else: release(event.index,event.canceled)
	elif event is InputEventScreenDrag:
		drag(event.index,event.position)
	elif event is InputEventMouseButton and not OS.has_feature("mobile") and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed: tap_ui(event.position)



func watcher_bar(w:float,h:float,b:Dictionary)->void:
	if b.phase=="fallen" and b.feedback=="":return
	var ww:=minf(w*.60,345.)
	var pos:=Vector2((w-ww)*.5,h*.867)
	plate(Rect2(pos-Vector2(10,24),Vector2(ww+20.,38.)),Color(0.08,.08,.1,.91),Color("#9b8062"),7.,.40)
	const NAME:="守门狱卒 · 铁誓"
	title_text(NAME,w*.5,pos.y-6.,16,CREME,true,true)
	draw_rect(Rect2(pos,Vector2(ww,5.)),Color("#322b31"))
	draw_rect(Rect2(pos,Vector2(ww*clampf(float(b.hp)/float(b.max),0.,1.),5.)),Color("#bd6a62"))
	var blood:=int(b.get("blood",0))
	if blood>0:
		draw_rect(Rect2(pos+Vector2(0.,6.),Vector2(ww*clampf(blood/600.,0.,1.),1.5)),Color("#f17463"))
		var remaining:="血怒 %.1fs"%display_seconds(blood)
		# Keep the name centred; on narrow views the red strip alone carries the timer.
		var timer_w:=font.get_string_size(remaining,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x
		var title_w:=serif.get_string_size(NAME,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
		if ww>=title_w+2.*(timer_w+8.):
			ink_txt(remaining,Vector2(pos.x+ww-timer_w,pos.y-6.),12,Color("#ff9585"),false,true)

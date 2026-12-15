extends RefCounted
## One atlas; all pose coordinates below refer to the original 1254² plate.
## Every cel has a separate foot registration point, without stretching the shell.
const SOURCE:="res://minigames/dark_ruins/art/painted/ruin_archer.res"
const PX:=.114
const FACTOR:=2.0/3.0
# Indexed by walk A–D, rest, listen, reach, set, raise, draw, hold, release,
# lower, flinch, kneel and collapse. Margins avoid both adjacent cells and bleed.
const RECTS:=[
	Rect2(34,2,255,305),Rect2(374,2,230,305),Rect2(663,5,256,302),Rect2(1005,6,223,301),
	Rect2(61,318,228,303),Rect2(377,314,225,307),Rect2(670,318,243,303),Rect2(997,322,232,299),
	Rect2(71,627,201,307),Rect2(361,624,219,310),Rect2(656,621,246,313),Rect2(950,621,250,313),
	Rect2(45,944,228,304),Rect2(337,945,229,303),Rect2(620,1019,269,227),Rect2(894,1114,359,132)]
const ROOT:=[
	Vector2(130,305),Vector2(442,304),Vector2(754,304),Vector2(1068,304),
	Vector2(126,618),Vector2(443,618),Vector2(756,618),Vector2(1065,618),
	Vector2(136,931),Vector2(445,931),Vector2(750,931),Vector2(1049,931),
	Vector2(125,1245),Vector2(437,1245),Vector2(739,1242),Vector2(1060,1243)]
const SPRING:=[.992,1.0,.998,1.0]
const QUIVER:=[
	"                            ..       ",
	" .::::.                   .:+:.      ",
	"  :#++::.                .:+##+:.    ",
	"   :#=++:::::::::::::::::+#**###+:.  ",
	".:::*#**================*****#***##+:",
	"  .:+===----------------:+#++###+:.  ",
	"  :#+==:.                .:+##+:.    ",
	" .====.                   .:+:.      ",
	"                            ..       "]
const COLORS:={" ":Color.TRANSPARENT,".":Color("#46282ea8"), ":":Color("#351a23"),
	"-":Color("#933f27"),"=":Color("#fbc072"),"+":Color("#d58143"),"#":Color("#ffc776"),"*":Color("#fff4bc")}
var frames:Array[AtlasTexture]=[]
var pivots:Array[Vector2]=[]
var blink:Texture2D
var feather:Texture2D
var darts:Array[Sprite3D]=[]
var attempted:=false

func _prepare(host)->void:
	if attempted:return
	attempted=true
	var src:=ResourceLoader.load(SOURCE) as Texture2D
	if src==null or src.get_size()!=Vector2(836,836):
		push_warning("Missing sentry atlas")
		return
	for i in RECTS.size():
		var cell:=AtlasTexture.new()
		cell.atlas=src
		var top:Vector2=(RECTS[i].position*FACTOR).floor()
		var end:Vector2=(RECTS[i].end*FACTOR).ceil()
		cell.region=Rect2(top,end-top)
		cell.filter_clip=true
		frames.append(cell)
		pivots.append((ROOT[i]*FACTOR-top)/cell.region.size)
	blink=host.bright_flash(frames[13])

# The turning glance, preparatory reach, feather, full draw and exposed
# recovery are visible stages, not simple body flashing or rotation in place.
static func cel(m:Dictionary)->int:
	var age:=int(m.get("age",0))
	if m.hp<=0.0:
		var fallen:=int(m.get("death_age",0))
		return 13 if fallen<5 else (14 if fallen<15 else 15)
	match m.get("mode","patrol"):
		"windup":
			if age<6:return 5
			if age<15:return 6
			if age<22:return 7
			if age<30:return 8
			if age<38:return 9
			return 10
		"arch_loose":return 11
		"recover":return 12 if age<13 else 4
		"stagger":return 13
		"arch_idle":return 5 if age<12 else 4
	if absf(float(m.get("vx",0.0)))>.03:
		return posmod(floori(float(m.get("arch_gait",0.0))/4.3),4)
	return 4

func paint(host,e:Sprite3D,cue:Sprite3D,m:Dictionary,at:Vector2)->void:
	_prepare(host)
	cue.hide()
	if frames.is_empty():
		e.hide()
		return
	var k:=cel(m)
	var who:=1 if m.face>=0 else -1
	var white:bool=m.hp>0. and m.mode=="stagger" and m.flash>3
	var tex:Texture2D=blink if white else frames[k]
	var pin:=pivots[k]
	if e.texture!=tex:host.applied(e,tex,pin,frames[k].region.size.y*PX/FACTOR,1.)
	e.show()
	e.modulate=Color(1.40,1.32,1.14) if white else Color.WHITE
	if m.hp<=0.:e.modulate.a=1.-smoothstep(19.,32.,float(m.get("death_age",0)))
	elif m.mode=="windup":e.modulate=Color.WHITE.lerp(Color(1.19,1.08,.91),smoothstep(22.,44.,float(m.age)))
	elif m.mode=="recover" and m.get("exposed",false):e.modulate=Color(1.10,1.03,.89)
	var breath:=1.
	if k<4:breath=SPRING[k]
	elif k==4 or k==5:breath+=.006*sin(.115*float(m.phase))
	e.scale=Vector3(1.,breath,1.)
	host.place(e,at,.02,who,pin)
	if m.hp>0. and m.mode=="windup" and m.age>=15:
		cue.texture=host.omen
		cue.pixel_size=host.UNIT*.155
		cue.offset=Vector2.ZERO
		var tense:=smoothstep(26.,38.,float(m.age))
		cue.modulate=Color(1.,.89-.26*tense,.62-.28*tense,.72+.24*tense)
		cue.scale=Vector3.ONE*(.78+.26*tense)
		host.place(cue,at+Vector2(0.,-40.5),.052,1,Vector2(.5,.5))
		cue.show()

# Hand-pixeled amber fletching, contrasting underside and dark outline.
# The drawing's foremost pixel rather than its centre tracks the sweep.
func _quill()->Texture2D:
	var im:=Image.create(37,9,false,Image.FORMAT_RGBA8)
	for y in QUIVER.size():
		var row:String=QUIVER[y]
		for x in mini(37,row.length()):im.set_pixel(x,y,COLORS[row[x]])
	return ImageTexture.create_from_image(im)

func paint_shots(host,shots:Array,lane:int,player_x:float)->void:
	var used:=0
	for b:Dictionary in shots:
		if b.lane!=lane or absf(b.at.x-player_x)>245.:continue
		if used==darts.size():
			var s:Sprite3D=host.sprite("SunkenQuill_%d"%used,4)
			if feather==null:feather=_quill()
			s.texture=feather
			s.billboard=BaseMaterial3D.BILLBOARD_DISABLED
			s.offset=Vector2(-18.,0.)
			s.pixel_size=host.UNIT*.42
			darts.append(s)
		var d:=darts[used]
		var norm:=Vector3(0.,1.85,12.).normalized()
		var side:=Vector3(b.d.x,-b.d.y,b.d.y*1.85/12.).normalized()
		d.basis=Basis(side,norm.cross(side),norm)
		d.position=Vector3(b.at.x*host.UNIT,-b.at.y*host.UNIT,.057)
		d.show()
		used+=1
	for i in range(used,darts.size()):darts[i].hide()

func reset()->void:
	for d in darts:
		if is_instance_valid(d):d.hide()

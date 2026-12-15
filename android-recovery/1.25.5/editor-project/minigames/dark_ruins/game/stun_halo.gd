extends Node3D
# Truth is owned by iron_oath / run.step_enemy, not by the white flinch cel.
const PURSUER=preload("res://minigames/dark_ruins/game/blade_pursuer.gd")
const BAT=preload("res://minigames/dark_ruins/game/storm_bat.gd")
const GUARD=preload("res://minigames/dark_ruins/game/ruin_poise.gd")
const UNIT:=.035
const CELL:=Vector2i(80,36)
const FRAMES:=32
const RADII:=Vector2(30.,8.)
const RIM:=Color("#633713")
const GOLD:=Color("#ffce22")
const LIGHT:=Color("#fff799")
var _atlas:ImageTexture
var _pool:Array[Sprite3D]=[]
var _used:=0

func _ready()->void:
	# One small local atlas. No extra shader, art download or per-tick texture uploads.
	var tile:=Image.create(CELL.x,CELL.y,false,Image.FORMAT_RGBA8)
	var center:=Vector2(CELL)*.5
	for y in CELL.y:
		for x in CELL.x:
			var p:=(Vector2(x,y)-center)/RADII
			var d:=absf(p.length_squared()-1.)/maxf(.01,2.*(p/RADII).length())
			if d<2.9:tile.set_pixel(x,y,(GOLD if p.y>=0. else Color("#d78d1a")) if d<1.65 else RIM)
	var sheet:=Image.create(CELL.x*8,CELL.y*4,false,Image.FORMAT_RGBA8)
	for frame in FRAMES:
		var origin:=Vector2i(frame%8,frame>>3)*CELL
		sheet.blit_rect(tile,Rect2i(Vector2i.ZERO,CELL),origin)
		for i in 3:
			var t:=TAU*(float(frame)/FRAMES+float(i)/3.)
			var at:=origin+Vector2i((center+Vector2(cos(t),sin(t))*RADII).round())
			var r:=7 if i==0 else (5 if i==1 else 4)
			for dy in range(-r,r+1):
				for dx in range(-r,r+1):
					var d:=absi(dx)+absi(dy)
					if d<=r:sheet.set_pixelv(at+Vector2i(dx,dy),RIM if d>=r-1 else (GOLD if d>r-4 else LIGHT))
	_atlas=ImageTexture.create_from_image(sheet)

func _mark(x:float,y:float,width:float,tick:int,eye:Camera3D)->void:
	if _used==_pool.size():
		var s:=Sprite3D.new()
		s.texture=_atlas
		s.hframes=8
		s.vframes=4
		s.render_priority=6
		s.shaded=false
		s.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST
		add_child(s)
		_pool.append(s)
	var halo:=_pool[_used]
	_used+=1
	halo.pixel_size=UNIT*width/CELL.x
	halo.frame=(tick>>1)%FRAMES
	halo.position=Vector3(x*UNIT,-y*UNIT,.57)
	halo.basis=eye.basis
	halo.show()

func paint(run,boss,eye:Camera3D)->void:
	var previous:=_used
	_used=0
	if run.state=="play" and run.p.hp>0:
		# During the vulnerable window the jailer's whole body leans towards his facing.
		if boss!=null and boss.phase=="open" and boss.frames>0 and boss.hp>0.:
			var height:Variant=boss.get("stun_height")
			if height==null:_mark(boss.x+12.*boss.face,boss.y-84.,25.,run.clock,eye)
			else:_mark(boss.x+4.*boss.face,boss.y-float(height),19.,run.clock,eye)
		for m:Dictionary in run.mobs:
			if int(m.get("legacy_stun",0))<=0 or m.hp<=0. or m.lane!=run.p.lane:continue
			var kind:String=m.get("kind","")
			if kind=="iron_oath" or (kind!=BAT.ID and kind!="ruin_ram" and run.skills==null) or GUARD.active(m,run.elapsed):continue
			if absf(m.x-run.p.x)>325. or absf(m.y-run.p.y)>215.:continue
			var offset:=24. if kind==BAT.ID else (36. if kind==PURSUER.ID else 39.)
			var lean:=10. if kind==PURSUER.ID else (0. if kind==BAT.ID else 2.)
			if kind=="ruin_ram":
				# The ram crumples low and lifts its mane twice (cels 11/12/13).
				# Keep the ring over the brow, clear of a passing player's feet.
				var beat:=maxi(0,int(m.get("age",0))-15)%25
				var lift:=clampf(minf(beat,20.-beat),0.,4.)
				_mark(m.x+13.*m.face,m.y-24.5-lift,14.,run.clock,eye)
				continue
			_mark(m.x+lean*m.face,m.y-offset,18.,run.clock,eye)
	for i in range(_used,previous):_pool[i].hide()

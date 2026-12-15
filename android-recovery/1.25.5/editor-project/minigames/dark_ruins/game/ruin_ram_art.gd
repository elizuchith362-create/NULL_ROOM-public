extends RefCounted
## Cairn bull: one painted atlas, one permanent hoof line. No artificial
## displacement when taking off or ramming. Physics owns the shoulder anchor.
const ART:="res://minigames/dark_ruins/art/painted/graveram.res"
const PIN:=Vector2(188,204)/Vector2(320,216)
const CELL_HEIGHT:=40.5
const CELS:=&"graveram_cels"
const PALE:=&"graveram_hurt"
const TROT:=[2,3,4,5]

static func cel(m:Dictionary)->int:
	var age:=int(m.get("age",0))
	if m.hp<=0.:
		var fade:=int(m.get("death_age",0))
		return 13 if fade<4 else (12 if fade<10 else 15)
	match m.mode:
		"windup": # Scent, load one hoof, compress on all four legs.
			if age<7:return 1
			if age<12:return 0
			return 6 if age<22 else 7
		"charge":
			# Segment by actual distance, not by render ticks. The extended
			# cel is already airborne, so keep the sprite origin planted.
			var stride:=fposmod(float(m.ram_distance),42.)
			return 8 if stride<13. else (10 if stride<29. else 9)
		"stun":
			if age<6:return 11
			return 12 if age<19 or (age>=31 and age<44) else 13
		"stagger":return 14 if age<6 else 13
		"recover":
			if m.get("ram_end","") in ["player","ledge"] and age<6:return 11
			return 13 if age<12 else (6 if age<17 else 0)
	if absf(float(m.get("vx",0.)))>.01:
		return TROT[posmod(floori(float(m.ram_gait)/5.1),4)]
	return 1 if posmod(int(m.get("phase",0)),83)>=65 else 0

static func prepare(host)->bool:
	if host.has_meta(CELS):return true
	var ink:=load(ART) as Image
	if ink==null or ink.get_size()!=Vector2i(1280,864):
		push_error("Invalid Cairn bull atlas")
		return false
	var frames:Array[AtlasTexture]=host.atlas_cells(ImageTexture.create_from_image(ink),Vector2i(4,4))
	host.set_meta(CELS,frames)
	host.set_meta(PALE,host.bright_flash(frames[14]))
	return true

static func reset(host)->void:
	for key:StringName in [CELS,PALE]:
		if host.has_meta(key):host.remove_meta(key)

static func paint(host,e:Sprite3D,cue:Sprite3D,m:Dictionary,at:Vector2)->void:
	cue.hide()
	var dead:bool=m.hp<=0.
	var age:=int(m.get("age",0))
	var fade:=int(m.get("death_age",0))
	if (dead and fade>=32) or not prepare(host):
		e.hide()
		return
	var k:=cel(m)
	var white:bool=k==14 and int(m.get("flash",0))>3 and not dead
	var tex:Texture2D=host.get_meta(PALE) if white else host.get_meta(CELS)[k]
	if e.texture!=tex:host.applied(e,tex,PIN,CELL_HEIGHT,1.)
	var d:=1 if m.face>=0 else -1
	host.place(e,at,.020,d,PIN)
	e.scale=Vector3.ONE
	e.modulate=Color(1.55,1.45,1.27) if white else Color.WHITE
	e.show()
	if dead:
		e.modulate.a=1.-smoothstep(17.,32.,float(fade))
	elif m.mode=="windup":
		var load_phase:=smoothstep(9.,33.,float(age))
		e.modulate=Color(1.+.14*load_phase,1.+.025*load_phase,1.-.085*load_phase)
		cue.texture=host.omen
		cue.pixel_size=host.UNIT*(.19+.018*load_phase)
		cue.offset=Vector2.ZERO
		cue.scale=Vector3.ONE
		cue.modulate=Color(1.,.91,.71,.84+.14*sin(age*.47))
		host.place(cue,at+Vector2(7.*d,-35.+load_phase*5.),.052,1,Vector2(.5,.5))
		cue.show()
	# legacy_stun already draws the campaign's spinning yellow halo.

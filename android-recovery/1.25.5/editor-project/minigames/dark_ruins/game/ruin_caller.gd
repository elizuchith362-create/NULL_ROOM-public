extends RefCounted
## 吼叫者 · Hollowbell. Pure arena actor; no physics scene or timers of its own.
const ID := "ruin_caller"
const DEFEAT := 25
const RALLY = preload("res://minigames/dark_ruins/game/ruin_rally_support.gd")
const FENCE = preload("res://minigames/dark_ruins/game/fencing.gd")
const HUNTER = preload("res://minigames/dark_ruins/game/blade_pursuer.gd")
const ART := "res://minigames/dark_ruins/art/painted/hollowbell.res"
const PIN := Vector2(120,222)/Vector2(272,232)
const REACH := 27.0
const RADIUS := 400.0
const INHALE := 38
const ECHO := 31
const CHANNEL := ["inhale","roar"]
# 60 gameplay ticks/sec. A repeat takes both active contact and real elapsed
# combat time. A stun, roar or missing target cannot supply pursuit credit.
const RECALL_GAP := 480
const CONTACT := 360
const QUEUE := &"hollowbell_voices"
const CUE_LABELS := {"bell_breath":"收胸吸气","bell_call":"空腔长啸","bell_tread":"踏地追赶","bell_claw":"裂爪低吼"}
const GAINS := {"bell_breath":-.5,"bell_call":.5,"bell_tread":-3.0,"bell_claw":-.8}

static func spawn(x:float,y:float,lo:float,hi:float,face:int) -> Dictionary:
	return {"kind":ID,"x":x,"y":y,"lane":0,"minx":lo,"maxx":hi,"face":1 if face>=0 else -1,
		"hp":7.,"s":17.,"mode":"patrol","phase":0,"age":0,"vx":0.,"vy":0.,"flash":0,"recoil":0.,
		"spent":false,"exposed":false,"impact":"","chase":0,"hunter_ground":true,"hunter_alert":false,
		"bell_front_half":15.,"bell_back_half":9.,
		"death_age":0,"bell_called":false,"bell_casts":0,"bell_chase_ticks":0,"bell_stride":0.,"bell_steps":0}

static func _pose(m:Dictionary,state:String) -> void:
	m.mode=state
	m.age=0

static func _emit(r,m:Dictionary,key:String) -> void:
	var q:Array=r.get_meta(QUEUE,[])
	q.append([r.clock,key,m.x,m.y,m.lane,m.bell_steps])
	r.set_meta(QUEUE,q)

static func _init_pad(r,m:Dictionary) -> void:
	RALLY.prepare()
	var n:={"pad":-1,"dx":0.,"vy":0.,"wait":0,"launch":m.y,"retry":0}
	var i:=RALLY._pad(r,m)
	if i>=0:RALLY._attach(m,n,r.platforms[i],i)
	m.bell_nav=n
	m.hunter_ground=i>=0

static func _move_floor(r,m:Dictionary,n:Dictionary,dx:float) -> void:
	var t:Dictionary=r.platforms[n.pad]
	var x:float=RALLY.sweep(r,m,dx,m.y)
	m.x=clampf(x,minf(m.x,t.x0+RALLY.HALF),maxf(m.x,t.x1-RALLY.HALF))

static func _push(r,m:Dictionary,n:Dictionary) -> void:
	var force:float=m.recoil
	m.recoil*=.61
	if r.melee_push_pending(m):
		var j:=int(m.shove_tick)
		force=m.shove_px*r.SHOVE_EASE[j]
		m.shove_tick=j+1
		if m.shove_tick>=r.SHOVE_EASE.size():
			m.erase("shove_px");m.erase("shove_tick")
	if absf(force)>.001:_move_floor(r,m,n,force)

static func _combat(r,m:Dictionary,n:Dictionary) -> void:
	match m.mode:
		"windup":
			if m.age>=HUNTER.WIND:
				_pose(m,"strike")
				_emit(r,m,"bell_claw")
		"strike":
			if m.age>=2 and m.age<=5:
				if r.melee_push_pending(m):_push(r,m,n)
				else:_move_floor(r,m,n,m.face*1.62)
				var ahead:float=(r.p.x-m.x)*m.face
				if not m.spent and r.p.lane==m.lane and ahead>=0. and ahead<=REACH and FENCE.overlaps(m.y,22.,8.,r.p.y,26.,7.) and not RALLY.hop._blocked(r,m,r.p.x,r.p.y):
					m.spent=r.melee_contact(m.x-.01*m.face,m)
			if m.mode=="strike" and m.age>=HUNTER.ACTIVE:
				m.exposed=not m.spent
				_pose(m,"recover")
		"recover":
			if m.age>=(HUNTER.MISSED if m.exposed else HUNTER.RECOVER):
				m.exposed=false
				_pose(m,"patrol")

static func _brain(r,m:Dictionary,n:Dictionary) -> void:
	# Reinforcements hear a location, not the player's identity. Never chain
	# through another caller unless that individual actually found the hero.
	var escort:=bool(m.get("rally_active",false))
	var engaged:bool=not escort and m.hunter_alert and r.p.hp>0 and m.lane==r.p.lane
	var waiting:bool=m.bell_called or m.has("bell_joined")
	var contact:bool=engaged and absf(r.p.x-m.x)<=HUNTER.SIGHT and absf(r.p.y-m.y)<27. and not RALLY.hop._blocked(r,m,r.p.x,r.p.y)
	if waiting and contact and m.mode in ["patrol","windup","strike"]:
		m.bell_chase_ticks=mini(CONTACT,m.bell_chase_ticks+1)
	match m.mode:
		"inhale":
			if not engaged or (waiting and not contact):
				# Require a fresh second of contact before restarting a
				# cancelled warning instead of retriggering on a sight edge.
				m.bell_chase_ticks=mini(m.bell_chase_ticks,CONTACT-60)
				_pose(m,"patrol")
				return
			if m.age>=INHALE:
				m.bell_called=true
				m.bell_casts+=1
				m.bell_chase_ticks=0
				m.bell_at=Vector2(m.x,m.y)
				m.bell_tick=r.clock
				m.erase("bell_joined")
				_pose(m,"roar")
				RALLY.shout(r,m,RADIUS)
				_emit(r,m,"bell_call")
			return
		"roar":
			if m.age>=ECHO:_pose(m,"patrol")
			return
		"windup","strike","recover":
			_combat(r,m,n)
			return
	if not m.hunter_alert and not m.get("rally_active",false) and RALLY.hop.sees(r,m):
		m.hunter_alert=true
	if m.hunter_alert:
		if r.p.lane!=m.lane or r.p.hp<=0:return
		var since:=int(m.get("bell_tick",m.get("bell_joined",0)))
		var again:bool=waiting and contact and m.bell_chase_ticks>=CONTACT and r.clock>=since+RECALL_GAP-INHALE
		if not escort and (not waiting or again):
			_pose(m,"inhale")
			_emit(r,m,"bell_breath")
			return
		var dx:float=r.p.x-m.x
		if absf(dx)>.01:m.face=1 if dx>0. else -1
		if absf(dx)<=REACH-2. and absf(m.y-r.p.y)<17. and not RALLY.hop._blocked(r,m,r.p.x,r.p.y):
			m.spent=false;m.exposed=false
			_pose(m,"windup")
		else:RALLY._move(r,m,n,Vector2(r.p.x,r.p.y),HUNTER.CHASE)
	else:
		var from:float=m.x
		var goal:float=m.maxx if m.face>0 else m.minx
		_move_floor(r,m,n,move_toward(m.x,goal,HUNTER.PATROL)-m.x)
		if absf(goal-m.x)<.02 or absf(m.x-from)<.001:m.face=-m.face

static func step(r,m:Dictionary) -> void:
	if not m.has("bell_nav"):_init_pad(r,m)
	if RALLY.hop==null:return
	var n:Dictionary=m.bell_nav
	var last:float=m.x
	m.age+=1
	m.phase+=1
	m.flash=maxi(int(m.flash)-1,0)
	if n.pad>=0:
		var tile:Dictionary=r.platforms[n.pad]
		if not RALLY.hop._live(tile,r.clock):
			n.pad=-1;n.dx=0.;n.vy=0.;n.wait=0;n.launch=m.y
			_pose(m,"patrol")
		elif tile.kind=="moving":
			m.x=RALLY.sweep(r,m,tile.x0-n.ax,tile.y)
			RALLY._attach(m,n,tile,n.pad)
	var stunned:bool=int(m.get("legacy_stun",0))>0
	# Damage is applied in the shared hit paths. A stale pre-guard
	# daze must not interrupt the breath, the release, or the last echo.
	if m.hp>0. and m.mode in CHANNEL and (stunned or m.has("shove_tick") or m.recoil!=0.):
		m.erase("legacy_stun");m.erase("shove_tick");m.erase("shove_px")
		m.recoil=0.
		stunned=false
	if stunned and m.hp>0:
		m.legacy_stun-=1
		if m.mode!="stagger":_pose(m,"stagger")
	if n.pad==-1:
		RALLY._arc(r,m,n)
		if m.y>n.launch+135.:m.death_age=DEFEAT
	elif m.hp<=0.:
		m.death_age=mini(DEFEAT,int(m.death_age)+1)
	elif stunned or m.mode=="stagger":
		_push(r,m,n)
		if not stunned and m.age>=12:
			m.exposed=false
			_pose(m,"recover")
	else:_brain(r,m,n)
	m.vx=m.x-last
	m.hunter_ground=n.pad>=0
	if m.hunter_ground and m.hp>0. and m.mode=="patrol" and absf(m.vx)>.1:
		m.bell_stride+=absf(m.vx)
		if m.bell_stride>=17.:
			m.bell_stride-=17.
			m.bell_steps+=1
			if m.hunter_alert:_emit(r,m,"bell_tread")
	else:m.bell_stride=0.

static func advance(r) -> void:
	RALLY.advance(r)

static func step_rally(r,m:Dictionary) -> bool:
	var moved:=RALLY.step_rally(r,m)
	if m.kind==ID and moved and m.has("rally_nav"):
		# Reuse the support surface on hand-off; never carry a pre-rally
		# platform index over to a different floor.
		m.bell_nav=m.rally_nav
		m.hunter_ground=m.bell_nav.pad>=0
	return moved

static func cel(m:Dictionary) -> int:
	var age:=int(m.age)
	if m.hp<=0.:
		return 13 if not m.get("hunter_ground",true) or m.death_age<4 else (14 if m.death_age<10 else 15)
	if m.get("legacy_stun",0)>0 and m.mode not in CHANNEL:return 13
	match m.mode:
		"inhale":return 1 if age<4 else (6 if age<21 else 7)
		"roar":return 8 if age<7 else (9 if age<20 else 10)
		"windup":return 1 if age<4 else 11
		"strike":return 11 if age<1 else 12
		"stagger":return 13 if age<8 else 10
		"recover":return 10 if age<7 else 0
	if not m.hunter_ground:return 3 if m.bell_nav.vy<0. else 5
	if absf(m.vx)>.1:return 2+posmod(2*int(m.bell_steps)+int(m.bell_stride/8.5),4)
	return 1 if posmod(int(m.phase),85)>=52 else 0

static func _ripples() -> Texture2D:
	var tint:=Gradient.new()
	tint.offsets=PackedFloat32Array([0.,.61,.715,.724,.733,.80,.964,.974,.985,1.])
	tint.colors=PackedColorArray([Color(1,.8,.5,0),Color(1,.8,.5,0),Color(1,.8,.5,.09),
		Color(1,.75,.43,.47),Color(1,.8,.5,0),Color(1,.78,.3,0),Color(1,.8,.5,.08),
		Color(1,.87,.60,.8),Color(1,.85,.59,.36),Color(1,.8,.45,0)])
	var wave:=GradientTexture2D.new()
	wave.width=512;wave.height=512;wave.fill=GradientTexture2D.FILL_RADIAL
	wave.fill_from=Vector2(.5,.5);wave.fill_to=Vector2(1.,.5)
	wave.gradient=tint
	return wave

static func prepare(host) -> bool:
	if host.has_meta("hollowbell"):return true
	var ink:=load(ART) as Image
	if ink==null or ink.get_size()!=Vector2i(1088,928):return false
	var frames:=host.atlas_cells(ImageTexture.create_from_image(ink),Vector2i(4,4)) as Array[AtlasTexture]
	host.set_meta("hollowbell",frames)
	host.set_meta("bell_hit",host.bright_flash(frames[13]))
	host.set_meta("bell_wave",_ripples())
	return true

static func reset(host) -> void:
	for key:String in ["hollowbell","bell_hit","bell_wave"]:
		if host.has_meta(key):host.remove_meta(key)

static func paint(host,e:Sprite3D,cue:Sprite3D,m:Dictionary,at:Vector2) -> void:
	cue.hide()
	if (m.hp<=0. and m.death_age>=DEFEAT) or not prepare(host):e.hide();return
	var k:=cel(m)
	var white:bool=k==13 and m.flash>3 and m.hp>0.
	var tex:Texture2D=host.get_meta("bell_hit") if white else host.get_meta("hollowbell")[k]
	if e.texture!=tex:host.applied(e,tex,PIN,43.5,1.)
	host.place(e,at,.020,int(m.face),PIN)
	e.scale=Vector3.ONE
	e.modulate=Color(1.62,1.54,1.39) if white else Color.WHITE
	if m.hp<=0.:e.modulate.a=1.-smoothstep(11.,float(DEFEAT),float(m.death_age))
	elif m.mode=="inhale":
		var inhale:=smoothstep(1.,float(INHALE),float(m.age))
		e.scale.y+=.028*inhale
		e.modulate=Color(1.+.18*inhale,1.,1.-.09*inhale)
	elif m.mode=="roar":e.scale.y=1.+.018*sin(float(m.age)*.67)
	elif m.mode=="patrol" and absf(m.vx)<.1:e.scale.y+=.01*sin(float(m.phase)*.08)
	e.show()
	if m.hp<=0.:return
	var emission:=int(host.arena_tick)-int(m.get("bell_tick",-100))
	cue.scale=Vector3.ONE
	cue.offset=Vector2.ZERO
	if emission>=0 and emission<ECHO:
		cue.texture=host.get_meta("bell_wave")
		var t:=clampf(float(emission)/24.,0.,1.)
		var radius:=lerpf(12.,RADIUS/.974,1.-pow(1.-t,1.3))
		cue.pixel_size=host.UNIT*(2.*radius/512.)
		cue.modulate=Color(1.,1.,1.,.73*(1.-smoothstep(18.,float(ECHO),float(emission))))
		# Start at the open throat, and settle at the exact signal centre.
		host.place(cue,m.bell_at+Vector2(9.*m.face,-27.)*(1.-t),.052,1,Vector2(.5,.5))
		cue.show()
	elif m.mode in ["windup","inhale"] or (m.mode=="recover" and m.exposed and m.age<HUNTER.OPEN):
		var open:bool=m.mode=="recover"
		cue.texture=host.opening_mark if open else host.omen
		cue.pixel_size=host.UNIT*(.18 if open else .2)
		cue.modulate=Color(1.,.86,.64,.86+.13*sin(float(m.age)*.4))
		host.place(cue,at-Vector2(0.,43. if not open else 38.),.052,1,Vector2(.5,.5))
		cue.show()

static func install(sfx) -> void:
	for key:String in CUE_LABELS:
		if sfx.bank.has(key):continue
		var path:="res://minigames/dark_ruins/audio/caller/"+key+".wav"
		var clip:AudioStreamWAV
		if FileAccess.file_exists(path):clip=AudioStreamWAV.load_from_buffer(FileAccess.get_file_as_bytes(path))
		elif ResourceLoader.exists(path):clip=load(path) as AudioStreamWAV
		if clip!=null:sfx.bank[key]=clip

static func flush(sfx,r,enabled:bool) -> void:
	if not r.has_meta(QUEUE):return
	var events:Array=r.get_meta(QUEUE)
	r.remove_meta(QUEUE)
	if not enabled:return
	for event:Array in events:
		if event[0]!=r.clock or event[4]!=r.p.lane or not sfx.bank.has(event[1]):continue
		var d:=Vector2(event[2]-r.p.x,(event[3]-r.p.y)*.7).length()
		var reach:=221. if event[1]=="bell_call" else 157.
		if d>reach:continue
		var pitch:float=[.952,1.03,.987,1.02][posmod(int(event[5]),4)] if event[1]=="bell_tread" else 1.
		sfx.cue(event[1],pitch,float(GAINS[event[1]])-15.*clampf((d-35.)/(reach-35.),0.,1.))

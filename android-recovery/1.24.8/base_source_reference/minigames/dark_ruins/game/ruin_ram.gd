extends RefCounted
## Mechanics for the fictional shell-backed charger. Animation and audio
## are separate: paint reads the clock on m, flush consumes take_cues(run).
const ID:="ruin_ram"
const Art=preload("res://minigames/dark_ruins/game/ruin_ram_art.gd")
const AUDIO:="res://minigames/dark_ruins/audio/ram/"
const CUE_LABELS:={"ram_warn":"蓄势低吼","ram_dash":"蹬地突进","ram_stride":"奔踏","ram_player":"撞击","ram_wall":"撞墙","ram_distance":"力竭急停","ram_ledge":"崖边收步","ram_hurt":"受创","ram_fall":"倒地"}
const CUES:={"ram_warn":1.6,"ram_dash":-.8,"ram_stride":-3.7,"ram_player":-4.2,"ram_wall":.3,"ram_distance":-.8,"ram_ledge":-1.6,"ram_hurt":-3.8,"ram_fall":-1.5}
const STRIDE:=42.0
const FOREFOOT:=29.0
const WINDUP:=34
const STUN:=54
const RECOVER:=23
const DEFEAT:=32
const SIGHT:=134.0
const CAP:=154.0
const SPEED:=4.15
const NOSE:=20.0
const STANCE_FRONT:=13.0
const HEIGHT:=27.0
const EPS:=.0001

static func spawn(x:float,y:float,lo:float,hi:float,face:int=-1,identity:float=-1.,lane:int=0)->Dictionary:
	var a:=minf(lo,hi)
	var b:=maxf(lo,hi)
	return {"kind":ID,"hp":4.,"x":clampf(x,a,b),"y":y,"minx":a,"maxx":b,
		"face":-1 if face<0 else 1,"lane":lane,"s":identity if identity>=0. else x-20.,
		"age":0,"phase":0,"mode":"patrol","vx":0.,"recoil":0.,"flash":0,"legacy_stun":0,
		"spent":false,"exposed":false,"impact":"","chase":0,"death_age":0,
		"ram_front_half":STANCE_FRONT,"ram_gait":0.,"ram_distance":0.,"ram_end":"","ram_cue":"","ram_dir":1,"ram_turn":0}

static func _state(m:Dictionary,mode:String)->void:
	m.mode=mode;m.age=0;m.exposed=false

static func _event(r,m:Dictionary,key:String)->void:
	m.ram_cue=key
	m.ram_cue_tick=r.clock

static func take_cues(r)->Array[Dictionary]:
	var events:Array[Dictionary]=[]
	for m:Dictionary in r.mobs:
		if m.get("kind","")!=ID or m.get("ram_cue","")=="":continue
		if int(m.get("ram_cue_tick",-1))==r.clock:
			events.append({"kind":m.ram_cue,"x":m.x,"y":m.y,"lane":m.lane,"tick":r.clock})
		m.ram_cue=""
	return events

static func _broken(r,t:Dictionary)->bool:
	if not t.has("crack_tick"):return false
	var age:int=r.clock-int(t.crack_tick)
	return age>=29 and age<175

static func sees(r,m:Dictionary)->bool:
	var dx:float=(r.p.x-m.x)*m.face
	if r.p.hp<=0 or r.p.lane!=m.lane or dx<=0. or dx>SIGHT or absf(r.p.y-m.y)>22.:return false
	# Sight along the line from the monster's head to the hero's torso.
	for i:int in r._terrain_sweep(m.x,r.p.x):
		var t:Dictionary=r.platforms[i]
		if t.lane!=m.lane or t.kind=="rescue" or _broken(r,t):continue
		var a:=maxf(0.,((t.x0 if m.face>0 else t.x1)-m.x)*m.face)
		var b:=minf(dx,((t.x1 if m.face>0 else t.x0)-m.x)*m.face)
		if b<a:continue
		var va:=lerpf(m.y-16.,r.p.y-17.,a/dx)
		var vb:=lerpf(m.y-16.,r.p.y-17.,b/dx)
		if maxf(va,vb)>=t.y and minf(va,vb)<=t.y+(r.FASCIA_DEPTH if t.kind=="floor" else 3.4):return false
	return true

# Same coordinate system as run.gd. Compare positive travel distances from
# the SAME beginning-of-frame position. A wall wins an exact tie; the hero
# wins a tie with the range limit. Never move first, then snap back.
static func _obstacle(r,m:Dictionary,d:int,nose:float,span:float)->float:
	var wall:=INF
	for i:int in r._terrain_sweep(m.x,m.x+d*(nose+span)):
		var t:Dictionary=r.platforms[i]
		if t.lane!=m.lane or t.kind!="floor" or _broken(r,t):continue
		var rise:float=m.y-t.y
		if rise<=r.SMALL_STEP+EPS or rise>=r.FASCIA_DEPTH+HEIGHT-EPS:continue
		var ahead:float=((t.x0 if d>0 else t.x1)-m.x)*d
		if ahead< -EPS:continue
		wall=minf(wall,maxf(0.,ahead-nose))
	return wall

static func _footing(r,m:Dictionary,d:int)->Dictionary:
	# Never extend a patrol across an actual gap. A seam is traversable only
	# if it connects both surfaces and stays within the engine's step height.
	var cells:Array=r._terrain_at(m.x)
	var best:=INF
	var here:Dictionary={}
	for i:int in cells:
		var t:Dictionary=r.platforms[i]
		if t.lane!=m.lane or t.kind not in ["floor","shelf"] or _broken(r,t):continue
		if absf(t.y-m.y)>.01 or m.x<t.x0-r.HALF-EPS or m.x>t.x1+r.HALF+EPS:continue
		var distance:float=((t.x1 if d>0 else t.x0)-m.x)*d
		if here.is_empty() or distance>best:
			best=distance;here=t
	if here.is_empty():return {"ledge":0.,"at":INF,"y":m.y}
	var ledge:=maxf(0.,best-r.HALF)
	for i:int in cells:
		var t:Dictionary=r.platforms[i]
		if t.lane!=m.lane or t.kind not in ["floor","shelf"] or _broken(r,t):continue
		if absf(t.y-m.y)>r.SMALL_STEP+EPS or not r.adjoining_edge(here,t,d):continue
		var farther:float=((t.x1 if d>0 else t.x0)-m.x)*d
		# Step up with the toes; step down only after the centre crosses.
		return {"ledge":maxf(0.,farther-r.HALF),"at":maxf(0.,best-(r.HALF if t.y<m.y else 0.)),"y":t.y}
	return {"ledge":ledge,"at":INF,"y":m.y}

static func _travel(r,m:Dictionary,d:int,requested:float,charging:bool)->String:
	var size:=NOSE if charging else (STANCE_FRONT if d==int(m.face) else float(r.ENEMY_HALF))
	var ground:=_footing(r,m,d)
	var wall:=_obstacle(r,m,d,size,requested)
	var ledge:=minf(ground.ledge,maxf(0.,((r.data.length-20. if d>0 else 20.)-m.x)*d))
	var contact:=INF
	if r.p.hp>0 and r.enemy_blocks(m,r.p.y):
		var ahead:float=(r.p.x-m.x)*d
		if ahead>0.:contact=maxf(0.,ahead-size-r.BODY_HALF)
	var range_left:=maxf(0.,CAP-float(m.ram_distance)) if charging else INF
	var dist:=minf(requested,minf(range_left,minf(ledge,minf(wall,contact))))
	var cause:=""
	if wall<=dist+EPS:cause="wall"
	elif contact<=dist+EPS:cause="player"
	elif range_left<=dist+EPS:cause="distance"
	elif ledge<=dist+EPS:cause="ledge"
	m.vx=d*dist
	m.x+=m.vx
	if dist>0. and dist>ground.at+EPS:m.y=ground.y
	m.ram_gait+=dist
	if charging:m.ram_distance+=dist
	return cause

static func _stop(r,m:Dictionary,why:String)->void:
	m.ram_end=why;m.spent=true;m.vx=0.
	_event(r,m,why)
	if why=="wall" or why=="distance":
		_state(m,"stun")
		m.legacy_stun=STUN  # feeds the existing golden daze animation
		return
	_state(m,"recover")
	if why!="player":return
	# A frontal shield catches the charge but must not apply the generic
	# melee parry's unrelated 120-tick stun. Rolls, wards and i-frames
	# remain owned by the same hurt() path as all other ordinary hits.
	if r.p.iframe<=0 and r.skills!=null and r.skills.shield>0 and (m.x-r.p.x)*r.p.face>0.:
		r.skills.shield_contact(r)
	else:
		r.hurt(m.x,false,true,m)

static func _flinch(r,m:Dictionary)->void:
	if m.age==1:_event(r,m,"hurt")
	var shift:float=m.recoil
	if r.melee_push_pending(m):
		var i:=int(m.shove_tick)
		shift=float(m.shove_px)*float(r.SHOVE_EASE[i])
		m.shove_tick=i+1
		if m.shove_tick>=r.SHOVE_EASE.size():
			m.erase("shove_tick");m.erase("shove_px")
	if absf(shift)>EPS:_travel(r,m,1 if shift>0. else -1,absf(shift),false)
	m.recoil*=.6

static func step(r,m:Dictionary)->void:
	m.ram_cue="";m.vx=0.
	if m.hp<=0.:
		if m.death_age==0:_event(r,m,"fall")
		m.death_age=mini(DEFEAT,m.death_age+1)
		m.legacy_stun=0;m.mode="fall";m.age=m.death_age;m.exposed=false
		return
	m.phase+=1;m.flash=maxi(0,m.flash-1);m.age+=1
	if int(m.get("legacy_stun",0))>0:
		if m.mode=="stagger":_flinch(r,m)
		if m.mode!="stun":
			_state(m,"stun")
			m.age=maxi(0,STUN-int(m.legacy_stun))
		elif r.melee_push_pending(m):_flinch(r,m)
		m.legacy_stun-=1
		if m.legacy_stun==0:
			_state(m,"recover")
			m.exposed=true
		return
	match m.mode:
		"stagger":
			_flinch(r,m)
			if m.age>=12:_state(m,"recover")
			return
		"recover":
			if m.age>=RECOVER:
				_state(m,"patrol")
				m.spent=false;m.ram_turn=0
			return
		"windup":
			m.face=m.ram_dir
			if m.age>=WINDUP:
				_state(m,"charge")
				_event(r,m,"dash")
			return
		"charge":
			m.face=m.ram_dir
			var speed:=SPEED*(.56 if m.age==1 else (.82 if m.age==2 else 1.))
			var old_beat:=floori((float(m.ram_distance)-FOREFOOT)/STRIDE)
			var why:=_travel(r,m,m.ram_dir,speed,true)
			if why!="":_stop(r,m,why)
			elif floori((float(m.ram_distance)-FOREFOOT)/STRIDE)>old_beat:
				# Exactly when the extended forehoof in cel 10 meets the earth
				# on cel 9. Stopping earlier cancels every future hoofbeat.
				_event(r,m,"stride")
			return
	if sees(r,m):
		m.ram_dir=m.face;m.ram_distance=0.;m.ram_end="";m.ram_turn=0
		_state(m,"windup")
		_event(r,m,"warn")
		return
	if m.ram_turn>0:
		m.ram_turn-=1
		if m.ram_turn==0:m.face=-m.face
		return
	var d:=int(m.face)
	if m.x<m.minx-EPS:d=1
	elif m.x>m.maxx+EPS:d=-1
	m.face=d
	var room:=maxf(0.,((m.maxx if d>0 else m.minx)-m.x)*d)
	var stop:=_travel(r,m,d,minf(.53,room),false)
	if room<=.53 or stop!="":m.ram_turn=13

static func paint(host,e:Sprite3D,cue:Sprite3D,m:Dictionary,at:Vector2)->void:
	Art.paint(host,e,cue,m,at)

static func reset(host)->void:
	Art.reset(host)

static func install(sfx)->void:
	for key:String in CUES:
		var path:=AUDIO+key+".wav"
		var wav:AudioStreamWAV
		if FileAccess.file_exists(path):
			wav=AudioStreamWAV.load_from_buffer(FileAccess.get_file_as_bytes(path))
		elif ResourceLoader.exists(path):
			wav=load(path) as AudioStreamWAV
		if wav!=null:sfx.bank[key]=wav
		else:push_warning("Missing charger cue: "+key)

static func flush(sfx,r,enabled:bool)->void:
	for msg:Dictionary in take_cues(r):
		if not enabled or msg.lane!=r.p.lane:continue
		var key:String="ram_"+msg.kind
		var dx:=Vector2(msg.x-r.p.x,msg.y-r.p.y).length()
		if dx>192. or not sfx.bank.has(key):continue
		var pitch:float=1.
		if msg.kind=="stride":pitch=[.955,1.,1.031][posmod(int(msg.tick),3)]
		sfx.cue(key,pitch,float(CUES[key])-6.*smoothstep(44.,192.,dx))

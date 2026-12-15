extends RefCounted
## The shell-faced sentry. All times are gameplay ticks. Positive Y points down.
## No entity/scene is retained by the simulation. A shot lives in the run,
## not in the shooter: a successful interrupt stops a draw, not an arrow in flight.

const ID := "ruin_archer"
# Matches the trial's first unfaced. A map placing this type may pass the
# authored unfaced HP for that slot; tiers vary even within a single stage.
const DEFAULT_PLAIN_HP := 2.0
const DEFEAT := 32
const SIGHT := 146.0
const DRAW := 51
const COMMIT := 38
const COOL := 66
const FLIGHT := 3.42
const PIN := Vector2(14.6,-24.2)
const Art = preload("res://minigames/dark_ruins/game/ruin_archer_art.gd")
const AUDIO := "res://minigames/dark_ruins/audio/archer/"
const CUE_LABELS := {"arch_nock":"取箭", "arch_draw":"拉弓", "arch_loose":"离弦"}
const CUES := {"arch_nock": -2.3, "arch_draw": 0.9, "arch_loose": 2.8}
const EPS := 0.0001

static func spawn(x:float,y:float,lo:float,hi:float,face:int=-1,identity:float=-1.0,lane:int=0,plain_hp:float=DEFAULT_PLAIN_HP)->Dictionary:
	var a := minf(lo,hi)
	var b := maxf(lo,hi)
	return {"kind":ID, "x":clampf(x,a,b), "y":y, "lane":lane, "minx":a, "maxx":b,
		"face":-1 if face<0 else 1, "hp":plain_hp, "s":identity if identity>=0.0 else x-20.0,
		"mode":"patrol", "phase":0, "age":0, "vx":0.0, "recoil":0.0, "flash":0,
		"spent":false, "exposed":false, "impact":"", "chase":0, "arch_cooldown":0}

# First point on a short, swept segment inside a rectangle, in [0,1].
# A blocked segment isn't a hit, including when both contacts occur in one tick.
static func _entry(a:Vector2,b:Vector2,l:float,t:float,r:float,h:float)->float:
	if maxf(a.x,b.x)<l or minf(a.x,b.x)>r or maxf(a.y,b.y)<t or minf(a.y,b.y)>h:return INF
	var near:=0.0
	var far:=1.0
	var d:=b-a
	if absf(d.x)>EPS:
		var p:=(l-a.x)/d.x
		var q:=(r-a.x)/d.x
		near=maxf(near,minf(p,q))
		far=minf(far,maxf(p,q))
	if absf(d.y)>EPS:
		var p:=(t-a.y)/d.y
		var q:=(h-a.y)/d.y
		near=maxf(near,minf(p,q))
		far=minf(far,maxf(p,q))
	return near if near<=far else INF

static func _collapsed(r,tile:Dictionary)->bool:
	if not tile.has("crack_tick"):return false
	var age:=int(r.clock)-int(tile.crack_tick)
	return age>=29 and age<175

static func _cover(r,lane:int,a:Vector2,b:Vector2)->float:
	var at:=INF
	for i:int in r._terrain_sweep(a.x,b.x):
		var tile:Dictionary=r.platforms[i]
		if tile.lane!=lane or tile.kind=="rescue" or _collapsed(r,tile):continue
		if tile.x0>maxf(a.x,b.x) or tile.x1<minf(a.x,b.x):continue
		# A solid bank blocks the full fascia. A walkable tree crown or
		# roof blocks its lip only; the open space below remains usable.
		var edge:float=r.FASCIA_DEPTH if tile.kind=="floor" else 3.4
		at=minf(at,_entry(a,b,tile.x0,tile.y,tile.x1,tile.y+edge))
	return at

static func sees(r,m:Dictionary)->bool:
	if r.p.hp<=0 or r.p.lane!=m.lane:return false
	var dx:float=(r.p.x-m.x)*m.face
	if dx<=0.0 or dx>SIGHT:return false
	var eye:=Vector2(m.x,m.y+PIN.y)
	var chest:=Vector2(r.p.x,r.p.y-21.0)
	if absf(chest.y-eye.y)>minf(43.0,7.0+dx*.37):return false
	return is_inf(_cover(r,int(m.lane),eye,chest))

static func _change(m:Dictionary,next:String)->void:
	m.mode=next
	m.age=0
	m.exposed=false

static func _event(r,m:Dictionary,key:String)->void:
	r.archer_cues.append({"x":m.x, "y":m.y, "lane":m.lane, "key":key})

static func _hold(m:Dictionary)->void:
	_change(m,"windup")
	m.spent=false
	m.arch_axis=Vector2(float(m.face),0.0)
	m.arch_turn=false

static func _loose(r,m:Dictionary)->void:
	var resting:=Vector2(m.x,m.y+PIN.y)
	var tip:=resting+Vector2(PIN.x*m.face,0.0)
	# Aperture to tip is swept on the release frame. A cornered archer
	# cannot place a fresh shot beyond an overlapping wall or defender.
	r.archer_shots.append({"at":tip, "last":resting, "d":m.arch_axis, "lane":m.lane,
		"remain":204.0, "new":true})
	_event(r,m,"arch_loose")
	m.arch_cooldown=COOL
	m.spent=true
	_change(m,"arch_loose")

# A broad patrol request may span gaps and elevation changes. Only use the
# connected walkable surface within it. Melee displacement follows the same rule.
static func _level(r,m:Dictionary,goal:float,toe:float,dir:float)->float:
	var candidates:Array=r._terrain_at(m.x)
	for i:int in candidates:
		var f:Dictionary=r.platforms[i]
		if f.lane!=m.lane or f.kind not in ["floor","shelf"] or _collapsed(r,f):continue
		if absf(f.y-m.y)>.02 or m.x<f.x0-.01 or m.x>f.x1+.01:continue
		if toe>=f.x0 and toe<=f.x1:return f.y
		# Adjacent high/low banks share a seam. Check the actual edge pair
		# rather than rounding the feet to a grid or across even a tiny pit.
		var edge:float=f.x1 if dir>0. else f.x0
		for j:int in candidates:
			if i==j:continue
			var other:Dictionary=r.platforms[j]
			if other.lane!=f.lane or other.kind not in ["floor","shelf"] or _collapsed(r,other):continue
			if absf(other.y-f.y)>r.SMALL_STEP or toe<other.x0 or toe>other.x1:continue
			if absf(edge-(other.x0 if dir>0. else other.x1))>.01:continue
			return other.y if (goal-edge)*dir>0. else f.y
	return INF

static func _go(r,m:Dictionary,motion:float)->bool:
	var before:float=m.x
	var goal:=clampf(r.enemy_step_position(m,motion,true),m.minx,m.maxx)
	var sign_x:=signf(goal-before)
	if sign_x!=0.0:
		var toe:=goal+3.3*sign_x
		var level:=_level(r,m,goal,toe,sign_x)
		if is_finite(level) and not r.wall_between(before,toe,m.y-15.0):
			m.x=goal
			m.y=level
	m.vx=m.x-before
	m.arch_gait=float(m.get("arch_gait",0.0))+float(m.vx)*float(m.face)
	return absf(m.vx)<EPS and absf(motion)>EPS

static func step(r,m:Dictionary)->void:
	m.vx=0.0
	if m.hp<=0.0:
		m.death_age=mini(DEFEAT,int(m.get("death_age",0))+1)
		m.mode="arch_fall"
		m.exposed=false
		return
	m.phase+=1
	m.flash=maxi(0,m.flash-1)
	if int(m.get("legacy_stun",0))>0:
		m.legacy_stun-=1
		_change(m,"stagger")
		_go(r,m,m.recoil)
		m.recoil*=0.67
		return
	m.age+=1
	m.arch_cooldown=maxi(0,int(m.get("arch_cooldown",0))-1)
	match m.mode:
		"stagger":
			_go(r,m,m.recoil)
			m.recoil*=0.59
			if m.age>=12:
				_change(m,"recover")
				m.spent=false
			return
		"arch_loose":
			if m.age>=8:
				_change(m,"recover")
				m.exposed=true
			return
		"recover":
			if m.age>=(26 if m.spent else 16):
				_change(m,"patrol")
				m.spent=false
			return
		"windup":
			# The first stage follows a visible opponent only. The last
			# 13 ticks are committed: jumping or crossing cannot steer it.
			if m.age<=COMMIT and not sees(r,m):
				_change(m,"recover")
				m.spent=false
				m.arch_cooldown=18
				return
			if m.age==6:_event(r,m,"arch_nock")
			elif m.age==21:_event(r,m,"arch_draw")
			elif m.age==COMMIT:
				var start:=Vector2(m.x+PIN.x*m.face,m.y+PIN.y)
				var dx:=maxf(19.0,absf(r.p.x-start.x))
				var dy:float=r.p.y-21.0-start.y
				m.arch_axis=Vector2(m.face,clampf(dy/dx,-.4,.4)).normalized()
			elif m.age>=DRAW:_loose(r,m)
			return
	var visible:=sees(r,m)
	var dx:=absf(r.p.x-m.x)
	if visible:
		if dx<66.0:
			if m.mode!="arch_retreat":_change(m,"arch_retreat")
			if m.age<23 and not _go(r,m,-1.04*m.face):return
		if m.arch_cooldown==0:
			_hold(m)
		elif dx>116.0:
			m.mode="patrol"
			_go(r,m,.71*m.face)
		else:
			m.mode="arch_idle"
			m.arch_turn=false
		return
	if m.mode=="arch_idle" and m.get("arch_turn",false):
		if m.age<20:return
		m.face=-m.face
		m.arch_turn=false
		_change(m,"patrol")
		return
	if m.mode!="patrol":_change(m,"patrol")
	if _go(r,m,.56*m.face):
		_change(m,"arch_idle")
		m.arch_turn=true

static func advance(r)->void:
	for i in range(r.archer_shots.size()-1,-1,-1):
		var b:Dictionary=r.archer_shots[i]
		if b.lane!=r.p.lane or r.p.hp<=0:
			r.archer_shots.remove_at(i)
			continue
		if b.new:b.new=false
		else:
			b.last=b.at
			b.at+=b.d*minf(FLIGHT,b.remain)
			b.remain-=FLIGHT
		var a:Vector2=b.last
		var z:Vector2=b.at
		var wall:=_cover(r,b.lane,a,z)
		var x:float=r.p.x
		var y:float=r.p.y
		var side:=signf(b.d.x)
		var guard:=INF
		var body:=_entry(a,z,x-r.BODY_HALF,y-r.HERO_HEIGHT+1.0,x+r.BODY_HALF,y-1.0)
		if r.skills!=null and r.skills.shield>0 and r.p.face*side<0.0:
			guard=_entry(a,z,x-13.,y-31.,x+13.,y-2.)
		var consumed:=false
		if wall<=minf(body,guard) and is_finite(wall):consumed=true
		elif is_finite(guard) and guard<=body and r.skills.block_arrow(r,a.lerp(z,guard).x):consumed=true
		elif is_finite(body) and body<wall:
			r.hurt(x-side*8.0,false,false)
			consumed=true
		if consumed or b.remain<=0.0 or z.x<20. or z.x>r.data.length-20.:
			r.archer_shots.remove_at(i)

static func install(sfx)->void:
	for key:String in CUES:
		var path:=AUDIO+key+".wav"
		var wav:AudioStreamWAV
		if FileAccess.file_exists(path):
			wav=AudioStreamWAV.load_from_buffer(FileAccess.get_file_as_bytes(path))
		elif ResourceLoader.exists(path):
			wav=load(path) as AudioStreamWAV
		if wav!=null:sfx.bank[key]=wav
		else:push_warning("Missing sentry cue: "+key)

static func flush(sfx,r,enabled:bool)->void:
	if enabled:
		for msg:Dictionary in r.archer_cues:
			if msg.lane!=r.p.lane:continue
			var dx:=Vector2(msg.x-r.p.x,msg.y-r.p.y).length()
			if dx<=192. and sfx.bank.has(msg.key):
				sfx.cue(msg.key,1.,float(CUES[msg.key])-7.*smoothstep(44.,192.,dx))
	r.archer_cues.clear()

static func _ink(host):
	if not host.has_meta("ruin_archer_ink"):host.set_meta("ruin_archer_ink",Art.new())
	return host.get_meta("ruin_archer_ink")

static func paint(host,e:Sprite3D,cue:Sprite3D,m:Dictionary,at:Vector2)->void:
	_ink(host).paint(host,e,cue,m,at)

static func paint_shots(host,r)->void:
	if not r.archer_shots.is_empty() or host.has_meta("ruin_archer_ink"):
		_ink(host).paint_shots(host,r.archer_shots,r.p.lane,r.p.x)

static func reset(host)->void:
	if host.has_meta("ruin_archer_ink"):_ink(host).reset()

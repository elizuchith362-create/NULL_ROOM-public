extends RefCounted
## Release a rally AFTER the normal enemy pass, before the next physics tick.
## The signal never substitutes a fake player, edits the map or persists a target node.
const MEMBERS := ["unfaced","blade_pursuer","stormflyer","ruin_archer","ruin_leaper","ruin_ram","ruin_caller"]
const LEAPER := "res://minigames/dark_ruins/game/ruin_leaper.gd"
const PENDING := &"ruin_pending_shout"
const REQUEST := 210
const WATCH := 16.
const PURSUER = preload("res://minigames/dark_ruins/game/blade_pursuer.gd")
const BAT = preload("res://minigames/dark_ruins/game/storm_bat.gd")
const ROOT := "res://minigames/dark_ruins/game/"
static var scouts:Dictionary={}
const STEP := 1.54
const HALF := 6.8
const EPS := .015
static var hop:Script

static func shout(r, origin:Dictionary, radius:float) -> void:
	if origin.hp<=0. or origin.get("rally_active",false) or radius<=0.:return
	var events:Array=r.get_meta(PENDING,[])
	events.append([r.clock,origin,origin.x,origin.y,origin.lane,radius])
	r.set_meta(PENDING,events)

static func advance(r) -> void:
	if not r.has_meta(PENDING):return
	var events:Array=r.get_meta(PENDING)
	r.remove_meta(PENDING)
	for e:Array in events:
		if e[0]==r.clock:_mark(r,e[1],e[2],e[3],e[4],e[5])

# Alternative immediate API for a caller already integrated at end of tick.
static func capture(r,origin:Dictionary,radius:float) -> int:
	if origin.hp<=0. or origin.get("rally_active",false) or radius<=0.:return 0
	return _mark(r,origin,origin.x,origin.y,origin.lane,radius)

static func prepare() -> bool:
	if hop==null and ResourceLoader.exists(LEAPER):hop=load(LEAPER)
	return hop!=null

static func _mark(r,origin:Dictionary,x:float,y:float,lane:int,radius:float) -> int:
	prepare()
	var count:=0
	var guards:Array[Dictionary]=[]
	for m:Dictionary in r.mobs:
		if is_same(m,origin) or m.get("hp",0.)<=0. or m.get("lane",-1)!=lane:continue
		if m.get("kind","") not in MEMBERS or m.get("hunter_alert",false):continue
		# A second wave may move an idle sentry to a different post. It
		# must never pull a pursuer or replace a destination in transit.
		if m.get("rally_active",false):
			if m.get("rally_phase","")!="watch" or r.clock<m.rally_until:continue
			if absf(x-m.rally_x)<=WATCH and absf(y-m.rally_y)<2.:continue
		var dx:float=m.x-x
		var dy:float=m.y-y
		if dx*dx+dy*dy>radius*radius:continue
		m.rally_active=true
		m.rally_x=x;m.rally_y=y;m.rally_until=r.clock+REQUEST
		m.rally_returning=false
		m.rally_phase="moving"
		m.rally_nav={"pad":-2,"wait":0,"arrival":-1,"dx":0.,"vy":0.,"retry":0}
		if m.kind=="unfaced":guards.append(m)
		count+=1
	# Two foot guards share a post rather than pacing through one another.
	# Assign sides once from the release positions, not every tick and not
	# by enemy update order. Their actual shout point never changes.
	if guards.size()==2:
		var first:bool=guards[0].x<guards[1].x or (guards[0].x==guards[1].x and guards[0].get("s",0)<guards[1].get("s",0))
		guards[0].rally_nav.side=-1 if first else 1
		guards[1].rally_nav.side=1 if first else -1
	return count

static func _done(m:Dictionary) -> bool:
	m.rally_active=false
	m.rally_returning=false
	m.erase("rally_nav")
	return false

static func _pad(r,m:Dictionary) -> int:
	# A landing/charge may have only one foot on the platform. Prefer the
	# tile beneath the centre where continuous banks meet.
	var lip:=-1
	for i:int in r._terrain_at(m.x):
		var t:Dictionary=r.platforms[i]
		if t.lane!=m.lane or t.kind not in ["floor","shelf","moving"]:continue
		if absf(t.y-m.y)>=.03 or (hop!=null and not hop._live(t,r.clock)):continue
		if m.x>=t.x0-EPS and m.x<=t.x1+EPS:return i
		if m.x+r.HALF>t.x0 and m.x-r.HALF<t.x1:lip=i
	return lip

static func _attach(m:Dictionary,n:Dictionary,t:Dictionary,i:int) -> void:
	n.pad=i;n.ax=t.x0;n.ay=t.y;n.vy=0.
	m.y=t.y

# Preserve the shared terrain sweep and legal rear roll. A caller's
# leaning thorax is wider in front; limit closing, never snap actors apart.
static func sweep(r,m:Dictionary,dx:float,feet:float) -> float:
	var x:float=hop._sweep_x(r,m,dx,feet)
	if m.kind!="ruin_caller" or m.hp<=0. or r.p.hp<=0. or m.lane!=r.p.lane:return x
	var toward:float=r.p.x-m.x
	if toward*(x-m.x)<=0. or feet<=r.p.y-r.HERO_HEIGHT+.01 or feet-hop.HEIGHT>=r.p.y-.01:return x
	if r.skills!=null and r.skills.rolling_through(r,m):return x
	var gap:float=r.BODY_HALF+(m.bell_front_half if toward*m.face>0. else m.bell_back_half)
	return move_toward(m.x,x,maxf(0.,absf(toward)-gap))

static func _arc(r,m:Dictionary,n:Dictionary) -> void:
	n.vy=minf(n.vy+hop.G,8.25)
	var dest:float=m.y+n.vy
	if n.wait>0:n.wait-=1
	else:
		var x:float=sweep(r,m,n.dx,dest)
		if absf(x-m.x-n.dx)>.03:n.dx=0.
		m.x=x
	var chosen:=-1
	# Do not drop the caller's broad stance through a lip when its approach
	# is interrupted by the player just before landing.
	var foot:float=HALF-EPS if m.kind=="ruin_caller" else hop.FOOT
	for i:int in r._terrain_at(m.x):
		var t:Dictionary=r.platforms[i]
		if t.lane!=m.lane or t.kind=="rescue" or not hop._live(t,r.clock):continue
		if n.vy<0.:
			if m.x+HALF<=t.x0+EPS or m.x-HALF>=t.x1-EPS:continue
			var limit:float=t.y+hop._depth(t)+hop.HEIGHT
			if m.y>=limit-EPS and dest<limit:dest=limit;n.vy=0.
		elif t.kind!="ceiling" and m.x+foot>t.x0 and m.x-foot<t.x1 and m.y<=t.get("previous_y",t.y)+EPS and dest>=t.y-EPS:
			chosen=i;dest=t.y
	m.y=dest
	if chosen>=0:_attach(m,n,r.platforms[chosen],chosen)
	elif m.y>n.launch+135.:m.hp=0. # no standing in the void or snapping back across a pit

static func _move(r,m:Dictionary,n:Dictionary,to:Vector2,speed:float=STEP) -> void:
	var dir:=signf(to.x-m.x)
	m.vx=0.
	if dir==0.:return
	m.face=int(dir)
	var t:Dictionary=r.platforms[n.pad]
	var edge:float=t.x1-HALF if dir>0 else t.x0+HALF
	var next:=move_toward(m.x,to.x,speed)
	if dir*(next-edge)>EPS:
		if dir*(edge-m.x)>EPS:next=edge
		elif hop!=null and r.clock>=n.retry:
			n.retry=r.clock+9
			# Only at a real lip. Leaper's analytic solver checks the entire arc,
			# including headroom, closed gates and the predicted landing surface.
			var a:Vector3=hop._plan(r,m,to,true,0)
			if a.z==0.:return
			n.dx=a.x;n.vy=a.y;n.wait=roundi(a.z)-1;n.launch=m.y;n.pad=-1
			_arc(r,m,n)
			return
		else:return
	if hop!=null:m.x=sweep(r,m,next-m.x,m.y)
	elif not r.data.has("doors") and not r.data.has("shaft_wall") and not r.wall_between(m.x,next,m.y-16.):
		if r.enemy_blocks(m,r.p.y):next=clampf(r.stop_at_body(m.x,next,r.p.x,int(r.p.face)),minf(m.x,next),maxf(m.x,next))
		m.x=next

static func _fly(r,m:Dictionary,to:Vector2) -> void:
	var x:=move_toward(m.x,to.x,1.85)
	var y:=move_toward(m.y,to.y,1.4)
	if absf(x-m.x)>EPS:m.face=1 if x>m.x else -1
	if hop==null or hop._closed(r,m.x,x,y):return
	# A descending flyer must slide over the bank before losing height,
	# rather than getting pinned inside the ground on the trip home.
	for i:int in r._terrain_at(m.x):
		var t:Dictionary=r.platforms[i]
		if t.lane!=m.lane or t.kind=="rescue" or not hop._live(t,r.clock):continue
		if m.x+5.<=t.x0 or m.x-5.>=t.x1:continue
		if m.y+3.<=t.y+EPS:y=minf(y,t.y-3.)
		elif m.y-17.>=t.y+hop._depth(t)-EPS:y=maxf(y,t.y+hop._depth(t)+17.)
	for i:int in r._terrain_at(x):
		var t:Dictionary=r.platforms[i]
		if t.lane!=m.lane or t.kind=="rescue" or not hop._live(t,r.clock):continue
		if x+5.>t.x0 and x-5.<t.x1 and y+3.>t.y+EPS and y-17.<t.y+hop._depth(t)-EPS:x=m.x
	m.x=x;m.y=y

static func _native(r,m:Dictionary,n:Dictionary) -> bool:
	# Re-enter exactly once under a local rail while the native stun/strike
	# timers run. The original patrol stays unchanged outside this call.
	var a:float=m.minx
	var b:float=m.maxx
	m.minx=m.x;m.maxx=m.x
	if n.pad>=0:
		var t:Dictionary=r.platforms[n.pad]
		m.minx=minf(m.x,t.x0+HALF);m.maxx=maxf(m.x,t.x1-HALF)
	elif n.pad==-3:
		m.minx=20.;m.maxx=float(r.data.length)-20.
	n.busy=true
	var actor:=_scout(m.kind)
	if actor!=null:actor.step(r,m)
	else:r.step_enemy(m)
	n.busy=false
	# A native charge may cross a seam; the next rally step must not
	# reattach to its old tile and fall back through the bank.
	if n.pad>=0 and m.kind in ["ruin_ram","ruin_archer"]:
		var id:=_pad(r,m)
		if id>=0 and id!=n.pad:_attach(m,n,r.platforms[id],id)
	m.minx=a;m.maxx=b
	return true

static func _scout(kind:String)->Script:
	if kind not in ["ruin_archer","ruin_ram"]:return null
	if not scouts.has(kind):
		var path:String=ROOT+kind+".gd"
		if not ResourceLoader.exists(path):return null
		scouts[kind]=load(path)
	return scouts[kind]

# Detection belongs to the individual, not the caller. Prefer the real
# actor's range and height checks and add the gate for pre-gate enemies.
static func _sees(r,m:Dictionary) -> bool:
	if hop==null or r.p.hp<=0 or r.p.lane!=m.lane:return false
	var front:float=(r.p.x-m.x)*m.face
	if front<=0. or hop._closed(r,m.x,r.p.x,maxf(m.y,r.p.y)):return false
	match m.kind:
		"ruin_leaper","ruin_caller":return hop.sees(r,m)
		"ruin_archer","ruin_ram":
			# An isolated caller trial need not install other trial actors.
			var actor:=_scout(m.kind)
			return actor!=null and actor.sees(r,m)
		"blade_pursuer":return PURSUER.sees(r,m)
		"stormflyer":
			# No public sees() on this actor. Probe only the idle decision,
			# never the damage path, with exactly its current hover phase.
			if front>80. or hop._blocked(r,m,r.p.x,r.p.y):return false
			var probe:=m.duplicate()
			probe.mode="patrol";probe.rest_y=m.y
			BAT.step(r,probe)
			return probe.mode=="windup"
		_:return r.enemy_spots_player(m)

static func _watch(m:Dictionary,n:Dictionary,tick:int) -> void:
	m.rally_phase="watch"
	n.arrival=tick
	# Alternate the first sweep of neighbouring sentries so that different
	# arrivals do not collapse into a single shared, synchronized animation.
	n.dir=n.get("side",1 if posmod(int(m.get("s",0)),2)==0 else -1)
	n.pause=tick+(1 if n.has("side") else 11)

static func _leap(r,m:Dictionary,n:Dictionary) -> bool:
	if hop==null:return _done(m)
	# Keep the leaper's jump/landing/strike exactly native. Only the patrol
	# envelope is local to this update; no respawn data is overwritten.
	if m.rally_phase=="pursuit":return _done(m)
	if m.rally_phase=="moving" and m.hunter_ground and absf(m.x-m.rally_x)<12. and absf(m.y-m.rally_y)<18.:
		_watch(m,n,r.clock)
	var lo:float=m.minx
	var hi:float=m.maxx
	var deadline:int=m.rally_until
	m.minx=maxf(20.,m.rally_x-WATCH)
	m.maxx=minf(r.data.length-20.,m.rally_x+WATCH)
	m.rally_active=m.rally_phase=="moving" and m.mode not in ["windup","strike","recover"]
	m.rally_until=maxi(deadline,r.clock+1)
	hop.step(r,m)
	m.minx=lo;m.maxx=hi;m.rally_until=deadline
	m.rally_active=true
	if m.hunter_alert:
		m.rally_phase="pursuit"
		_done(m)
	return true

static func _patrol(r,m:Dictionary,n:Dictionary,to:Vector2,flying:bool) -> void:
	if r.clock<n.pause:return
	var x:float=to.x+WATCH*n.dir
	if n.has("side") and n.dir!=n.side:x=to.x+5.5*n.side
	var last:float=m.x
	if flying:
		_fly(r,m,Vector2(move_toward(m.x,x,.78),to.y+3.2*sin(m.phase*.085)))
	else:
		var t:Dictionary=r.platforms[n.pad]
		x=clampf(x,minf(m.x,t.x0+HALF),maxf(m.x,t.x1-HALF))
		_move(r,m,n,Vector2(x,m.y),.57)
	if absf(m.x-x)<.02 or absf(m.x-last)<.001:
		n.dir=-n.dir
		n.pause=r.clock+12

static func _spot(r,m:Dictionary)->void:
	if m.rally_phase=="pursuit" or not (m.get("hunter_alert",false) or _sees(r,m)):return
	m.rally_phase="pursuit"
	m.hunter_alert=true
	if m.kind=="ruin_caller":
		# No recursive roar. This sentry must earn its own pursuit window.
		m.bell_joined=r.clock;m.bell_chase_ticks=0

static func step_rally(r,m:Dictionary) -> bool:
	if not m.get("rally_active",false):return false
	if m.hp<=0.:return _done(m)
	var n:Dictionary=m.rally_nav
	if n.get("busy",false):return false
	# Daze, recoil and committed strikes still run below. They must not
	# erase sight already gained before a turn or support transition.
	_spot(r,m)
	var handled:=_rally_tick(r,m,n)
	if m.hp>0. and m.get("rally_active",false):_spot(r,m)
	return handled

static func _rally_tick(r,m:Dictionary,n:Dictionary)->bool:
	if m.kind=="ruin_leaper":return _leap(r,m,n)
	var flying:bool=m.kind=="stormflyer"
	var hard:bool=int(m.get("legacy_stun",0))>0 or r.melee_push_pending(m) or m.mode not in ["patrol","idle","walk","arch_idle","arch_retreat","roam"]
	if n.pad==-2:
		if hard or not m.get("hunter_ground",true):
			return false
		if not flying:
			var i:=_pad(r,m)
			if i<0:
				# Between falling/landing samples: keep the assignment and
				# carry out terrain-aware gravity rather than restoring patrol.
				n.pad=-1;n.launch=m.y;n.vy=float(m.get("vy",0.))
				n.dx=0.;n.wait=0
			else:_attach(m,n,r.platforms[i],i)
		else:n.pad=-3
	var old:float=m.x
	if n.pad>=0 and hop!=null:
		var pad:Dictionary=r.platforms[n.pad]
		if not hop._live(pad,r.clock):
			n.pad=-1;n.vy=0.;n.dx=0.;n.wait=0;n.launch=m.y
		elif pad.kind=="moving":
			m.x=sweep(r,m,pad.x0-n.ax,pad.y)
			_attach(m,n,pad,n.pad)
	if m.kind=="ruin_caller":m.bell_nav=n
	if hard:
		if n.pad==-1:
			# A hit cannot run both the native actor's floor snap and our arc.
			# Finish the descent; let native recoil take over once supported.
			m.flash=maxi(0,m.flash-1)
			if m.get("legacy_stun",0)>0:m.legacy_stun-=1
			_arc(r,m,n)
		else:_native(r,m,n)
		m.vx=m.x-old
		return true
	var target:=Vector2(m.rally_x,m.rally_y-(20. if flying else 0.))
	var chasing:bool=m.rally_phase=="pursuit"
	if n.pad!=-1:
		if chasing and m.kind in ["blade_pursuer","ruin_caller"]:
			# These actors have a permanent native chase, including jumping.
			m.hunter_ground=true
			if m.kind=="ruin_caller":m.bell_nav=n
			return _done(m)
		if chasing:
			if r.p.hp<=0 or r.p.lane!=m.lane:
				m.vx=0.
				return true
			target=Vector2(r.p.x,r.p.y-(20. if flying else 0.))
			var dx:float=target.x-m.x
			if absf(dx)>EPS:m.face=1 if dx>0. else -1
			if (m.kind!="unfaced" or absf(dx)<=25.) and _sees(r,m):
				if flying:m.rest_y=m.y
				return _native(r,m,n)
		elif m.rally_phase=="moving" and absf(m.x-target.x)<5. and absf(m.y-target.y)<2.:
			_watch(m,n,r.clock)
	m.age+=1;m.phase+=1;m.flash=maxi(0,m.flash-1)
	if m.kind=="ruin_archer":
		m.arch_cooldown=maxi(0,int(m.arch_cooldown)-1)
		m.mode="patrol";m.arch_turn=false
	if n.pad==-1:_arc(r,m,n)
	elif m.rally_phase=="watch":_patrol(r,m,n,target,flying)
	elif flying:_fly(r,m,target)
	else:_move(r,m,n,target,PURSUER.CHASE if chasing else STEP)
	m.vx=m.x-old
	var travel:=absf(float(m.vx))
	match m.kind:
		"ruin_archer":m.arch_gait=float(m.get("arch_gait",0.))+travel
		"ruin_ram":m.ram_gait=float(m.get("ram_gait",0.))+travel
		"ruin_caller":
			m.bell_stride=float(m.get("bell_stride",0.))+travel
			if m.bell_stride>=17.:
				m.bell_stride-=17.
				m.bell_steps=int(m.get("bell_steps",0))+1
	return true

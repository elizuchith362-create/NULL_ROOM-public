extends RefCounted
## 袭击者 · The split-reed mask. Movement consists only of grounded coils
## and committed ballistic hops. Y grows down; all distances are game pixels.
const ID := "ruin_leaper"
const DEFEAT: int = 22
const FENCE = preload("res://minigames/dark_ruins/game/fencing.gd")
const SIGHT := 4.0 * FENCE.SIGHT_CELL
const HEIGHT := 30.0
const HALF := 6.8
const FOOT := 4.2
const EPS := .015
# This historical G and solver are for *other* actors borrowing a rally step only.
const G := .37
const SPEED := 3.85
const MAX_SPAN := 78.0
const COIL := 10
const REST := 8
const WIND := 17
const REACH := 27.0
const APEX_LIMIT := 50.5
const SFX := {"reed_lift": -1.5, "reed_set": -1., "reed_coil": .2, "reed_rake": 1.2}
const ART := "res://minigames/dark_ruins/art/painted/ruin_leaper.res"
const PIN := Vector2(108, 205) / Vector2(272, 216)
const CELL_HEIGHT := 40.5 # 216 atlas pixels at 0.1875 game pixels per texel.

static func spawn(x:float, y:float, lo:float, hi:float, face:int) -> Dictionary:
	return {"kind": ID, "x": x, "y": y, "lane": 0, "minx": lo, "maxx": hi,
		"face": 1 if face >= 0 else -1, "hp": 4., "phase": 0, "age": 0, "mode": "patrol",
		"vx": 0., "vy": 0., "spent": false, "exposed": false, "impact": "", "flash": 0,
		"recoil": 0., "chase": 0, "hunter_alert": false, "hunter_ground": true, "death_age": 0}

static func _closed(r, a:float, b:float, feet:float) -> bool:
	var wall:Dictionary = r.data.get("shaft_wall", {})
	if not wall.is_empty() and feet <= wall.sill and a >= wall.x and b < wall.x: return true
	if not r.data.has("doors"): return false
	var open:Dictionary = r.data.get("open_doors", {})
	for door:Dictionary in r.data.doors:
		if open.get(str(door.id), open.get(door.id, false)): continue
		if feet <= door.y - door.h - 2.: continue
		if minf(a,b) < door.x+7. and maxf(a,b) > door.x-7.: return true
	return false

static func _live(tile:Dictionary, tick:int) -> bool:
	if not tile.has("crack_tick"): return true
	var age := tick-int(tile.crack_tick)
	return age < 29 or age >= 175

static func _depth(tile:Dictionary) -> float:
	if tile.kind == "floor" and not tile.has("flight"): return INF
	return float(tile.get("thickness",tile.get("rim_depth",23. if tile.kind in ["floor","ceiling"] else 5.25)))

static func _blocked(r, m:Dictionary, x:float, y:float) -> bool:
	var eye := minf(m.y,y)-16.
	if _closed(r,m.x,x,maxf(m.y,y)): return true
	# The look ray is local, not an all-terrain raycast.
	for id:int in r._terrain_at((m.x+x)*.5):
		var t:Dictionary=r.platforms[id]
		if t.lane != m.lane or t.kind not in ["floor","ceiling"]: continue
		if t.x1 <= minf(m.x,x) or t.x0 >= maxf(m.x,x): continue
		if t.y < eye and eye < t.y+_depth(t): return true
	return false

static func sees(r,m:Dictionary) -> bool:
	var ahead:float = (r.p.x-m.x)*m.face
	return r.p.hp > 0 and r.p.lane == m.lane and ahead > 0. and ahead <= SIGHT and absf(m.y-r.p.y) < 27. and not _blocked(r,m,r.p.x,r.p.y)

static func _surface(m:Dictionary, tile:Dictionary, tick:int) -> bool:
	return tile.lane == m.lane and tile.kind not in ["rescue","ceiling"] and _live(tile,tick)

static func _attach(m:Dictionary,tile:Dictionary,id:int) -> void:
	m.leap_pad=id
	m.pad_x=tile.x0
	m.pad_y=tile.y
	m.hunter_ground=true
	m.y=tile.y
	m.vy=0.
	m.leap_speed=0.

static func _start(r,m:Dictionary) -> void:
	m.hunter_ground=false
	m.leap_pad=-1
	m.leap_speed=0.
	m.leap_wait=0
	m.air_age=0
	m.vy=0.
	m.origin_y=m.y
	m.death_age=0
	m.hunter_alert=bool(m.get("hunter_alert",false))
	for i:int in r._terrain_at(m.x):
		var t:Dictionary=r.platforms[i]
		if _surface(m,t,r.clock) and t.x0 < m.x+FOOT and m.x-FOOT < t.x1 and absf(t.y-m.y)<.1:
			_attach(m,t,i)
			return

static func _pose(m:Dictionary,mode:String) -> void:
	m.mode=mode
	m.age=0

static func _emit(r,m:Dictionary,key:String) -> void:
	m.reed_cue=key
	m.reed_clock=r.clock
	m.reed_serial=int(m.get("reed_serial",0))+1

static func _wave(tile:Dictionary,tick:int) -> float:
	return float(tile.amp)*sin(TAU*float(tick)/float(tile.period)+float(tile.phase))

# For any x interval occupied by a slab, the flight is convex in screen Y.
# Its deepest point is an endpoint, its highest point the clamped vertex.
# Test those three extrema rather than ray marching the whole level.
static func _clear_arc(r,m:Dictionary,options:Array,dx:float,dy:float,n:int,delay:int) -> bool:
	var speed := dx/float(n-delay)
	var slope := dy/float(n)-G*.5*n
	var end_x:float = m.x+dx
	var lo := minf(m.x,end_x)-HALF
	var hi := maxf(m.x,end_x)+HALF
	if _closed(r,m.x,end_x,maxf(m.y,m.y+dy)): return false
	for i:int in options:
		var t:Dictionary = r.platforms[i]
		if t.lane!=m.lane or t.kind=="rescue" or not _live(t,r.clock):continue
		if t.kind=="moving":continue # swept against its actual pose below
		if t.x0>=hi-EPS or t.x1<=lo+EPS: continue
		var ta:float=(t.x0-HALF-m.x)/speed
		var tb:float=(t.x1+HALF-m.x)/speed
		var first:=minf(ta,tb)
		var last:=maxf(ta,tb)
		first=0. if first < -EPS else minf(float(n),maxf(0.,first)+delay)
		last=clampf(last+delay,0.,float(n))
		var deepest:=maxf(first*(slope+.5*G*first),last*(slope+.5*G*last))
		if m.y+deepest <= t.y+EPS:continue
		var peak:=clampf(-slope/G,first,last)
		if m.y+peak*(slope+.5*G*peak)-HEIGHT >= t.y+_depth(t)-EPS:continue
		return false
	return true

static func _plan(r,m:Dictionary,goal:Vector2,chasing:bool,lead:int=COIL-1) -> Vector3:
	if m.get("kind","")==ID:
		var actor:=m
		if not actor.has("leap_pad"):
			actor=m.duplicate()
			_start(r,actor)
		if not actor.hunter_ground:return Vector3.ZERO
		return _plan_player(r,actor,goal,chasing,lead)
	# Non-leaper rally locomotion is deliberately left compatible with its legacy integrator.
	# A nonzero z encodes lateral delay + 1. No x/y changes on planning.
	var dir:=int(m.face)
	var stride:=MAX_SPAN if chasing else 27.
	var aim:=clampf((goal.x-m.x)*dir,0.,stride)
	var options:Array=r._terrain_at(m.x+dir*stride*.5)
	var best:=Vector3.ZERO
	var cost:=INF
	for i:int in options:
		var pad:Dictionary=r.platforms[i]
		if not _surface(m,pad,r.clock) or pad.x1-pad.x0 < HALF*2.:continue
		if not chasing and (pad.x0>m.maxx or pad.x1<m.minx):continue
		var dynamic:bool=pad.kind=="moving"
		var near:float=pad.x0+HALF
		var far:float=pad.x1-HALF
		if not chasing:
			near=maxf(near,m.minx)
			far=minf(far,m.maxx)
		if near>far:continue
		# The three lower arcs permit small skips under shallow eaves.
		for n:int in ([22,28,32,19,17,16,12,9] if chasing else [15,12,9]):
			var eta:int=r.clock+lead+n
			if not _live(pad,eta):continue
			var slide:=0.
			var dy:float=pad.y-m.y
			if dynamic:
				var wave:=_wave(pad,eta)
				if pad.vertical:dy=pad.home_y+wave-m.y
				else:slide=pad.home_x0+wave-pad.x0
			if dy < -48. or dy > 68.:continue
			var slope:=dy/float(n)-.5*G*n
			if slope+G*n <= .3 or slope >= 0. or slope*slope/(2.*G)>APEX_LIMIT:continue
			var requested:float=m.x+dir*minf(aim,SPEED*n)
			var dx:float=clampf(requested,near+slide,far+slide)-m.x
			if dir*dx < .1 or absf(dx)>minf(stride,SPEED*n)+EPS:continue
			# The last few pixels before a broad chasm need a short toe hop,
			# not a full-height leap on the spot or a permanent standstill.
			if dir*dx<3. and (not chasing or n!=9 or aim<12.):continue
			var score:float=absf(goal.x-(m.x+dx))+absf(goal.y-(m.y+dy))*.86+absf(n-(22. if chasing else 15.))*.23
			if score>=cost:continue
			var delay:=0
			if dy < -EPS:
				# Rise first beside a step; never snap Y onto it or go through its side.
				var room:float=(pad.x0-m.x if dir>0 else m.x-pad.x1)-HALF
				if room< -EPS:continue
				room=maxf(0.,room)
				var up:=(-slope-sqrt(maxf(0.,slope*slope+2.*G*dy)))/G
				if room<absf(dx):
					delay=maxi(0,ceili((absf(dx)*up-room*n)/(absf(dx)-room)))
				if delay>=n:continue
				# A stop right against the wall spends a few beats lifting
				# vertically. Reach the nearer lip instead of requesting
				# impossible lateral speed for the remaining part of the arc.
				if absf(dx)>SPEED*(n-delay):
					dx=dir*SPEED*(n-delay)
					if m.x+dx<near+slide-EPS or m.x+dx>far+slide+EPS:continue
					score=absf(goal.x-(m.x+dx))+absf(goal.y-(m.y+dy))*.86+absf(n-(22. if chasing else 15.))*.23
				score+=delay*.08
				if score>=cost:continue
			if not _clear_arc(r,m,options,dx,dy,n,delay):continue
			cost=score
			best=Vector3(dx/float(n-delay),slope-.5*G,delay+1)
	return best

# Leaper moves on the same two discrete Run.step trajectories as a real
# Jump press released on the next tick, or one held through ascent. Neither
# the range nor the destination changes vertical impulse. Ordinary *other*
# rally members keep their old arc resolver above; they are not leapers.
const LIFT_OFF := .02
const RELEASE_VY := -1.95
const FALL_GAIN := 1.23
const TERMINAL := 8.1
const LAND_EPS := .0001
const MAX_DROP := 68.
static var _tracks:Array[Dictionary]=[]

static func _vertical(r,vy:float,tap:bool,tick:int)->float:
	if tap and tick==2 and vy<RELEASE_VY:vy=RELEASE_VY
	return vy+r.G if vy<0. else minf(TERMINAL,vy+r.G*FALL_GAIN)

static func _track(r,tap:bool)->Dictionary:
	var y:=PackedFloat64Array([-LIFT_OFF])
	var vy:float=r.START_JUMP
	var apex:=0
	var level_ticks:=0
	while y[-1]<MAX_DROP:
		vy=_vertical(r,vy,tap,y.size())
		if vy<0.:apex=y.size()
		y.append(y[-1]+vy)
		if not level_ticks and y[-1]>=-LAND_EPS:level_ticks=y.size()-1
	return {"y":y,"apex":apex,"tap":tap,"flat":level_ticks}

static func _prime(r)->void:
	if not _tracks.is_empty():return
	_tracks.append(_track(r,true))
	_tracks.append(_track(r,false))

# A body must fit between solids for the entire occupied X interval. The
# launch, release and apex are sampled strictly at integer simulation ticks.
# A static slab needs just its two extreme ticks and the clamped apex;
# translating decks use their predicted pose, not today's static bounds.
static func _fits(r,m:Dictionary,options:Array,track:Dictionary,dx:float,dy:float,n:int,wait:int,lead:int)->bool:
	var v:=dx/float(n-wait)
	var end:float=m.x+dx
	var low:=minf(m.x,end)-HALF
	var high:=maxf(m.x,end)+HALF
	var y:PackedFloat64Array=track.y
	if _closed(r,m.x,end,maxf(m.y,m.y+dy)):return false
	for id:int in options:
		var t:Dictionary=r.platforms[id]
		if t.lane!=m.lane or t.kind=="rescue":continue
		if t.kind=="moving" or t.has("crack_tick"):
			var moving:bool=t.kind=="moving"
			var stroke:float=t.amp if moving else 0.
			if t.x0-2.*stroke>high or t.x1+2.*stroke<low:continue
			for j in range(1,n+1):
				var tick:int=r.clock+lead+j
				if not _live(t,tick):continue
				var x:float=m.x+v*maxi(0,j-wait)
				var wave:=_wave(t,tick) if moving else 0.
				var slide:=wave if moving and not t.vertical else 0.
				var a:float=t.home_x0+slide if moving else t.x0
				var b:float=t.home_x1+slide if moving else t.x1
				if x+HALF<=a+EPS or x-HALF>=b-EPS:continue
				var slab:float=t.home_y+wave if moving and t.vertical else t.y
				var foot:float=m.y+(dy if j==n else y[j])
				if foot>slab+EPS and foot-HEIGHT<slab+_depth(t)-EPS:return false
			continue
		if t.x0>=high-EPS or t.x1<=low+EPS:continue
		var a:float=(t.x0-HALF+EPS-m.x)/v
		var b:float=(t.x1+HALF-EPS-m.x)/v
		var start:=minf(a,b)
		var first:=0 if start<0. else floori(start)+1+wait
		var last:=mini(n,ceili(maxf(a,b))-1+wait)
		if last<first:continue
		var deep:float=m.y+maxf(y[first],dy if last==n else y[last])
		if deep<=t.y+EPS:continue
		var top:float=m.y+minf(y[clampi(track.apex,first,last)],dy if last==n else y[last])
		if top-HEIGHT<t.y+_depth(t)-EPS:return false
	return true

static func _landing_tick(r,m:Dictionary,pad:Dictionary,track:Dictionary,lead:int)->int:
	var y:PackedFloat64Array=track.y
	var lift:bool=pad.kind=="moving" and pad.vertical
	var dy:float=pad.y-m.y
	if not lift and (dy<y[track.apex]-LAND_EPS or dy>MAX_DROP):return 0
	var prev:float=pad.home_y+_wave(pad,r.clock+lead+track.apex)-m.y if lift else dy
	for n in range(track.apex+1,y.size()):
		if lift:dy=pad.home_y+_wave(pad,r.clock+lead+n)-m.y
		if y[n]>=dy-LAND_EPS:
			return n if y[n-1]<=prev+LAND_EPS and dy<=MAX_DROP and _live(pad,r.clock+lead+n) else 0
		prev=dy
	return 0

static func _plan_player(r,m:Dictionary,goal:Vector2,chasing:bool,lead:int)->Vector3:
	# abs(z)-1 = grounded lateral delay, negative z = release on tick 2.
	# The zero vector means wait safely. Navigation leaps must bridge
	# a gap or climb a bank; a far-away player alone does not qualify.
	_prime(r)
	var dir:=int(m.face)
	var stride:=MAX_SPAN if chasing else 27.
	var aim:=clampf((goal.x-m.x)*dir,0.,stride)
	var options:Array=r._terrain_at(m.x+dir*stride*.5)
	var from:Dictionary=r.platforms[m.leap_pad]
	var rim:float=from.x1 if dir>0 else from.x0
	var best:=Vector3.ZERO
	var cost:=INF
	for i:int in options:
		var pad:Dictionary=r.platforms[i]
		if not _surface(m,pad,r.clock) or pad.x1-pad.x0<HALF*2.:continue
		var moving:bool=pad.kind=="moving"
		var margin:float=2.*pad.amp if moving and not pad.vertical else 0.
		var edge:float=pad.x0 if dir>0 else pad.x1
		if (edge-m.x)*dir+HALF>stride+margin+EPS:continue
		if (m.x-(pad.x1 if dir>0 else pad.x0))*dir+HALF>margin+EPS:continue
		var approach:=false
		for track:Dictionary in _tracks:
			var tap:bool=track.tap
			if not tap and (not chasing or i==m.leap_pad or approach):break
			var n:=_landing_tick(r,m,pad,track,lead)
			if n==0:continue
			var wave:=_wave(pad,r.clock+lead+n) if moving else 0.
			var dy:float=(pad.home_y+wave if moving and pad.vertical else pad.y)-m.y
			var slide:float=pad.home_x0+wave-pad.x0 if moving and not pad.vertical else 0.
			var gap:float=(edge+slide-rim)*dir
			# A narrow break should not trigger a high leap just because
			# we first saw it from far away. Approach its lip on a tap.
			if tap and pad.kind=="floor" and from.kind=="floor" and i!=m.leap_pad:
				approach=gap>=-EPS and gap+2.*HALF<=SPEED*n+EPS and (rim-m.x)*dir>HALF+.1
			if not tap and gap<=EPS and dy>=-EPS:continue
			var near:float=pad.x0+slide+HALF
			var far:float=pad.x1+slide-HALF
			if not chasing:
				near=maxf(near,m.minx)
				far=minf(far,m.maxx)
			if near>far:continue
			var requested:float=m.x+dir*minf(aim,SPEED*n)
			var dx:float=clampf(requested,near,far)-m.x
			if dir*dx<.1 or absf(dx)>minf(stride,SPEED*n)+EPS:continue
			if dir*dx<3. and (not chasing or not tap or aim<12.):continue
			var wait:=0
			if dy< -EPS:
				var room:float=(edge+slide-m.x)*dir-HALF
				if room< -EPS:continue
				room=maxf(0.,room)
				# At a tall face, leave X still only until the feet really
				# clear the lip. Never lift or bend the trajectory to fit.
				var y:PackedFloat64Array=track.y
				var up:=1
				while up<n and y[up]>dy+EPS:up+=1
				if room<absf(dx):
					wait=maxi(0,ceili((absf(dx)*(up-1)-room*n)/(absf(dx)-room)))
				if wait>=n:continue
				if absf(dx)>SPEED*(n-wait):
					dx=dir*SPEED*(n-wait)
					# At the exact apex there may be only two clear ticks.
					# Accept a planted sole with its centre *inside* a static
					# bank, never a dangling toe or a narrower moving target.
					var inset:=HALF-.5 if pad.kind=="floor" and chasing else 0.
					if m.x+dx<near-inset-EPS or m.x+dx>far+inset+EPS:continue
			var score:=absf(goal.x-(m.x+dx))+.86*absf(goal.y-(m.y+dy))+.08*wait
			if not tap:score+=1.5
			if score>=cost:break
			if not _fits(r,m,options,track,dx,dy,n,wait,lead):continue
			cost=score
			best=Vector3(dx/float(n-wait),float(r.START_JUMP),-(wait+1) if tap else wait+1)
			break
	return best

# The live pass always wins over the forecast: it handles a player stepping
# into a committed jump, moving decks, a newly closed gate and interrupted AI.
static func _sweep_x(r,m:Dictionary,dx:float,feet:float) -> float:
	if absf(dx)<.00001:return m.x
	var x:=clampf(m.x+dx,20.,float(r.data.length)-20.)
	if _closed(r,m.x,x,feet):return m.x
	if m.hp>0. and r.p.hp>0. and m.lane==r.p.lane and feet>r.p.y-r.HERO_HEIGHT+.01 and feet-HEIGHT<r.p.y-.01:
		if r.skills==null or not r.skills.rolling_through(r,m):
			x=clampf(r.stop_at_body(m.x,x,r.p.x,int(r.p.face)),minf(m.x,x),maxf(m.x,x))
	for i:int in r._terrain_at(x):
		var t:Dictionary=r.platforms[i]
		if t.lane!=m.lane or t.kind=="rescue" or not _live(t,r.clock):continue
		if feet <= t.y+EPS or feet-HEIGHT >= t.y+_depth(t)-EPS:continue
		if dx>0. and m.x+HALF<=t.x0+EPS:x=minf(x,t.x0-HALF)
		if dx<0. and m.x-HALF>=t.x1-EPS:x=maxf(x,t.x1+HALF)
	return x

static func _air(r,m:Dictionary) -> void:
	m.air_age+=1
	m.vy=_vertical(r,m.vy,m.get("tap_arc",false),m.air_age)
	var next_y:float=m.y+m.vy
	var dx:float=0.
	if m.leap_wait>0:m.leap_wait-=1
	else:dx=m.leap_speed
	var next_x:=_sweep_x(r,m,dx,next_y)
	if absf(next_x-m.x-dx)>.03:m.leap_speed=0.
	m.x=next_x
	var floor_id:=-1
	var rescue:=false
	for i:int in r._terrain_at(next_x):
		var tile:Dictionary=r.platforms[i]
		if tile.lane!=m.lane or not _live(tile,r.clock):continue
		var prev_y:float=tile.get("previous_y",tile.y)
		if m.vy<0.:
			if tile.kind=="rescue" or next_x+HALF<=tile.x0+EPS or next_x-HALF>=tile.x1-EPS:continue
			var bottom:float=tile.y+_depth(tile)+HEIGHT
			if m.y>=bottom-EPS and next_y<bottom:
				next_y=bottom
				m.vy=0.
			continue
		if tile.kind=="ceiling" or next_x+FOOT<=tile.x0 or next_x-FOOT>=tile.x1:continue
		if m.y>prev_y+LAND_EPS or next_y<tile.y-LAND_EPS: continue
		if tile.kind=="rescue":
			rescue=true
			continue
		floor_id=i
		next_y=tile.y
	m.y=next_y
	if floor_id>=0:
		_attach(m,r.platforms[floor_id],floor_id)
		if m.hp>0.:
			_emit(r,m,"reed_set")
			if m.mode!="stagger":_pose(m,"settle")
	elif rescue or next_y>m.origin_y+135.:
		# A lost footing is a real fall, not an invisible rescue snap.
		m.hp=0.
		m.death_age=DEFEAT

static func _carry(r,m:Dictionary) -> void:
	var tile:Dictionary=r.platforms[m.leap_pad]
	if not _live(tile,r.clock):
		m.hunter_ground=false
		m.air_age=0
		m.origin_y=m.y
		m.leap_wait=0
		m.leap_speed=0.
		_pose(m,"leap")
		return
	if tile.kind!="moving":return
	m.x=_sweep_x(r,m,tile.x0-m.pad_x,tile.y)
	_attach(m,tile,m.leap_pad)

static func _push(r,m:Dictionary) -> void:
	var force:float=m.recoil
	m.recoil*=.63
	if r.melee_push_pending(m):
		var j:=int(m.shove_tick)
		force=float(m.shove_px)*float(r.SHOVE_EASE[j])
		m.shove_tick=j+1
		if m.shove_tick>=r.SHOVE_EASE.size():
			m.erase("shove_px");m.erase("shove_tick")
	if absf(force)<.005:return
	var x:=_sweep_x(r,m,force,m.y)
	var tile:Dictionary=r.platforms[m.leap_pad]
	m.x=clampf(x,float(tile.x0)+.1,float(tile.x1)-.1)

static func _rally(r,m:Dictionary) -> bool:
	if not m.get("rally_active",false):return false
	if m.hunter_alert or r.clock>=int(m.get("rally_until",0)) or (absf(m.x-m.rally_x)<12. and absf(m.y-m.rally_y)<18. and m.hunter_ground):
		m.rally_active=false
		return false
	return true

# A closing tap is a *shorter* version of a safe, level pursuit hop.
# First solve the terrain with the usual timing. Never turn a bank, a
# ledge-to-ledge jump, a lift transfer or a rally command into a feint.
const CLOSE_LIMIT := 66.
const CLOSE_MIN_COIL := 4
const CLOSE_STOP := 21.
static func _closing_tap(r,m:Dictionary,arc:Vector3,normal:int)->Vector2:
	if arc.z!=-1. or not r.p.ground or r.support!=m.leap_pad:return Vector2.ZERO
	var distance:float=(r.p.x-m.x)*m.face
	if distance<=REACH-3. or distance>=CLOSE_LIMIT:return Vector2.ZERO
	if r.p.hp<=0 or m.lane!=r.p.lane or absf(r.p.y-m.y)>EPS:return Vector2.ZERO
	var base:Dictionary=r.platforms[m.leap_pad]
	if base.kind=="moving" or base.get("fragile",false) or base.has("crack_tick"):return Vector2.ZERO
	var n:int=_tracks[0].flat
	var prior:float=arc.x*m.face*n
	var end:float=m.x+m.face*prior
	if minf(end,m.x)<base.x0+HALF-EPS or maxf(end,m.x)>base.x1-HALF+EPS:return Vector2.ZERO
	if _blocked(r,m,r.p.x,r.p.y):return Vector2.ZERO
	# Turn the same three compression cels over faster, never skip them.
	# Ease the standoff from 21px back to the usual 16px at 66px.
	var u:=inverse_lerp(REACH-3.,CLOSE_LIMIT,distance)
	var coil:=roundi(lerpf(CLOSE_MIN_COIL,normal,u))
	var gap:=lerpf(CLOSE_STOP,16.,u*u)
	var pace:=clampf(float(r.p.vx)*m.face,0.,r.SPEED)
	# If the target is fleeing, anticipate the next planted frame, not
	# a homing trajectory. Retain a full collision-width gap if it stops.
	if pace>0.:
		var plant:=REST+1
		gap=minf(gap,maxf(r.BODY_SEPARATION+1.2,REACH-3.25-pace*plant))
	var dx:float=minf(prior,distance-gap+pace*(coil+n-1))*m.face
	if absf(dx)<3.-EPS:return Vector2.ZERO
	# A shorter compression also advances the real takeoff tick. Recheck
	# the complete new sweep, including moving/temporarily broken slabs.
	if not _fits(r,m,r._terrain_at(m.x+dx*.5),_tracks[0],dx,0.,n,0,coil-1):return Vector2.ZERO
	return Vector2(dx/n,coil)

# Movement planning favours short hops on the flat. A committed player
# jump during a full pursuit coil can instead be met in the air. Wait
# for actual ascent (a tapped jump has already released on tick two);
# never read the input buffer, track after launch or deal contact damage.
static func _read_jump(r,m:Dictionary) -> void:
	if not m.get("read_jump",false) or r.p.ground or r.p.hp<=0. or r.p.lane!=m.lane:return
	var distance:float=(r.p.x-m.x)*m.face
	if distance<=REACH or distance>SIGHT or r.p.vx*m.face>EPS:return
	if r.p.vy>=RELEASE_VY or m.y-r.p.y<10. or m.y-r.p.y>HEIGHT:return
	m.read_jump=false
	var base:Dictionary=r.platforms[m.leap_pad]
	if base.kind=="moving" or base.get("fragile",false) or base.has("crack_tick"):return
	if _blocked(r,m,r.p.x,r.p.y):return
	# A blocked jump can land early anywhere along its path. Don't
	# exchange a transfer across a gap (or onto a lift) for a duel.
	var room:float=(base.x1-m.x if m.face>0 else m.x-base.x0)-HALF
	var span:=minf(room,minf(MAX_SPAN,distance))
	if span<SPEED*_tracks[0].flat-EPS:return
	var track:Dictionary=_tracks[1]
	var n:int=track.flat
	var dx:float=span*m.face
	var lead:int=m.coil_ticks-m.age-1
	if not _fits(r,m,r._terrain_at(m.x+dx*.5),track,dx,0.,n,0,lead):return
	m.arc=Vector3(dx/n,r.START_JUMP,1.)
	m.leap_target=Vector2(m.x+dx,m.y)
	m.intercept=true

static func _choose(r,m:Dictionary,rally:bool) -> void:
	var returning:bool= m.x<m.minx-EPS or m.x>m.maxx+EPS
	var active:bool=rally or m.hunter_alert or returning
	var goal:=Vector2(m.maxx if m.face>0 else m.minx, m.y)
	if rally:
		goal=Vector2(m.rally_x,m.rally_y)
	elif m.hunter_alert:
		var dx:float=r.p.x-m.x
		if absf(dx)>EPS:m.face=1 if dx>0. else -1
		if absf(dx)<=REACH-3. and absf(m.y-r.p.y)<17. and r.p.hp>0 and not _blocked(r,m,r.p.x,r.p.y):
			m.spent=false;m.exposed=false
			_pose(m,"windup")
			_emit(r,m,"reed_coil")
			return
		# Aim ahead once. Retreat speed predicts position, not jump cadence.
		var pace:=clampf(float(r.p.vx)*m.face,0.,r.SPEED) if r.p.ground else 0.
		_prime(r)
		var lead:int=COIL+_tracks[0].flat-1
		goal=Vector2(r.p.x+m.face*(pace*lead-16.),r.p.y)
	elif returning:
		goal=Vector2((m.minx+m.maxx)*.5,m.home_y)
	elif m.maxx-m.minx<6.:
		return
	elif absf(goal.x-m.x)<4.:
		m.face=-m.face
		goal.x=m.maxx if m.face>0 else m.minx
	if active and absf(goal.x-m.x)>EPS:m.face=1 if goal.x>m.x else -1
	# Only _closing_tap may shorten the windup, after checking the actual arc.
	var coil:int=COIL
	var arc:=_plan_player(r,m,goal,active,coil-1)
	if arc.z==0.:
		if not active:m.face=-m.face
		m.rest_until=r.clock+13
		return
	m.close_hop=false
	if m.hunter_alert and not rally:
		var closing:=_closing_tap(r,m,arc,coil)
		if closing.y>0.:
			arc.x=closing.x
			coil=int(closing.y)
			m.close_hop=true
			goal.x=m.x+arc.x*_tracks[0].flat
	m.intercept=false
	m.read_jump=m.hunter_alert and not rally and arc.z==-1. and (r.p.x-m.x)*m.face>=CLOSE_LIMIT
	m.arc=arc
	m.coil_ticks=coil
	m.leap_target=goal
	m.leap_chasing=active
	m.coil_rally=rally
	m.coil_alert=m.hunter_alert
	_pose(m,"coil")
	_read_jump(r,m)

static func _combat(r,m:Dictionary) -> void:
	match m.mode:
		"windup":
			if m.age>=WIND:
				_pose(m,"strike")
				_emit(r,m,"reed_rake")
		"strike":
			if not m.spent and m.age>=2 and m.age<=5:
				var dx:float=(r.p.x-m.x)*m.face
				if dx>=0. and dx<=REACH and FENCE.overlaps(m.y,22.,11.,r.p.y,26.,7.) and not _blocked(r,m,r.p.x,r.p.y):
					m.spent=r.melee_contact(m.x,m)
			if m.mode=="strike" and m.age>=8:
				_pose(m,"recover")
				m.exposed=not m.spent
		"recover":
			if m.age>=(29 if m.exposed else 20):
				m.exposed=false
				_pose(m,"patrol")

static func step(r,m:Dictionary) -> void:
	if not m.has("leap_pad"):
		m.home_y=m.y
		_start(r,m)
	var old_x:float=m.x
	m.phase+=1
	m.age+=1
	m.flash=maxi(0,int(m.flash)-1)
	if m.hunter_ground:_carry(r,m)
	if not m.hunter_alert and m.hp>0. and sees(r,m):m.hunter_alert=true
	var rally:=_rally(r,m)
	if m.hp<=0.:
		if not m.hunter_ground:_air(r,m)
		if m.hunter_ground:m.death_age=mini(DEFEAT,int(m.death_age)+1)
		m.vx=m.x-old_x
		return
	var stunned:bool=int(m.get("legacy_stun",0))>0
	if stunned:
		m.legacy_stun-=1
		if m.mode!="stagger":_pose(m,"stagger")
	if not m.hunter_ground:
		_air(r,m)
	elif stunned or m.mode=="stagger":
		_push(r,m)
		if not stunned and m.age>=12:
			m.exposed=false
			_pose(m,"settle")
	elif m.mode=="settle":
		if m.age>=REST:
			_pose(m,"patrol")
			m.rest_until=r.clock+(0 if m.hunter_alert or rally else 17)
	elif m.mode=="coil":
		_read_jump(r,m)
		if m.coil_rally!=rally or m.coil_alert!=m.hunter_alert:
			_pose(m,"patrol")
		elif m.age>=m.coil_ticks:
			# A lift may have moved our launch point during compression.
			# A replan still targets the frozen point, not the moving hero.
			if r.platforms[m.leap_pad].kind=="moving":
				m.arc=_plan_player(r,m,m.leap_target,m.leap_chasing,-1)
				if m.arc.z==0.:
					_pose(m,"patrol")
					m.rest_until=r.clock+5
					m.vx=m.x-old_x
					return
			m.hunter_ground=false
			m.leap_speed=m.arc.x
			m.vy=r.START_JUMP
			m.tap_arc=m.arc.z<0.
			m.leap_wait=absi(roundi(m.arc.z))-1
			m.air_age=0
			m.origin_y=m.y
			m.y-=LIFT_OFF
			_pose(m,"leap")
			_emit(r,m,"reed_lift")
			_air(r,m)
	elif rally and m.mode in ["windup","strike","recover"]:
		_pose(m,"patrol")
		m.exposed=false
	elif m.mode in ["windup","strike","recover"]:
		if r.melee_push_pending(m):_push(r,m)
		_combat(r,m)
	elif r.clock>=int(m.get("rest_until",0)):
		_choose(r,m,rally)
	m.vx=m.x-old_x

# The engine atlas has a shared foot pin. Tuck frame 5 keeps the lifted feet;
# the physics coordinates advance the arc once, never offset by a second bob.
static func cel(m:Dictionary) -> int:
	var age:=int(m.get("age",0))
	if m.hp<=0.:
		if not m.get("hunter_ground",true):return 10
		var elapsed:=int(m.get("death_age",0))
		return 10 if elapsed<4 else (7 if elapsed<8 else 11)
	if int(m.get("legacy_stun",0))>0:return 2
	match str(m.get("mode","patrol")):
		"coil":
			if m.get("close_hop",false):age=floori(float(age*COIL)/maxi(1,m.coil_ticks))
			return 1 if age<2 else (2 if age<5 else 3)
		"leap":
			var vy:=float(m.get("vy",0.))
			return 4 if vy < -1.55 or int(m.get("air_age",0))<3 else (5 if vy < 1.65 else 6)
		"settle":return 7 if age<4 else (3 if age<6 else 2)
		"windup":return 1 if age<3 else (2 if age<6 else 8)
		"strike":return 8 if age<1 else 9
		"recover":return 7 if age<4 else (2 if age<10 else 0)
		"stagger":return 10 if age<8 else 2
	return 1 if m.get("hunter_alert",false) or posmod(int(m.get("phase",0)),98)>=76 else 0

static func prepare(host) -> bool:
	if host.has_meta("reedmask"):return true
	var ink:=load(ART) as Image
	if ink==null or ink.get_size()!=Vector2i(1088,648):
		push_error("Reedmask atlas invalid")
		return false
	var frames:Array[AtlasTexture]=host.atlas_cells(ImageTexture.create_from_image(ink),Vector2i(4,3))
	host.set_meta("reedmask",frames)
	host.set_meta("reed_hit",host.bright_flash(frames[10]))
	return true

static func reset(host) -> void:
	for key:String in ["reedmask","reed_hit"]:
		if host.has_meta(key):host.remove_meta(key)

static func paint(host,e:Sprite3D,cue:Sprite3D,m:Dictionary,at:Vector2) -> void:
	cue.hide()
	var dead:bool=m.hp<=0.
	var fade:=int(m.get("death_age",0))
	if (dead and fade>=DEFEAT) or not prepare(host):
		e.hide()
		return
	var k:=cel(m)
	var white:bool=k==10 and m.flash>3 and not dead
	var tex:Texture2D=host.get_meta("reed_hit") if white else host.get_meta("reedmask")[k]
	if e.texture!=tex:host.applied(e,tex,PIN,CELL_HEIGHT,1.)
	var facing:=1 if m.face>=0 else -1
	host.place(e,at,.020,facing,PIN)
	e.scale=Vector3.ONE
	e.modulate=Color(1.6,1.52,1.35) if white else Color.WHITE
	var age:=int(m.get("age",0))
	if dead:e.modulate.a=1.-smoothstep(10.,float(DEFEAT),float(fade))
	elif m.mode=="patrol":
		e.scale.y=1.+.012*sin(float(m.phase)*.10)
	elif m.mode=="coil" and m.get("intercept",false):
		e.modulate=Color(1.09,1.13,1.18)
	elif m.mode=="windup" and age>=6:
		e.modulate=Color(1.04+.12*float(age-6)/11.,.993,.963)
	e.show()
	var tell:bool=not dead and m.mode=="windup"
	var punish:bool=not dead and m.mode=="recover" and m.exposed and age<19
	if tell or punish:
		cue.texture=host.omen if tell else host.opening_mark
		cue.pixel_size=host.UNIT*(.19 if tell else .17)
		cue.offset=Vector2.ZERO
		cue.scale=Vector3.ONE
		cue.modulate=Color(1.,.90,.68,.78+.19*sin(age*.6) if tell else .91)
		host.place(cue,at-Vector2(0.,40. if tell else 36.),.052,1,Vector2(.5,.5))
		cue.show()

const CUE_LABELS := {"reed_lift":"弹地起跳","reed_set":"四肢落地","reed_coil":"收爪蓄势","reed_rake":"裂爪扑击"}

static func install(sfx) -> void:
	for key:String in SFX:
		if sfx.bank.has(key):continue
		var file:="res://minigames/dark_ruins/audio/leaper/"+key+".wav"
		var clip:AudioStreamWAV
		if FileAccess.file_exists(file):clip=AudioStreamWAV.load_from_buffer(FileAccess.get_file_as_bytes(file))
		elif ResourceLoader.exists(file):clip=load(file) as AudioStreamWAV
		if clip!=null:sfx.bank[key]=clip
		else:push_error("Missing reedmask foley "+key)

static func sound(sfx,r,m:Dictionary,attenuation:float) -> void:
	var key:=str(m.get("reed_cue",""))
	if int(m.get("reed_clock",-1))!=r.clock or not SFX.has(key):return
	if int(m.get("reed_played",-1))==int(m.reed_serial):return
	m.reed_played=m.reed_serial
	var pitch:float=[1.,.965,1.026,.985,1.014][posmod(int(m.reed_serial)+int(m.get("s",0)),5)]
	var quiet:bool=not m.get("hunter_alert",false) and not m.get("rally_active",false)
	if sfx.bank.has(key):sfx.cue(key,pitch,float(SFX[key])+attenuation-(5. if quiet else 0.))

static func flush(sfx,r,enabled:bool) -> void:
	for m:Dictionary in r.mobs:
		if m.get("kind","")!=ID or m.hp<=0. or m.lane!=r.p.lane or m.get("reed_clock",-1)!=r.clock:continue
		if not enabled:
			m.reed_played=m.reed_serial
			continue
		var distance:=Vector2(m.x-r.p.x,.7*(m.y-r.p.y)).length()
		if distance>149.:continue
		sound(sfx,r,m,-15.*clampf((distance-25.)/124.,0.,1.))

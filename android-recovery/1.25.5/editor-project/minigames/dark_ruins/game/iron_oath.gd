extends RefCounted
# One fixed-tick combat clock; the animation and contact tests read the same state.
const MAP=preload("res://minigames/dark_ruins/game/map_watcher.gd")
const MAX_HP:=56.25 # 45 x 1.25; never quantize the health ledger for display.
const TURN_TICKS:=16 # Face changes once at the midpoint. Rebound uses its own clock.
const FRONT_NORMAL_TAKEN:=.25
const FRONT_SKILL_TAKEN:=.75
const BLOOD_THRESHOLD:=MAX_HP*2./3.
const LOW_HP_THRESHOLD:=MAX_HP/3.
const PROXY_HP:=1024.
const SFX_DIR:="res://minigames/dark_ruins/audio/iron_oath/"
const FALLBACK:={"shield":"omen","step":"","raise":"","slam":"chop","wall":"land","break":"land",
	"bash_draw":"", "bash_hit":"chop", "quake_draw":"omen", "ground_roll":"", "blood_rite":"omen", "blood_wake":"", "wave_wall":""}
const HAMMER_CONTACT:=10
const HAMMER_REACH:=30.
const CHARGE_EDGE:=18.
const CHARGE_LEGS:=3 # Out, back, then a second turn before the opening.
const WALL_MARGIN:=17.5
# Combat stays on the same 60 Hz clock as the hero, including hit-stop.
const BASH_REACH:=21.
const BASH_CONTACT:=3
const BASH_DELAY:=12
const BASH_SPEED:=3.85
const WAVE_SPEED:=4.2
const WAVE_HEIGHT:=8.
const WAVE_ORIGIN:=23.
const BLOOD_CHANCE:=.65
const BLOOD_INTERVAL:=90
const BLOOD_RITE:=72
const BLOOD_DURATION:=600
const BLOOD_COOLDOWN:=1500
const BLOOD_LIMIT:=2
var blood_check:=BLOOD_INTERVAL
var blood_left:=0
var blood_cd:=0
var blood_uses:=0
var blood_misses:=0
var blood_rng:=RandomNumberGenerator.new()
var blood_paid:=0
var immune_blink:=0
var waves:Array[Dictionary]=[]
var wall_splinters:Array[Dictionary]=[]
var quake_count:=0
var combo_charge:=false
var _bash_lock:=0
var _quake_lock:=0
var _last_move:=""
const READ_TICKS:=6
var _sample_x:=0.
var _sample_height:=0.
var _sample_age:=0
var _drift:=0.
var _lift:=0.
var _pressure:=0
var _repeat_hammer:=false
var _cautious_until:=0
var _charge_scale:=1.
var _pass_escaped:=false
var _chain_lock:=false
var _shove_steps:=0
var _shove_x:=0.
var _shove_dir:=0.
var _roll_seen:=-10
var phase:="dormant"
var x:=MAP.BOSS_X
var y:=MAP.ARENA_Y
var hp:=MAX_HP
var face:=-1.
var frames:=0
var duration:=0
var clock:=0
var cooldown:=0
var bounce:=0
var dash_hit:=false
var flash:=0
var feedback:=0
var feedback_text:=""
var cue:=""
var proxy:Dictionary={}
var proxy_index:=-1
var stun_height:=42.
var gait:=0.
var stride:=0.
var rush:=0.
var foot:=0
var gait_dir:=1.
var shield_ping:=0
var last_hit_dir:=-1.
var spark_age:=90
var spark_kind:=""
var spark_at:=Vector2.ZERO
var spark_face:=-1.
var last_phase:=""
var _sounds:Array[String]=[]
var _loaded:=false
var pushed:=false
var _contact_interval:=0


func age()->int:return duration-frames
func portion()->float:return clampf(float(age())/maxi(duration,1),0.,1.)
func shield_up()->bool:
	return phase=="guard" or (phase in ["hammer_tell","quake_tell"] and frames>12) or (phase in ["recover","quake_recover","bash_recover"] and frames<=7)
func defeated()->bool:return phase=="fallen" and frames<=0
func _sound(slug:String)->void:
	if not slug.is_empty() and not _sounds.has(slug):
		_sounds.append(slug)
		cue=slug
func _bank(sfx)->void:
	for slug:String in FALLBACK:
		if slug=="wave_wall":continue
		var key:="iron_"+slug
		if sfx.bank.has(key):continue
		var p:=SFX_DIR+slug+".wav"
		if FileAccess.file_exists(p):
			var data:=FileAccess.get_file_as_bytes(p)
			if not data.is_empty():
				var wav:=AudioStreamWAV.load_from_buffer(data)
				if wav!=null:sfx.bank[key]=wav
	_loaded=true
func flush_cues(sfx,on:bool)->void:
	if on and not _sounds.is_empty():
		if not _loaded:_bank(sfx)
		for slug:String in _sounds:
			if slug=="step" and _sounds.size()>1:continue
			if slug=="break" and _sounds.has("wall"):continue
			if slug=="wave_wall":
				if not _sounds.has("wall") and sfx.bank.has("iron_wall"):sfx.cue("iron_wall",1.18,-1.)
				continue
			if slug in FALLBACK:
				var key:="iron_"+slug
				if sfx.bank.has(key):
					var pitch:=1. if slug!="step" else (1.023 if foot%2 else .977)
					# These masters are level-matched. Undo the general bank's -9dB.
					sfx.cue(key,pitch,9.)
				elif not str(FALLBACK[slug]).is_empty():sfx.cue(FALLBACK[slug])
			else:sfx.cue(slug)
	_sounds.clear()
	cue=""
func _spark(kind:String,front_offset:float,height:float)->void:
	spark_age=0
	spark_kind=kind
	spark_face=face
	spark_at=Vector2(x+face*front_offset,y-height)

# The rear draw grille closes when the jailer seals the player in.
# Actors arriving from the bridge keep their IDs, health and pursuit state.
# Reserve a separate waiting slot for each arrival, not a shared teleport.
# The lane mask is scoped to run.step, like the existing jailer proxy: it
# prevents contacts and skill hits through the bars in either direction.
var _at_grille:Array[Dictionary]=[]
const GRILLE_MASK:=-606

func _west_locked()->bool:
	return phase!="dormant" and not defeated()

func _west_line(run,before:bool)->void:
	if not _west_locked() or not run.exit_locked:return
	var gate:=float(MAP.ARENA_LEFT)
	var waiting:Array[Dictionary]=[]
	for m:Dictionary in run.mobs:
		if m.hp<=0. or m.lane!=0 or m.get("kind","")=="iron_oath":continue
		if m.x>gate-72.-18.*run.mobs.size():waiting.append(m)
	if not waiting.is_empty():
		waiting.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return a.x>b.x)
		var stop:=gate-18.
		for m:Dictionary in waiting:
			# A pursuing leaper still needs its regular vertical integration
			# until it touches the street. Never pin a jump in mid-air.
			var landed:=bool(m.get("hunter_ground",true))
			var edge:=stop if landed else minf(stop,gate-42.)
			if m.x<edge-.01:break
			m.x=edge
			m.vx=minf(0.,float(m.get("vx",0.)))
			m.recoil=minf(0.,float(m.get("recoil",0.)))
			if m.has("leap_speed"):m.leap_speed=minf(0.,float(m.leap_speed))
			if before and landed:
				m.lane=GRILLE_MASK
				_at_grille.append(m)
			stop=edge-18.
	if before:
		# A loose arrow may arrive from the street after the grille fell.
		# Cull only a trajectory touching the west bars, not all live shots.
		for i in range(run.archer_shots.size()-1,-1,-1):
			var shot:Dictionary=run.archer_shots[i]
			if shot.lane==0 and shot.d.x>0. and shot.at.x>=gate-10.:
				run.archer_shots.remove_at(i)

func _unmask_grille()->void:
	for m:Dictionary in _at_grille:
		if m.lane==GRILLE_MASK:m.lane=0
	_at_grille.clear()

func spawn_for(run)->void:
	# A rewind may restore a copied mob list. Never persist a synthetic target.
	for i in range(run.mobs.size()-1,-1,-1):
		if run.mobs[i].get("kind","")=="iron_oath":run.mobs.remove_at(i)
	_unmask_grille()
	_west_line(run,true)
	proxy_index=-1
	proxy={}
	if phase in ["fallen","dormant","intro"]:return
	# Damage, hand orientation and the sword's one-hit ledger stay native.
	proxy={"x":x,"y":y,"minx":x,"maxx":x,"hp":PROXY_HP,"face":int(face),"lane":0,"s":x-20.,"kind":"iron_oath","oath_hits":[],"mode":"watcher_hold","vx":0.,"flash":0,"phase":0,"recoil":0.,"chase":0,"age":0,"spent":true,"exposed":false,"impact":""}
	proxy_index=run.mobs.size()
	run.mobs.append(proxy)

func _resolve_hits(run)->void:
	if proxy_index<0:return
	# Only this tick's own proxy can pay a hit. A restored snapshot or a
	# nearby enemy's FX must never be mistaken for an attack on the jailer.
	var live:=false
	for i in range(run.mobs.size()-1,-1,-1):
		if run.mobs[i].get("kind","")!="iron_oath":continue
		if is_same(run.mobs[i],proxy):live=true
		run.mobs.remove_at(i)
	var hits:Array=proxy.get("oath_hits",[])
	proxy_index=-1
	proxy={}
	if not live:return
	# [raw, swing (0 for skills), source x] is recorded at actual impact.
	# A bolt from behind and a frontal normal can land in the same step.
	for hit:Array in hits:
		var swing:=int(hit[1])
		var source_x:=float(hit[2])
		var landed:=receive(float(hit[0]),swing>0,source_x)
		if landed<=0.:continue
		var travel:=1 if x>=source_x else -1
		run.queue_damage_fx(Vector2(x-4.*travel,y-22.),travel,"enemy",clampf(.91+landed*.16,.95,1.38),"iron")
		if phase!="fallen":_sound("monster_hit_%d"%swing if swing in [1,2,3] else "hit")

func _ticks(base:int)->int:
	return maxi(1,roundi(base*.72)) if blood_left>0 else base

func _blood_step(distance:float,height:float)->bool:
	if phase in ["intro","dormant","fallen"]:return false
	blood_check=maxi(0,blood_check-1)
	blood_cd=maxi(0,blood_cd-1)
	if blood_left>0:
		blood_left-=1
		if blood_left==0:
			feedback_text="血怒消退"
			feedback=36
			immune_blink=0
	if blood_check>0 or blood_cd>0 or blood_left>0 or blood_uses>=BLOOD_LIMIT:return false
	if hp>BLOOD_THRESHOLD or hp<=3. or distance<20. or distance>320. or height>110.:return false
	# A ready rite waits for the next free decision. Never erase a tell,
	# interrupt the turn or take away an earned recovery / wall opening.
	if phase!="guard" or frames>0 or _chain_lock:return false
	blood_check=BLOOD_INTERVAL
	blood_misses+=1
	if blood_misses<3 and blood_rng.randf()>=BLOOD_CHANCE:return false
	blood_misses=0
	blood_uses+=1
	blood_cd=BLOOD_COOLDOWN
	blood_paid+=3
	# Phase speed is derived directly from HP. This payment cannot stun itself.
	hp-=3.
	feedback_text="血怒 −3"
	feedback=42
	set_phase("blood_rite",BLOOD_RITE,"blood_rite")
	return true

func _begin_charge(linked:bool)->void:
	bounce=0
	dash_hit=false
	pushed=false
	_pass_escaped=false
	combo_charge=linked
	_last_move="charge"
	var wind:=32 if linked else (49 if hp>LOW_HP_THRESHOLD else 40)
	set_phase("charge_tell",_ticks(wind),"omen")

func _begin_quake(pursue:bool=false)->void:
	var room:=MAP.ARENA_RIGHT-x if face>0. else x-MAP.ARENA_LEFT
	# Commit here, not after seeing how the player dodged the crest.
	# A non-linked heavy strike has its full punishable recovery.
	combo_charge=pursue and cooldown==0 and room>80. and _last_move!="charge"
	_cautious_until=0
	_chain_lock=combo_charge
	_last_move="quake"
	_quake_lock=_ticks(184)
	set_phase("quake_tell",_ticks(56),"quake_draw")

func _observe(px:float,height:float)->void:
	# Only motion that's already happened, measured in world space so our
	# own walk doesn't look like an incoming rush. Discard rewind-sized jumps.
	if _sample_age>=READ_TICKS:
		var travel:=px-_sample_x
		var climb:=height-_sample_height
		_drift=lerpf(_drift,travel/READ_TICKS,.72) if absf(travel)<25. else 0.
		_lift=lerpf(_lift,climb/READ_TICKS,.72) if absf(climb)<49. else 0.
		_sample_age=0
	if _sample_age==0:
		_sample_x=px
		_sample_height=height
	_sample_age+=1
	# Remember recent pressure on our own guard/armour, not buttons, the
	# hero's cooldowns or invulnerability. Hit-stop freezes this clock too.
	if absf(px-x)<38. and (shield_ping>0 or flash>0):
		_pressure=mini(120,_pressure+4)
	else:_pressure=maxi(0,_pressure-1)

func _advance_guard()->void:
	var pace:=(.9125 if hp>LOW_HP_THRESHOLD else 1.125)*(1.45 if blood_left>0 else 1.)
	x=clampf(x+face*pace,MAP.ARENA_LEFT+WALL_MARGIN,MAP.ARENA_RIGHT-WALL_MARGIN)

func _choose_action(dx:float,height:float)->void:
	var front:=dx*face
	if front < -3.:
		set_phase("turn",TURN_TICKS)
		return
	# Approach a high target under guard. Hold at a landing distance rather
	# than spending the rush on empty ground or walking under a jump.
	if height>=22. or (height>WAVE_HEIGHT and _lift>.60):
		if front>22.:_advance_guard()
		return
	var room:=MAP.ARENA_RIGHT-x if face>0. else x-MAP.ARENA_LEFT
	var closing:=_drift*face<-.60
	# At body contact our own push can move both actors. Don't mistake it for flight.
	var escaping:=front>14. and _drift*face>.60
	var landing:=height>1. and _lift<-.60
	var pressured:=_pressure>=16
	var repeated:=_last_move=="hammer" and _repeat_hammer
	var cornered:=room-front<16.
	# Make space on a rush or landing. A pinned opponent has nowhere to
	# be pushed: take the ordinary hammer opening instead.
	var can_bash:=front>=0. and front<=19.5 and height<17. and _bash_lock==0 and _last_move!="bash"
	if can_bash and not cornered and not escaping and (closing or landing or pressured or repeated):
		_last_move="bash"
		_bash_lock=_ticks(294)
		set_phase("bash_tell",_ticks(BASH_DELAY),"bash_draw")
		return
	# A planted, distant target leaves a clear lane. A retreating one is
	# led by the wave instead. Don't start a long wind-up into a closing gap.
	var rush_lane:=front>=72. and room>80. and cooldown==0 and not closing and _last_move!="charge"
	if rush_lane and not escaping:
		_begin_charge(false)
		return
	var break_pressure:=_last_move=="hammer" and (pressured or repeated) and not cornered
	var zone:=front>=36. or (escaping and front>=18. and not cornered)
	if not closing and front>=0. and room>WAVE_ORIGIN+10. and _quake_lock==0 and waves.is_empty() and (zone or break_pressure):
		_begin_quake(escaping or (break_pressure and clock>=_cautious_until))
	elif rush_lane:
		_begin_charge(false)
	elif front<=HAMMER_REACH-2. and (not escaping or cornered):
		_repeat_hammer=_last_move=="hammer"
		_last_move="hammer"
		set_phase("hammer_tell",_ticks(36 if hp>LOW_HP_THRESHOLD else 30),"omen")
		_sound("raise")
	elif front>0.:
		_advance_guard()

func _plant_back(dx:float)->void:
	# At a gate, pull one foot back before striking. Never slide the hero.
	if dx*face<=0. or age()>=24:return
	if face>0. and x>MAP.ARENA_RIGHT-29.:x=move_toward(x,MAP.ARENA_RIGHT-29.,.62)
	elif face<0. and x<MAP.ARENA_LEFT+29.:x=move_toward(x,MAP.ARENA_LEFT+29.,.62)

func _bash_contact(run,dx:float,height:float,practice_guard:bool)->void:
	_sound("bash_hit")
	if dx*face<0. or dx*face>BASH_REACH or height>=24.:return
	if run.wall_between(x,run.p.x,y-13.):return
	_spark("shield",15.,19.)
	if not player_damage(run,1,practice_guard,true) or run.p.hp<=0:return
	# The existing 12-tick knock state damps the impulse, not a scripted warp.
	# Both arena gates stay solid. At a wall there is no rebound or repeat hit.
	var room:=MAP.ARENA_RIGHT-float(run.p.x) if face>0. else float(run.p.x)-MAP.ARENA_LEFT
	run.p.vx=face*clampf(room,0.,BASH_SPEED)
	run.p.vy=-1.72
	_shove_steps=mini(12,run.knock)
	_shove_x=run.p.x
	_shove_dir=face

func _honour_shove(run)->void:
	# Guard-walk and stationary aiming write vx after the normal knock state.
	# Preserve just the missing displacement during this particular impact.
	# A genuine parry / ward never arms the impulse. A roll, rewind or other
	# large position change has priority over this compensation.
	if _shove_steps<=0:return
	_shove_steps-=1
	var moved:float=(float(run.p.x)-_shove_x)*_shove_dir
	if absf(moved)>8. or run.knock<=0 and _shove_steps>0 or run.skills!=null and run.skills.roll>0:
		_shove_steps=0
		return
	var speed:=BASH_SPEED-.15*(12-_shove_steps)
	if moved<speed-.005:
		var old:float=run.p.x
		run.p.x=clampf(_shove_x+speed*_shove_dir,MAP.ARENA_LEFT,MAP.ARENA_RIGHT)
		run.sweep_floor_faces(old)
		if absf(float(run.p.x)-_shove_x)<speed-.01:
			_shove_steps=0
			run.p.vx=0.
	_shove_x=run.p.x

func _wave_limit(run,origin:float,d:float,ground_y:float)->float:
	# Only the physical floor fascia and the two locked iron gates count.
	# Painted columns, one-way ledges, the hero and the camera never end a wave.
	var end:=MAP.ARENA_RIGHT if d>0. else MAP.ARENA_LEFT
	for slab:Dictionary in run.floor_faces:
		if slab.lane!=0:continue
		var depth:=ground_y-float(slab.y)
		if depth<=.015 or depth>run.FASCIA_DEPTH:continue
		var side:=float(slab.x0) if d>0. else float(slab.x1)
		if (side-origin)*d>=0. and (end-side)*d>0.:end=side
	return end

func _strike_wall(at:float,ground_y:float,d:float)->void:
	wall_splinters.append({"x":at,"y":ground_y,"d":d,"age":0})
	_sound("wave_wall")

func _emit_wave(run,spent:bool)->void:
	var stop:=_wave_limit(run,x,face,y)
	var start:=x+face*WAVE_ORIGIN
	quake_count+=1
	_sound("ground_roll")
	if (stop-start)*face<=0.:
		_strike_wall(stop,y,face)
		return
	# No lifetime, distance cap, onscreen check or dependence on the next AI state.
	waves.append({"x":start,"y":y,"d":face,"stop":stop,"spent":spent,"birth":clock,"start":start})

func _advance_waves(run,practice_guard:bool)->void:
	for i in range(wall_splinters.size()-1,-1,-1):
		wall_splinters[i].age+=1
		if wall_splinters[i].age>12:wall_splinters.remove_at(i)
	for i in range(waves.size()-1,-1,-1):
		var w:Dictionary=waves[i]
		var here:=float(w.x)
		var d:=float(w.d)
		# The arena has a static floor, so the ray's first solid hit was fixed on release.
		var there:=move_toward(here,float(w.stop),WAVE_SPEED)
		w.x=there
		var u:float=(float(run.p.x)-here)*d
		var gap:=float(w.y)-float(run.p.y)
		if not w.spent and phase!="fallen" and run.p.lane==0 and u>=-run.HALF and u<=absf(there-here)+run.HALF and gap<WAVE_HEIGHT and gap>=-1.:
			w.spent=true
			# Source belongs to this travelling crest, not the guard's later position.
			if not practice_guard:run.hurt(float(run.p.x)-d*6.,false,false,{})
		if there==float(w.stop):
			_strike_wall(there,w.y,d)
			waves.remove_at(i)

func _hammer_contact(run,dx:float,height:float,practice_guard:bool)->void:
	var heavy:=phase=="quake_slam"
	_spark("slam",WAVE_ORIGIN,1.)
	_sound("slam")
	var direct:bool=dx*face>=-3. and dx*face<=HAMMER_REACH and height<22. and not run.wall_between(x,run.p.x,y-10.)
	if direct:player_damage(run,2,practice_guard,true)
	# The contact and crest share one pass, even through a guard, ward or roll.
	if heavy:_emit_wave(run,direct)

func _dash_step(run,dx:float,height:float,practice_guard:bool)->void:
	var velocity:=lerpf(1.4,3.85 if hp>LOW_HP_THRESHOLD else 4.25,smoothstep(0.,10.,float(age())))*_charge_scale
	x=clampf(x+face*velocity,MAP.ARENA_LEFT+WALL_MARGIN,MAP.ARENA_RIGHT-WALL_MARGIN)
	var before:=dx*face
	var after:=(float(run.p.x)-x)*face
	if not dash_hit and not _pass_escaped and before>=-5. and after<=CHARGE_EDGE and height<22.:
		var before_ward:int=run.skills.ward if run.skills!=null else 0
		dash_hit=player_damage(run,2,practice_guard)
		pushed=dash_hit
		if run.skills!=null and run.skills.ward<before_ward:dash_hit=true
		# An i-frame cannot be re-tested every tick until it wears off.
		# Each turn needs a fresh dodge; a real hit is spent for the whole rush.
		if not dash_hit and (_roll_seen==clock or (_roll_seen+1==clock and run.p.iframe>0)):_pass_escaped=true
	if (pushed or _pass_escaped) and height<18. and before>=-1. and after<run.BODY_SEPARATION and (_pass_escaped or run.skills==null or run.skills.roll==0):
		run.p.x=clampf(x+face*run.BODY_SEPARATION,MAP.ARENA_LEFT,MAP.ARENA_RIGHT)
	elif height>18.:pushed=false
	# Only a physical gate contact counts. The animation clock cannot end a leg.
	if (face<0. and x<=MAP.ARENA_LEFT+WALL_MARGIN) or (face>0. and x>=MAP.ARENA_RIGHT-WALL_MARGIN):
		bounce+=1
		pushed=false
		_spark("wall",17.,15.)
		_sound("wall")
		if bounce>=CHARGE_LEGS:
			cooldown=370
			set_phase("open",110 if blood_left>0 else 180)
		else:set_phase("rebound",24)

func resolve(run,alive_override:bool)->void:
	_unmask_grille()
	_resolve_hits(run)
	_west_line(run,false)
	if run.state!="play":return
	if phase=="dormant":
		if run.p.x>=MAP.ARENA_LEFT+10. and absf(float(run.p.y)-y)<45.:
			set_phase("intro",64,"omen")
			cooldown=152
		else:return
	if phase!="fallen":
		var px:float=run.p.x
		run.p.x=clampf(px,MAP.ARENA_LEFT,MAP.ARENA_RIGHT)
		if px!=run.p.x:run.p.vx=0.
	if run.clock==clock:return # hitstop freezes limbs, audio and attack deadlines together
	clock=run.clock
	frames=maxi(frames-1,0)
	flash=maxi(flash-1,0)
	shield_ping=maxi(shield_ping-1,0)
	spark_age=mini(spark_age+1,96)
	feedback=maxi(feedback-1,0)
	cooldown=maxi(cooldown-1,0)
	_contact_interval=maxi(_contact_interval-1,0)
	var dx:=float(run.p.x)-x
	var grounded_height:=absf(float(run.p.y)-y)
	var start_x:=x
	immune_blink=maxi(0,immune_blink-1)
	_bash_lock=maxi(0,_bash_lock-1)
	_quake_lock=maxi(0,_quake_lock-1)
	if run.skills!=null and run.skills.roll>0:_roll_seen=clock
	_honour_shove(run)
	_advance_waves(run,alive_override)
	if run.state!="play":return
	if phase!="fallen":_observe(float(run.p.x),grounded_height)
	if _blood_step(absf(dx),grounded_height):return
	match phase:
		"intro":
			if frames==0:set_phase("guard",12)
		"guard":
			if frames==0:_choose_action(dx,grounded_height)
		"turn":
			if frames==duration/2:face=-face
			if frames==0:set_phase("guard",7)
		"blood_rite":
			if frames==0:
				blood_left=BLOOD_DURATION
				feedback_text="血怒"
				feedback=20
				set_phase("guard",8,"blood_wake")
		"charge_tell":
			if frames==0:
				_charge_scale=1.28 if blood_left>0 else 1.
				set_phase("charge",132,"foe_slash")
		"charge":
			_dash_step(run,dx,grounded_height,alive_override)
		"rebound":
			if frames==duration/2:face=-face
			if frames==0:
				_pass_escaped=false
				set_phase("charge",132,"foe_slash")
		"open":
			if frames==0:set_phase("guard",15)
		"bash_tell":
			if frames==0:set_phase("bash",10)
		"bash":
			if age()==BASH_CONTACT:_bash_contact(run,dx,grounded_height,alive_override)
			if frames==0:set_phase("bash_recover",_ticks(32))
		"bash_recover":
			if frames==0:set_phase("guard",7)
		"hammer_tell","quake_tell":
			_plant_back(dx)
			if frames==0:
				if phase=="quake_tell":set_phase("quake_slam",24)
				else:set_phase("hammer_slam",20)
		"hammer_slam","quake_slam":
			if age()==HAMMER_CONTACT:_hammer_contact(run,dx,grounded_height,alive_override)
			if frames==0:
				if phase=="quake_slam":set_phase("quake_recover",maxi(20,_ticks(22)) if combo_charge else _ticks(48))
				else:set_phase("recover",_ticks(44))
		"quake_recover":
			if frames==0:
				if combo_charge:_begin_charge(true)
				else:set_phase("guard",7)
		"recover":
			if frames==0:set_phase("guard",7)
	var distance:=absf(x-start_x)
	var rushing:=phase=="charge"
	stride=move_toward(stride,1. if distance>.01 else 0.,.16)
	rush=move_toward(rush,1. if rushing else 0.,.10)
	if distance>0.:
		var old_foot:=floori((gait+PI*.5)/PI)
		gait_dir=signf((x-start_x)*face)
		var step_length:=34. if rushing else 16.
		gait+=gait_dir*distance*PI/step_length
		if floori((gait+PI*.5)/PI)!=old_foot and _contact_interval==0 and phase in ["guard","charge","hammer_tell","quake_tell"]:
			foot+=1
			_sound("step")
			# At low HP in blood rage, footfalls can land 9 ticks apart.
			_contact_interval=7 if rushing else mini(12,floori(step_length/maxf(distance,1.)))

func player_damage(run,points:int,practice_guard:bool,blockable:bool=false)->bool:
	if practice_guard or int(run.p.iframe)>0:return false
	var before:int=run.skills.blocked if run.skills!=null else 0
	if not run.hurt(x,false,blockable,{}):
		if blockable and run.skills!=null and run.skills.blocked!=before:
			# Blocking protects the hero without interrupting the jailer or his combo.
			_sound("shield")
			_spark("shield",18.,17.)
		return false
	if points>1 and run.p.hp>0:
		if run.p.hp>1:run.p.hp-=1
		else:
			run.p.iframe=0
			run.hurt(x,false,false,{})
	return true

static func _display_damage(amount:float)->String:
	# One decimal, half-up. The rounded copy never feeds damage or AI.
	var tenths:=roundi(amount*10.)
	return str(tenths/10) if tenths%10==0 else "%d.%d"%[tenths/10,tenths%10]

func receive(raw:float,melee:bool,source_x:float)->float:
	if phase in ["dormant","intro","fallen"] or raw<=0.:return 0.
	if blood_left>0:
		feedback=24
		feedback_text="免疫"
		immune_blink=9
		return 0.
	var guarded:=signf(source_x-x)==face and shield_up()
	var amount:=raw
	if guarded:
		amount*=FRONT_NORMAL_TAKEN if melee else FRONT_SKILL_TAKEN
		shield_ping=12
		_spark("shield",10.,24.)
		_sound("shield")
	# A punished wall stun discourages only the next close-range
	# quake link, not a direct charge or a chase. The memory also expires.
	if phase=="open":_cautious_until=clock+290
	hp=maxf(0.,hp-amount)
	flash=10
	last_hit_dir=signf(source_x-x)
	feedback=38
	feedback_text=("格挡 " if guarded else "")+"−"+_display_damage(amount)
	if hp<=0.:set_phase("fallen",110,"break")
	return amount

func set_phase(next:String,ticks:int,sound:String="")->void:
	if next in ["open","fallen","dormant","guard","blood_rite"]:
		combo_charge=false
		_chain_lock=false
	last_phase=phase
	phase=next
	frames=ticks
	duration=ticks
	_sound(sound)

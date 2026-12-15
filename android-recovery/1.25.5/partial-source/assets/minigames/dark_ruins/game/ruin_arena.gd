extends RefCounted
## QA only. An authenticated opt-in sparring lane, never a seventh campaign map.
## Each probe occupies the original actor pool, physics clock and sound bus.
const ROOT := "res://minigames/dark_ruins/game/"
const IDS := ["ruin_archer","ruin_leaper","ruin_ram","ruin_caller"]
const NAMES := ["弓箭手","袭击者","冲撞者","吼叫者"]
const ROSTER := {"unfaced":"普通怪","blade_pursuer":"利刃追击者","stormflyer":"风暴蝙蝠","ruin_archer":"弓箭手","ruin_leaper":"袭击者","ruin_ram":"冲撞者","ruin_caller":"吼叫者"}
const ROSTER_LIMIT := 30
const Patrol=preload("res://minigames/dark_ruins/game/ruin_patrol.gd")
const POINT := 52
const FLOOR_END := 310.
var plan:Dictionary={}
var ridge:=false
var modules:Dictionary={}
var sound_keys:Array=[]
var occupied:Dictionary={}

# A preview must not add or replace entries in the live game sound bank.
class Shelf extends Node:
	var bank:Dictionary={}

static func roster_count(counts:Dictionary)->int:
	var total:=0
	for key in counts:
		var n:Variant=counts[key]
		if not ROSTER.has(key) or typeof(n) not in [TYPE_INT,TYPE_FLOAT]:return 0
		if not is_finite(float(n)) or n<0 or n>ROSTER_LIMIT or n!=int(n):return 0
		total+=int(n)
		if total>ROSTER_LIMIT:return 0
	return total

static func has_entries()->bool:
	for id:String in IDS:
		if ResourceLoader.exists(ROOT+id+".gd"):return true
	return false

static func resolve(id:String)->Script:
	if id not in IDS or not ResourceLoader.exists(ROOT+id+".gd"):return null
	var script:=load(ROOT+id+".gd") as Script
	if script==null or not script.can_instantiate():return null
	var constants:=script.get_script_constant_map()
	if constants.get("ID","")!=id or int(constants.get("DEFEAT",0))<1:return null
	for method:String in ["spawn","step","paint","install","flush"]:
		if not script.has_method(method):return null
	if id=="ruin_caller" and not script.has_method("step_rally"):return null
	return script

static func samples(script:Script)->Dictionary:
	if script==null:return {}
	var shelf:=Shelf.new()
	script.install(shelf)
	var bank:=shelf.bank
	shelf.free()
	var names:Dictionary=script.get_script_constant_map().get("CUE_LABELS",{})
	for key in names:
		if not bank.has(key):return {}
	for clip in bank.values():
		if not clip is AudioStream or clip.get_length()<=0.:return {}
	return bank

func caption()->String:
	if plan.has("roster"):return "%d 只"%roster_count(plan.roster)
	return NAMES[IDS.find(plan.id)]

# Share the campaign dispatcher: a caller can recruit every other class,
# and projectile movement, rally queues and audio run once per tick.
func owns(m:Dictionary)->bool:
	return Patrol.owns(m)

func awake(m:Dictionary)->bool:
	return Patrol.awake(m)

func fading(m:Dictionary)->bool:
	return Patrol.fading(m)

func drive(r,m:Dictionary)->bool:
	return Patrol.drive(r,m)

func advance(r)->void:
	Patrol.advance(r)

func flush(sfx,r,enabled:bool)->void:
	Patrol.flush(sfx,r,enabled)

# Release the borrowed pool slot both on exit and when death swaps this actor
# out for the comparison husk. Do not carry an atlas region into the campaign.
func release_pair(e:Sprite3D,cue:Sprite3D)->void:
	for node:Sprite3D in [e,cue]:
		node.hide()
		node.region_enabled=false
		node.hframes=1;node.vframes=1
		node.frame=0
		node.texture=null
		node.material_override=null
		node.modulate=Color.WHITE
		node.scale=Vector3.ONE
		node.offset=Vector2.ZERO
		node.flip_v=false
		node.flip_h=false
		node.render_priority=1 if node==e else 4

func paint_member(host,e:Sprite3D,cue:Sprite3D,m:Dictionary,at:Vector2)->bool:
	if not owns(m):
		if occupied.has(e):
			release_pair(e,cue)
			occupied.erase(e)
		return false
	if not occupied.has(e):
		release_pair(e,cue)
		occupied[e]=cue
	Patrol.paint_member(host,e,cue,m,at)
	return true

func paint_extras(host,r)->void:
	if modules.has("ruin_archer"):Patrol.paint_extras(host,r)

func detach(g)->void:
	for actor in modules.values():
		if actor.has_method("reset"):actor.reset(g.actors)
	modules.clear()
	for e:Sprite3D in occupied:release_pair(e,occupied[e])
	occupied.clear()
	for player in g.sfx.get_children():
		if player is AudioStreamPlayer and player.stream!=null and g.sfx.bank.find_key(player.stream) in sound_keys:
			player.stop()
			player.stream=null
	for k in sound_keys:g.sfx.bank.erase(k)
	sound_keys=[]
	g.actors.arena=null
	g.run.arena=null
	g.run.archer_shots.clear()
	g.run.archer_cues.clear()

func _ordinary(g,x:float,y:float,lo:float,hi:float,s:float)->Dictionary:
	var base:Dictionary=g.map.enemies.front().duplicate(true)
	base.merge({"x":x,"y":y,"minx":lo,"maxx":hi,"face":-1,"s":s},true)
	return base

# Slots are on the first three real forest banks. The first six opponents
# approach from the right, larger parties alternate flanks in two ranks.
# These are concurrent opponents, not a wave counter or duplicate skins.
const RIGHT := [351.,367.,386.,402.,418.,434.,451.,467.,483.,499.,515.,531.,547.,563.,579.]
func _party(g,counts:Dictionary)->Array:
	var queue:Array[String]=[]
	var total:=roster_count(counts)
	# Put an elite near the hero so a caller trial actually produces a call.
	for i in total:
		for kind:String in ["ruin_caller","unfaced","blade_pursuer","stormflyer","ruin_archer","ruin_leaper","ruin_ram"]:
			if i<int(counts.get(kind,0)):queue.append(kind)
		if queue.size()==total:break
	var party:=[]
	var banks:Array=g.map.platforms.slice(0,3)
	for i in queue.size():
		var kind:=queue[i]
		var side:=-1
		var x:=162.+28.*i
		if ridge:
			var rank:=floori(i*.5)
			if i%2==1:
				side=1
				x=259.-16.*rank
			else:x=RIGHT[rank]
		var pad:Dictionary=g.map.platforms[0]
		for tile:Dictionary in banks:
			if x>=tile.x0 and x<tile.x1:
				pad=tile
				break
		var y:=float(pad.y)
		var lo:=maxf(pad.x0+7.,x-80.)
		var hi:=minf(minf(pad.x1-7.,590. if ridge else 310.),x+80.)
		if not ridge and kind=="ruin_archer":lo=28.
		var unit:Dictionary
		if modules.has(kind):
			unit=modules[kind].spawn(x,y,lo,hi,side)
		else:
			unit=_ordinary(g,x,y,lo,hi,-1.-i)
			unit.kind=kind
			unit.face=side
			if kind=="blade_pursuer":unit.hp=5.
			elif kind=="stormflyer":
				unit.hp=2.
				unit.y=y-46.
				unit.rest_y=unit.y
		unit.s=-1.-i
		party.append(unit)
	return party

func launch(g,request:Dictionary)->bool:
	var pc=g.practice
	if not pc.authenticated or not g.active or g.practice_in_progress or g.story_handoff!=0 or g.chapter_loading or g.win_save_pending:return false
	if g.practice_live and g.run.arena==null:return false
	if not g.practice_live and g.run.state!="title":return false
	var id:=str(request.get("id",""))
	var custom:=request.has("roster")
	var counts:Dictionary={}
	var need:Array=[]
	if custom:
		if not request.roster is Dictionary:return false
		counts=request.roster
		if roster_count(counts)==0:return false
		for kind:String in IDS:
			if int(counts.get(kind,0))>0:need.append(kind)
	else:
		need.append(id)
	var next_modules:={}
	var bank:={}
	for kind:String in need:
		var actor:=resolve(kind)
		if actor==null:return false
		var clips:=samples(actor)
		if clips.is_empty():return false
		for key in clips:
			if bank.has(key):return false
			if g.sfx.bank.has(key) and (g.run.arena==null or key not in g.run.arena.sound_keys):return false
		next_modules[kind]=actor
		bank.merge(clips)
	var raised:=roster_count(counts)>6 if custom else (id in ["ruin_leaper","ruin_ram","ruin_caller"] and bool(request.get("ridge",false)))
	var fresh:Dictionary={}
	if not custom:
		var target:Script=next_modules[id]
		if raised and id=="ruin_caller":fresh=target.spawn(514.,-11.,485.,553.,1)
		elif raised and id=="ruin_ram":fresh=target.spawn(470.,-11.,454.,566.,1)
		elif raised:fresh=target.spawn(414.,-5.,400.,426.,1)
		else:fresh=target.spawn(214.,0.,28.,302.,-1)
		if fresh.get("kind","")!=id or fresh.get("hp",0.)<=0.:return false
	# All checks above happen before changing an existing encounter.
	var next:=request.duplicate(true)
	if g.run.arena!=null:g.run.arena.detach(g)
	pc.close_panel()
	g._practice_launch(1,POINT,"none",1.,false,5,false)
	plan=next
	ridge=raised
	modules=next_modules
	sound_keys=bank.keys()
	g.sfx.bank.merge(bank)
	# One real forest segment; no invisible travel surfaces or campaign state.
	var enemies:=[fresh]
	var start:={"x":96.,"y":0.,"lane":0}
	var right:=FLOOR_END
	if custom:
		enemies=_party(g,counts)
		if ridge:
			start.x=305.
			right=590.
	elif ridge and id=="ruin_leaper":
		start={"x":517.,"y":-11.,"lane":0}
		right=590.
	elif ridge and id=="ruin_ram":
		# A real 34px bank. A clean jump lets the charge hit its front face.
		start={"x":523.,"y":-11.,"lane":0}
		right=607.
	elif ridge:
		# Across adjacent forest banks. Only the two nearer patrols rally.
		start={"x":552.,"y":-11.,"lane":0}
		right=590.
		enemies.append(_ordinary(g,412.,-5.,401.,424.,-2.))
		enemies.append(_ordinary(g,456.,-11.,451.,468.,-3.))
		enemies.append(_ordinary(g,60.,0.,46.,74.,-4.))
	elif bool(plan.get("pair",false)):
		enemies.append(_ordinary(g,268.,0.,247.,291.,-2.))
	g.run.arena=self
	g.actors.arena=self
	g.run.setup({"length":right+20.,"route":right-float(start.x),
		"start":start,"exit":{"x":-500.,"y":0.,"lane":-1},
		"platforms":g.map.platforms.slice(0,5 if ridge else 1).duplicate(true),"checks":[],"hazards":[],
		"sections":[g.map.sections.front().duplicate(true)],"signs":[],"enemies":enemies,"patrol_ids":need})
	if ridge and not custom:g.run.p.face=-1
	g.run.exit_locked=true
	g.run.hurt_serial=0
	g.seen_section=0
	g.section_clock=0
	g.reset_camera()
	g._practice_adjust(str(plan.get("skill","none")),float(plan.get("rate",1.)),bool(plan.get("guard",false)),int(plan.get("health",5)),false)
	g.visual(0.)
	return true

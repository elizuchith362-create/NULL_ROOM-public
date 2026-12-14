extends SceneTree
const RUN=preload("res://minigames/dark_ruins/game/run.gd")
const MAP=preload("res://minigames/dark_ruins/game/map_storm.gd")
const JUMPS:=[229,317,498,917,1068,1418,1558,1590,1724,1786,2019,2180,2292,2366,2440,2508,2791,2990,3080,3231,3370,4080,4175,4514,4779,4844,4927,5032,5151,5221,5475,5530,5839,5943,6237,6320,6411,6594,6728,6796,6910,6969]
var r
var game
var last_jump_x:=-999.
var visited:={}
var ticks:=0
var waits:=0
var last_progress:=75.
var sightings:=0
var pitfalls:=0
var lamps:=[]
func logit(c:String):
	print("%d x:%.1f y:%.1f hp:%d %s"%[ticks,r.p.x,r.p.y,r.p.hp,c])
func input()->Dictionary:
	var a:=1.
	var j:=false
	var attack:=false
	var x:float=r.p.x
	var y:float=r.p.y
	if r.p.ground:
		for mark in JUMPS:
			if x>=mark and x<mark+22. and absf(last_jump_x-mark)>1.:
				j=true
				last_jump_x=mark
				break
		var t:Dictionary=r.platforms[r.support]
		if t.kind=="moving" and not t.vertical and not t.get("fragile",false):
			j=x>t.x1-12.
	if x<last_jump_x-15.:last_jump_x=-999.
	for m in r.mobs:
		if m.hp<=0.:continue
		if m.x > x-2 and m.x<x+45 and absf(m.y-y)<30.:
			attack=true
			if m.x<x+28. and m.kind!="stormflyer" and r.p.ground:a=0.
			break
	return {"axis":a,"jump":j,"hold":true,"attack":attack,"interact":r.near_exit()}
func step()->bool:
	var act:=input()
	var before:float=r.p.hp
	var ground:bool=r.p.ground
	if game!=null:
		if not game.conversation.is_empty():act={"interact":true}
		game.tick(act)
	else:r.step(act)
	ticks+=1
	if not ground and r.p.ground and r.support>=0:
		var t:Dictionary=r.platforms[r.support]
		var key:String=t.get("prop",t.kind+str(t.home_x0))
		visited[key]=1
		logit("land "+key)
	if before>r.p.hp:logit("hurt "+str(r.damage_events))
	if r.checkpoint_changed:
		logit("checkpoint "+str(r.checkpoint_id()))
		lamps.append(r.checkpoint_id())
	for event in r.trap_events:
		if event.cue=="omen":
			sightings+=1
			logit("omen")
	for hit in r.damage_events:
		if hit.source=="pit":pitfalls+=1
	if r.p.x>last_progress+10.:
		last_progress=r.p.x
		waits=0
	waits+=1
	if waits==450:
		logit("stuck "+str(r.p))
		return false
	return r.state=="play" and ticks<9200
func _initialize():
	call_deferred("go")
func go():
	var args:=OS.get_cmdline_user_args()
	var capture:=args.size()>2 and args[0]=="5"
	var sample:PackedStringArray=args[2].split(",") if capture else PackedStringArray()
	if "scene" in args or capture:
		game=load("res://minigames/dark_ruins/game/main.tscn").instantiate()
		game.embedded=true
		root.add_child(game)
		await process_frame
		game.manual=true
		game.enter_chapter(5,-1,true)
		game.command("magic_0")
		game.command("magic_confirm")
		r=game.run
		if capture:game.hud.touch=true
		print("SCENE ",r.state," active=",game.active," practice=",game.practice_live," magic=",game.saved.get("ash_magic"))
		assert(not game.practice_live and not game.practice_invincible)
	else:
		r=RUN.new()
		r.setup(MAP.new().build())
	while step():
		if not capture:continue
		if not str(ticks) in sample:
			game.update_follow_camera(1./60.)
			continue
		await process_frame
		await RenderingServer.frame_post_draw
		var path:=args[1].path_join("ch5_%02d.png"%(sample.find(str(ticks))+1))
		var img:=root.get_texture().get_image()
		var success:=img.save_png(path)==OK
		assert(success)
		logit(path)
	var missing:=[]
	for p in r.data.platforms:
		if p.kind=="shelf" and not visited.has(p.prop):missing.append(p.prop)
		if p.kind=="moving" and not visited.has("moving"+str(p.home_x0)):missing.append(p.home_x0)
	print("RESULT ",r.state," x=",r.p.x," hp=",r.p.hp," ticks=",ticks," omen=",sightings," checkpoint=",lamps," pits=",pitfalls," missed=",missing)
	var code:=0 if r.state=="won" and sightings==1 and pitfalls==0 and lamps==[0,1,2] and missing.is_empty() else 1
	if game!=null:
		# Let the victory cue finish its asynchronous track switch before teardown.
		for _i in 28:await process_frame
		game.set_game_active(false)
		game.music.close()
		for _i in 14:await process_frame
		game.queue_free()
		game=null
	r=null
	await process_frame
	await process_frame
	quit(code)

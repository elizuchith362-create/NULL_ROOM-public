extends SceneTree
const DIR:="res://minigames/dark_ruins/game/"
const RUN:=preload("res://minigames/dark_ruins/game/run.gd")
const NATIVE:=preload("res://minigames/dark_ruins/game/main.tscn")
var count:=0
var misses:Array[String]=[]
func check(ok:bool,name:String)->void:
	count+=1
	if not ok:misses.append(name)
func _initialize()->void:call_deferred(&"test")
func test()->void:
	var names:=["map","map_deep","map_ash","map_wind","map_storm","map_watcher"]
	var slots:=[[2,4,5,6],[1,2,4,5],[1,2,4,5],[0,1],[0,1,2],[0,1,2,3,4,5,6]]
	var counts:=[[1,1,0,0],[3,3,0,0],[3,3,1,0],[2,2,1,0],[2,2,2,0],[6,5,5,2]]
	var rosters:=[14,17,14,5,10,47]
	for i in names.size():
		var d:Dictionary=load(DIR+names[i]+".gd").new().build()
		var r:=RUN.new()
		r.setup(d)
		var lvl:="L%d "%(i+1)
		var fetched:=[0,0,0,0]
		for m:Dictionary in d.enemies:
			var j:=[ "ruin_archer","ruin_ram","ruin_leaper","ruin_caller"].find(m.get("kind",""))
			if j>=0:fetched[j]+=1
		check(fetched==counts[i],lvl+"new monsters "+str(fetched))
		check(rosters[i]==d.enemies.size(),lvl+"roster")
		check(slots[i].size()==d.checks.size(),lvl+"save lamps")
		for j in d.checks.size():
			var id:=int(d.checks[j].get("save_id",j))
			check(id==slots[i][j],lvl+"legacy ID")
			check(r.checkpoint_index(id)==j,lvl+"maps old slot")
			r.reset(j)
			check(r.checkpoint_id()==id,lvl+"loads old slot")
			var solid:=false
			for p:Dictionary in r.platforms:
				if p.kind not in ["rescue","moving"] and p.x0-.01<=r.p.x and p.x1+.01>=r.p.x and absf(p.y-r.p.y)<1.:solid=true
			check(solid,lvl+"safe save spawn")
		for p:Dictionary in r.platforms:
			check(float(p.x1)>float(p.x0),lvl+"span")
			check(is_finite(p.y) and is_finite(p.x0) and is_finite(p.x1),lvl+"finite")
		if i==1:check(d.has("mage_start") and d.has("mage_end"),lvl+"mage dialogue")
		if i==2:check(d.has("mage_end"),lvl+"mage dialogue")
		if i==5:check(d.get("doors",[]).is_empty(),lvl+"no redundant gates")
		print(lvl,"run initialized ",d.platforms.size()," surfaces; roster ",d.enemies.size())
	var game:=NATIVE.instantiate()
	game.set("embedded",true);root.add_child(game)
	await process_frame
	game.set("manual",true)
	for level in range(1,7):
		game.enter_chapter(level,-1,true)
		check(game.get("level_id")==level,"native setup L%d"%level)
		check(is_instance_valid(game.get("scenics")),"native art L%d"%level)
		game.visual(.01666667)
		await process_frame
	game.set_game_active(false)
	game.music.close()
	for frame in 20:await process_frame
	game.queue_free()
	await process_frame
	for frame in 45:await process_frame
	OS.delay_msec(350)
	print(count," checks; ",misses.size()," failures")
	for f in misses:print("FAIL ",f)
	quit(0 if misses.is_empty() else 1)

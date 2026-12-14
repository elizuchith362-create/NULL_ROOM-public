extends SceneTree
func _initialize()->void:
	go.call_deferred()
func go()->void:
	var Ctrl=load(get_script().resource_path.get_base_dir()+"/path.gd")
	var g=load("res://minigames/dark_ruins/game/main.tscn").instantiate()
	g.manual=true
	g.embedded=true
	root.add_child(g)
	var checklist=g.MAGIC.POOL.duplicate()
	print("Offered pool ",checklist)
	var ok:=true
	for n in 75:
		# Fresh, independent save per run; preserve the actual pool and three offers.
		g.saved.clear()
		seed(3104+n*719)
		g.auto_start_level(3)
		if g.hud.magic_offers.size()!=3 or g.run.state!="magic_select":
			print("Unexpected entry ",g.hud.magic_offers," ",g.run.state)
			ok=false
			break
		var next:=-1
		for i in 3:
			if g.hud.magic_offers[i] in checklist:next=i;break
		if next<0:continue
		var k:String=g.hud.magic_offers[next]
		g.preview_magic(next)
		g.confirm_magic()
		var c=Ctrl.new()
		var seen:=[]
		var rescued:=0
		for frame in 12500:
			var hp:int=g.run.p.hp
			var input=c.drive(g.run)
			if not g.conversation.is_empty():
				if not seen.has(g.conversation.kind):seen.push_back(g.conversation.kind)
				input.interact=true
			elif g.near_mage(g.mage_spot()):input.interact=true
			g.tick(input)
			if g.run.p.hp<hp and g.run.recovery>0:rescued+=1
			if g.run.state=="won" or g.run.p.hp<=0:break
		var pass_run:bool=g.run.state=="won" and rescued==0 and g.saved.get("level",0)==4 and g.saved.get("ash_mage_spoken",false) and seen==["ash_mage","exit"] and g.saved.get("ash_magic","")==k
		print(k," ",g.run.state," t=",g.run.clock," hp=",g.run.p.hp," pit=",rescued," dialogue=",seen," next=",g.saved.get("level",0)," pass=",pass_run)
		if not pass_run:
			print(g.saved)
			ok=false
			break
		checklist.erase(k)
		if checklist.is_empty():break
		await process_frame
	print("Uncovered: ",checklist)
	# Close audio before teardown; headless fixed-time steps can outrun
	# the worker's audio buffers at the end of a short-lived scene.
	g.music.close()
	g.queue_free()
	for i in 8:
		await process_frame
		OS.delay_msec(16)
	quit(0 if ok and checklist.is_empty() else 1)

extends SceneTree
const Map=preload("res://minigames/dark_ruins/game/map_watcher.gd")
const Run=preload("res://minigames/dark_ruins/game/run.gd")
const Boss=preload("res://minigames/dark_ruins/game/iron_oath.gd")
func _initialize(): call_deferred("go")
func go():
	var d:Dictionary=Map.new().build()
	var run=Run.new();run.setup(d)
	assert(run.mobs.size()==47)
	assert(d.checks.size()==7)
	for i in d.checks.size():
		assert(d.checks[i].save_id==i)
		run.reset(i)
		assert(run.support>=0)
		assert(run.checkpoint_id()==i)
	var b=Boss.new()
	assert(is_equal_approx(b.hp,56.25))
	for side in [-1.,1.]:
		b.face=side;b.hp=56.25;b.set_phase("guard",0)
		assert(is_equal_approx(b.receive(10.,true,b.x+side*20.),2.5))
		assert(is_equal_approx(b.receive(10.,false,b.x+side*20.),7.5))
		assert(is_equal_approx(b.receive(10.,true,b.x-side*20.),10.))
		assert(is_equal_approx(b.receive(10.,false,b.x-side*20.),10.))
		assert(b.feedback_text=="−10")
		b.set_phase("open",180)
		assert(is_equal_approx(b.receive(2.5,true,b.x+side*20.),2.5))
	assert(Boss.TURN_TICKS==16)
	b=Boss.new();b.face=-1.;b.set_phase("turn",Boss.TURN_TICKS)
	run.p.x=Map.BOSS_X+20.;run.p.y=Map.ARENA_Y
	for i in range(16):
		run.clock=i+1;b.resolve(run,false)
		if i<7:assert(b.face==-1.)
		else:assert(b.face==1.)
	assert(b.phase=="guard")
	print("Boss: exact HP, left/right shield & rear & open, and 16-tick turn passed")
	# The actual game scene creates and streams the new architecture.
	var game=load("res://minigames/dark_ruins/game/main.tscn").instantiate()
	game.embedded=true;game.manual=true;root.add_child(game)
	await process_frame
	game.enter_chapter(6,-1,true)
	var surface=game.scenics.surface
	for loc in [202.,5180.,8058.,13442.,19352.,24934.,28380.,28550.,32042.,39010.,Map.BOSS_X,Map.EXIT_X]:
		game.run.p.x=loc
		for p in game.run.platforms:
			if p.kind=="floor" and p.x0<=loc and loc<=p.x1:game.run.p.y=p.y;break
		game.reset_camera();game.visual(0.01666667)
		assert(surface._active.size()<=5)
		assert(surface._active.size()>0)
		await process_frame
		print("Native camera streamed ",loc," chunks ",surface._active.size())
	assert(surface._arcade_styles.get(151.)=="west_bell")
	assert(surface._arcade_styles.get(28294.)=="choir")
	game.music.close()
	game.queue_free()
	for i in range(8):await process_frame
	print("Native scene stream / roster / checkpoint contract passed")
	OS.delay_msec(350)
	quit()

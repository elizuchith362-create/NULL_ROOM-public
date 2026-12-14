extends SceneTree
# Run only the real chapter with ordinary player inputs. No teleport, stat writes,
# special debug actions, free abilities, invincibility, changing map, or skipping.
func _initialize():call_deferred("play")
func play():
	var g=load("res://minigames/dark_ruins/game/main.tscn").instantiate()
	g.embedded=true
	root.add_child(g)
	g.fx_snd=false
	g.manual=true
	g.level2_room_ready=true
	var args=OS.get_cmdline_user_args()
	var route=args[0] if args.size()>0 else "mill"
	var talk=not "skip" in args
	var delay=int(args[1]) if args.size()>1 else 0
	var noisy="detail" in args
	var start=int(args[2]) if args.size()>2 else -1
	g.saved={"level":2,"cleared_through":1,"cp":start,"complete":false}
	g.command("continue")
	g.set_process(false)
	var r=g.run
	var p=r.p
	var checks=[]
	var lines=[]
	var jumps=[]
	var hit_count=0
	var wet=0
	var traversed={}
	var all_slain=false
	if noisy:print("Start ",p.x,"/",p.y," state ",r.state," ",Array(r.mobs).map(func(m):return [m.kind,m.x,m.y,m.hp]))
	if g.level_id!=2 or g.practice_live or p.hp>5:
		printerr("Not a genuine level 2 load.")
		quit(1)
		return
	var last_request=-100
	var last_step=-100
	var last_said=false
	var far_x=p.x
	var gate_txt=""
	var last_panel=""
	var stills=[180,946,1700,2070,2730,3651,4325,5608,6470,7055,7600,7686,8780,10314,11000,11729] if "screens" in args else []
	for t in range(11200):
		var input={}
		var x=p.x
		var prev_hp=p.hp
		var prev_support=r.support
		var grounded=p.ground
		var active=not g.conversation.is_empty()
		if active:
			var line=g.conversation
			var label=line.kind+":"+str(g.conversation_index)
			if last_panel!=label:
				lines.append(label)
				if line.kind=="exit":gate_txt=line.lines[0].text
				if line.kind=="second":all_slain=line.all_slain
				if noisy:print(t," ",label, " ",line.lines[g.conversation_index].text)
				last_panel=label
			input={"interact":not last_said}
			last_said=input.interact
		elif (talk and g.near_mage(g.mage_spot())) or r.near_exit():
			input={"interact":true}
			last_said=true
		elif t>=delay:
			var takeoff=[980,1458,1605,2206,2706,2813,2964,3608,3870,4254,4918,5150,5258,5431,5530,6254,6978,7138,7294,7539,7620,7700,8336,8726,9058,9628,9960,10188,10874,11027]
			if route=="high":
				takeoff=[916,1101,1458,1605,1791,1932,2162,2645,2696,2964,3608,3870,4254,4918,5004,5117,5232,5431,5516,6151,6324,6978,7138,7294,7539,7620,7700,8336,8512,8616,8860,9058,9628,9868,9947,10188,10254,10785,10938]
			if route=="clear":
				takeoff=[957,1458,1605,1964,2162,2706,2813,2964,3608,3870,4254,4918,5004,5117,5232,5431,6151,6324,6978,7138,7294,7539,7620,7700,8336,8512,8616,8860,9058,9628,9868,9947,10188,10254,10785,10938]
			var jump=false
			if grounded and t-last_request>=9:
				for point in takeoff:
					if x>=point and x<=point+5:
						jump=true
						break
				if prev_support>=0 and r.platforms[prev_support].kind=="moving" and not r.platforms[prev_support].vertical and x>r.platforms[prev_support].x1-12:jump=true
				if prev_support>=0:
					var deck=r.platforms[prev_support]
					if deck.kind=="floor" and x>=float(deck.x1)-7.5:
						for edge in g.map.rises:
							if is_equal_approx(float(edge.s+20),float(deck.x1)) and edge.before-edge.after>8:jump=true
			var attack=false
			for m in r.mobs:
				if m.hp>0 and absf(m.y-p.y)<21 and m.x-x>0 and m.x-x<=34 and grounded:
					attack=true
					break
			var walk=("walk" in args and ((x>=150 and x<=350) or (x>1850 and x<2100) or (x>2240 and x<2460) or (x>3120 and x<3400) or (x>7800 and x<8030) or (x>11500 and x<11760)))
			if jump:
				if noisy:print(t," jump x %.1f y %.1f"%[x,p.y])
				last_request=t
				jumps.append(int(x))
			input={"jump":jump,"hold":true,"axis":1.0,"attack":attack,"walk":walk}
		g.tick(input)
		if r.checkpoint_changed and not checks.has(r.checkpoint_id()):checks.append(r.checkpoint_id())
		if r.support>=0:
			var pf=r.platforms[r.support]
			var key=pf.get("prop",pf.kind+"_"+str(int(pf.home_x0)))
			if pf.kind!="floor" and not traversed.has(key):traversed[key]=true
			if noisy and prev_support!=r.support and not grounded:print(t," landed %.1f at "%p.x,key)
		if p.hp<prev_hp:
			hit_count+=1
			if p.x+30.<x:wet+=1
			if noisy:print("Hit ",t," at %.1f to %.1f y %.1f hp "%[x,p.x,p.y],p.hp)
		if p.x>far_x+.1:
			far_x=p.x;last_step=t
		if not stills.is_empty():
			g.visual(1./60.)
			if p.x>=stills[0]:
				g.hud.touch=true
				g.hud_view()
				await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(OS.get_environment("OUT")+"/%05d.png"%stills.pop_front())
		if t-last_step>400 or r.state!="play":break
	print("L2 mode=",route," cp=",start," idle=",delay," state=",r.state," finish=",int(p.x)," y=",int(p.y)," elapsed_s=%.1f"%((r.elapsed-delay)/60.)," hp=",p.hp," hits=",hit_count," rescued=",wet," lamps=",checks," slain=",g.journey.get("slain",{}).size()," all_slain=",all_slain," jumps=",jumps.size()," panels=",lines," exit=",gate_txt)
	print("Stepped: ",traversed.keys())
	if noisy:print("Enemy IDs recorded before mage dialogue: ",g.journey.get("slain",{}).keys())
	var pass_test=r.state=="won" and wet==0 and (start!=-1 or checks==[1,2,4,5]) and (("守约" in gate_txt and "first:0" in lines and "second:0" in lines) if talk and start==-1 else ("尾随" in gate_txt and lines==["exit:0"]))
	if route=="clear" and talk and start==-1:pass_test=pass_test and all_slain and g.journey.slain.size()==17
	if route=="high" and start==-1:
		for deck in g.map.platforms:
			if deck.kind=="shelf" and not traversed.has(deck.prop):
				printerr("High route missed ",deck.prop)
				pass_test=false
	if route=="mill" and talk and start==-1:pass_test=pass_test and not all_slain
	g.set_game_active(false)
	g.music.close()
	g.queue_free()
	await process_frame
	OS.delay_msec(350)
	quit(0 if pass_test else 1)


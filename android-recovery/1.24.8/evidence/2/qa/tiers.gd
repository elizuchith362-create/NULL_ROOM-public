extends SceneTree
# Exercise the 1.24.8 native-UI viewport scaling formula in main_world.gd
# against the game scene, without needing to drive the parent bedroom.
func _initialize():call_deferred("capture")
func capture():
	var g=load("res://minigames/dark_ruins/game/main.tscn").instantiate()
	g.embedded=true
	root.add_child(g)
	g.fx_snd=false
	g.manual=true
	g.level2_room_ready=true
	g.saved={"level":2,"cleared_through":1,"cp":-1,"complete":false}
	g.command("continue")
	g.hud.touch=true
	g.set_process(false)
	root.scaling_3d_mode=Viewport.SCALING_3D_MODE_NEAREST
	var pixels=Vector2(root.size)
	var logical=root.get_visible_rect().size
	var cap=minf(1728./logical.x,972./logical.y)
	var ratio=minf(minf(pixels.x/logical.x,pixels.y/logical.y),cap)
	var errors=[]
	for i in 3:
		var size=pixels if i==2 else (logical*ratio*(.78 if i==0 else 1.)).round()
		root.scaling_3d_scale=minf(1.,maxf(size.x/pixels.x,size.y/pixels.y))
		for pose in [[1650.,24.,132],[6990.,30.,111],[7609.,-25.,131]]:
			g.run.p.x=pose[0];g.run.p.y=pose[1];g.run.p.ground=true
			g.run.clock=pose[2]
			g.run.motion_platforms()
			for j in g.map.sections.size():
				if pose[0]>=g.map.sections[j].x:g.run.section_index=j
			g.reset_camera()
			g.visual(1./60.);g.hud_view()
			await process_frame
			await RenderingServer.frame_post_draw
			var img=root.get_texture().get_image()
			var index="%d_%05d"%[i,pose[0]]
			img.save_png(OS.get_environment("OUT")+"/"+index+".png")
			var line="level 2 "+index+" screen="+str(pixels)+" logical="+str(logical)+" 3d="+str(size)+" scale="+str(root.scaling_3d_scale)
			# Measure actual water contribution at the bottom edge by comparing
			# the exact same frame with/without the water mesh. Ignore HUD pixels.
			if pose[1]>0:
				g.scenics.water.visible=false
				await process_frame
				await RenderingServer.frame_post_draw
				var dry=root.get_texture().get_image()
				g.scenics.water.visible=true
				var hit=0;var high=0
				var y=img.get_height()-2
				for x in range(5,img.get_width()-5,3):
					var p=img.get_pixel(x,y)
					var other=dry.get_pixel(x,y)
					if absf(p.g-other.g)+absf(p.r-other.r)+absf(p.b-other.b)>.04:hit+=1
					high+=1
				line+=" water pixels at bottom: %d/%d"%[hit,high]
				if hit<high*.15:errors.append(line)
			print(line)
	print("Edge failures: ",errors)
	g.queue_free()
	await process_frame
	quit(1 if not errors.is_empty() else 0)


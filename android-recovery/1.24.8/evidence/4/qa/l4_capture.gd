extends SceneTree
func _initialize():call_deferred("go")
func go():
 var g=load("res://minigames/dark_ruins/game/main.tscn").instantiate()
 g.manual=true;g.embedded=true;root.add_child(g)
 await process_frame
 g.enter_chapter(4,-1,true);g.command("magic_0");g.command("magic_confirm");g.hud.touch=true
 for label in ["4633:-78","4650:-34","3820:-61","1062:-46","2450:-158"]:
  var pair=label.split(":");g.run.p.x=float(pair[0]);g.run.p.y=float(pair[1])
  g.run.clock=75;g.run.motion_platforms();g.reset_camera();g.visual(0.)
  await process_frame
  await RenderingServer.frame_post_draw
  var file=OS.get_cmdline_user_args()[0]+"/"+label.replace(":","_")+".png"
  var result=root.get_texture().get_image().save_png(file)
  print(file," ",result)
 g.music.close();g.queue_free()
 for i in 5:await process_frame
 quit()

extends SceneTree
const MAP=preload("res://minigames/dark_ruins/game/map_wind.gd")
const RUN=preload("res://minigames/dark_ruins/game/run.gd")
func _initialize():call_deferred("go")
func go():
 var g=load("res://minigames/dark_ruins/game/main.tscn").instantiate()
 g.embedded=true;root.add_child(g)
 await process_frame
 g.manual=true
 g.enter_chapter(4,-1,true)
 var w=g.scenics.get_node("Woodland")
 var fail=0;var count=0
 for i in g.map.platforms.size():
  var p=g.map.platforms[i]
  if p.kind!="shelf":continue
  count+=1
  var part=w.get_node_or_null(p.prop)
  var ok=part!=null and part.get_meta("walk_span",Vector3.INF).distance_to(Vector3(p.x0,p.x1,p.y))<.02
  for rows in g.scenics.bins.values():
   for row in rows:
    if row[0]=="p" and row[4]=="shelf" and row[7]==i:ok=false
  print("one visible shelf ",p.prop," ",ok)
  if not ok:fail+=1
 # The actual animated lift ropes must attach to the cradle throughout a stroke.
 for c in [0,40,90,120,175]:
  g.run.clock=c;g.run.motion_platforms()
  g.scenics.paint(3860.,-65.,c,g.run.platforms,0)
  var lift=g.run._moving_tiles[1]
  var expected=(lift.y+128.)*.035
  for id in ["TackleWest","TackleEast"]:
   count+=1
   if not is_equal_approx(w.get_node(id).scale.y,expected):fail+=1
 # Re-render an identical camera coordinate; parallax cannot accumulate offsets.
 g.scenics.paint(2300.,-146.,75,g.run.platforms,0)
 var pos=[]
 for layer in g.scenics.planes:
  for mesh in layer.draw:pos.append(mesh.position)
 g.scenics.paint(2300.,-146.,75,g.run.platforms,0)
 var current=[]
 for layer in g.scenics.planes:
  for mesh in layer.draw:current.append(mesh.position)
 count+=1
 var stable=pos==current
 print("stable camera=",stable)
 if not stable:fail+=1
 print("Checks=",count," failures=",fail)
 g.music.close()
 g.queue_free()
 for i in 10:
  await process_frame
  OS.delay_msec(12)
 quit(0 if fail==0 else 1)

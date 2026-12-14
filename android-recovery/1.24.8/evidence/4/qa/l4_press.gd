extends SceneTree
const Run=preload("res://minigames/dark_ruins/game/run.gd")
const Map=preload("res://minigames/dark_ruins/game/map_wind.gd")
func _initialize():
 for head in [-58.]:
  var hits=[]
  for route in ["deck","floor"]:
   var r=Run.new()
   var d=Map.new().build()
   for t in d.traps:
    if t.x==4652.:t.head=head
   r.setup(d)
   r.p.x=4652.
   var y=-78. if route=="deck" else -34.
   for idx in r.platforms.size():
    var p=r.platforms[idx]
    if p.kind==("shelf" if route=="deck" else "floor") and p.x0<4652. and p.x1>4652.:
     r.support=idx;r.p.y=y;break
   var hits_n=0
   for tick in 500:
    r.step({})
    for hit in r.damage_events:
     if hit.target=="hero":hits_n+=1
    if r.state=="dead":break
   hits.append([route,r.p.hp,hits_n,r.p.x,r.p.y])
  print("head ",head," ",hits)
 quit()

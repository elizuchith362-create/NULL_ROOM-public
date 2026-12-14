extends SceneTree
const Run=preload("res://minigames/dark_ruins/game/run.gd")
const Map=preload("res://minigames/dark_ruins/game/map_wind.gd")
const LAUNCH=[276.,391.,540.,741.,833.,1015.,1314.,1508.,1671.,1767.,1995.,2232.,2352.,2443.,2829.,3356.,3719.,3789.,3974.,4533.,4754.,5090.]
func _initialize():call_deferred("test")
func test():
 var r=Run.new()
 r.setup(Map.new().build())
 var args=OS.get_cmdline_user_args()
 var phase:int=int(args[0]) if args.size()>0 else 0
 var shift:float=float(args[1]) if args.size()>1 else 0.
 var last_jump:float=-999.
 var visited:={}
 var checks=[]
 var pitfalls:=0
 var last_support:=-1
 var highest:float=r.p.x
 var stalled:=0
 for i in 9500:
  var p:Dictionary=r.p
  var x:float=p.x
  var s:Dictionary=r.platforms[r.support] if r.support>=0 else {}
  var jump:=false
  var axis:=1.
  var attack:=false
  if i<phase:axis=0.
  if p.ground:
   if x>=4326. and x<4340. and s.kind=="floor":
    var ferry:Dictionary=r._moving_tiles[-1]
    var next_x:float=ferry.home_x0+sin(TAU*(r.clock+27.)/ferry.period+ferry.phase)*ferry.amp
    axis=0. if next_x>4390. else 1.
    jump=axis>0.
   if not args.has("low") and x>=4590. and x<4600. and s.kind=="floor":jump=true
   for mark in LAUNCH:
    if x>=mark+shift and x<mark+shift+9. and absf(last_jump-mark)>1.:
     jump=true;last_jump=mark;break
   if r.support>=0:
    if s.kind=="moving":
     if s.vertical:
      axis=0. if x>=s.x1-11. else 1.
      jump=x>=s.x1-11. and s.y<-70.
     elif not s.get("fragile",false):
      axis=0. if x>=s.x1-10. else 1.
      jump=x>=s.x1-10. and s.x1>=4454.
    if s.kind=="floor" and s.x1-x<7. and s.x1 in [216.,409.,1030.,1526.,1685.,2250.,2370.,3776.,4550.]:jump=true
   for m in r.mobs:
    if m.hp>0 and absf(m.y-p.y)<25. and m.x-x>0. and m.x-x<34.:
     attack=true
     break
  if x<last_jump-22.:last_jump=-999.
  r.step({"axis":axis,"jump":jump,"hold":true,"attack":attack,"interact":r.near_exit()})
  if r.support>=0 and r.support!=last_support:
   var tile:Dictionary=r.platforms[r.support];var key=tile.get("prop",tile.kind+str(tile.home_x0))
   visited[key]=1
   if not args.has("quiet"):print(i," x=",r.p.x," y=",r.p.y," land ",key," hp=",r.p.hp)
  last_support=r.support
  if r.checkpoint_changed:checks.append(r.checkpoint_id())
  for hit in r.damage_events:
   if hit.source=="pit":pitfalls+=1
   if not args.has("quiet"):print(i," x=",r.p.x," damage ",hit.source)
  if r.p.x>highest+.5:highest=r.p.x;stalled=0
  else:stalled+=1
  if stalled>500 or r.state!="play":break
 print("RESULT ",r.state," x=",r.p.x," hp=",r.p.hp," checks=",checks," pits=",pitfalls," visited=",visited.keys())
 quit(0 if r.state=="won" and pitfalls==0 and (args.has("low") or visited.has("BorderDeck")) else 1)

extends SceneTree
func _initialize():call_deferred("go")
func go():
 var g=load("res://minigames/dark_ruins/game/main.tscn").instantiate()
 g.embedded=true
 root.add_child(g)
 await process_frame
 g.manual=true
 g.fx_snd=false
 g.enter_chapter(6,-1,true)
 g.command("magic_0")
 g.command("magic_confirm")
 var r=g.run
 var b=g.watcher
 print("start ",r.state," ",g.saved.get("ash_magic"))
 var lamps=[]
 var flights=[]
 var pits=0
 var exit_seen=false
 if g.practice_live or g.practice_invincible or r.checkpoint!=-1 or r.p.x!=75. or r.p.hp!=5 or r.state!="play":
  printerr("Unexpected starting state")
  quit(1)
  return
 var track=[]
 for s in r.platforms:
  if s.kind!="rescue" and not s.has("arcade"):track.append(s)
 var goal=null
 var best=0.
 var last=0
 var prev=""
 for i in 48000:
  var p=r.p
  var x=p.x
  var y=p.y
  var a=1.
  var j=false
  var hit=false
  var hp=p.hp
  if x>best+4 or y < -555 and i%500==0:
   best=x;last=i
  if b.phase!="dormant" and not b.defeated():
   last=i
   var dx=b.x-x
   a=sign(dx) if abs(dx)>21 else 0.
   hit=abs(dx)<37
   j=p.ground and ((b.phase in ["hammer_tell","quake_tell","bash_tell"] and b.frames<=11) or (b.phase in ["charge","charge_tell","rebound"] and abs(dx)<74 and (b.phase=="charge" or b.frames<8)))
   if prev!=b.phase:
    print(i," ",b.phase," ",b.hp," x ",x," dx ",dx," hp ",hp)
    prev=b.phase
  else:
   if p.ground and r.support>=0:
    var s=r.platforms[r.support]
    goal=null
    var idx=track.find(s)
    if idx>=0 and idx+1<track.size():
     var t=track[idx+1]
     if t.has("flight"):
      var aim=clamp((t.x0+t.x1)/2,s.x0+6,s.x1-6)
      a=sign(aim-x) if abs(aim-x)>2 else 0.
      j=abs(aim-x)<4
     elif s.x1-x<6 and (t.x0>s.x1 or t.y<s.y-8):
      j=true
      if t.get("fitting","")=="piston":j=t.y-y > -38 and t.y-y<1
      if s.get("fitting","")=="piston":j=t.y-y > -43
      if t.get("fitting","")=="trolley":j=t.x0-x<42
      if s.get("fitting","")=="trolley":j=t.x0-x<45
      if not j:a=0.
     if j:goal=t
    for h in r.data.hazards:
     if h.x0>=x and h.x0-x<22:j=true
    for m in r.mobs:
     if m.hp>0 and m.x>=x and m.x-x<31 and abs(m.y-y)<26:j=true
   if goal!=null and not p.ground:
    var aim=goal.x1-6
    if goal.has("flight"):aim=(goal.x0+goal.x1)/2
    a=sign(aim-x) if abs(aim-x)>3 else 0.
  g.tick({"axis":a,"jump":j,"hold":true,"attack":hit,"interact":r.near_exit() or not g.conversation.is_empty()})
  if r.checkpoint_changed and not lamps.has(r.checkpoint_id()):lamps.append(r.checkpoint_id())
  if r.support>=0 and p.ground:
   var flight=r.platforms[r.support].get("flight",0)
   if flight>0 and not flights.has(flight):flights.append(flight)
  for event in r.damage_events:
   if event.source=="pit":pits+=1
  if g.conversation.get("kind","")=="exit":exit_seen=true
  if hp!=p.hp or r.checkpoint_changed:print(i," x ",x," y ",y," hp ",p.hp," cp ",r.checkpoint," ",r.damage_events)
  if i-last>420 or r.state!="play" or p.hp<=0:break
 print("RESULT ",r.state," ticks=",r.clock," hp=",r.p.hp," lamps=",lamps," pits=",pits," boss=",b.hp," flights=",flights," summit=",r.p.y," exit_dialogue=",exit_seen)
 var ok=r.state=="won" and lamps==[0,1,2,3,4,5,6] and b.defeated() and exit_seen and r.p.hp>0 and flights.size()==20 and pits==0
 for frame in 30:await process_frame
 g.set_game_active(false)
 g.music.close()
 for frame in 16:await process_frame
 g.queue_free()
 for frame in 45:await process_frame
 OS.delay_msec(350)
 quit(0 if ok else 1)

extends SceneTree
const Run=preload("res://minigames/dark_ruins/game/run.gd")
const Map=preload("res://minigames/dark_ruins/game/map.gd")
const MARKS=[596.,918.,1148.,1366.,1518.,1639.,2230.,2440.,2794.,3036.,3096.,3252.,3455.,4004.,4128.,4156.,4490.,5642.,5872.,6519.,6744.,6836.,6964.,7052.,7802.,7898.,8206.,8322.,8410.,8734.,8849.,9020.,9132.,9635.,9766.,10242.,10360.]
func _initialize():
	var r=Run.new()
	r.setup(Map.new().build())
	var hp:float=r.p.hp
	var x_old:float=r.p.x
	var stalled:=0
	var last_mark:=-1000.
	var visited:={}
	var moving_visited:={}
	for t in range(18000):
		var x:float=r.p.x; var y:float=r.p.y
		var jump:=false;var attack:=false;var move:=1.
		var p:Dictionary={}
		if r.support>=0:p=r.platforms[r.support]
		var moving:bool=p.get("kind","")=="moving"
		if r.p.ground:
			for a in MARKS:
				if x>=a and x<a+8 and absf(last_mark-a)>1:
					jump=true; last_mark=a;break
			if x>4910-20 and x<5026 and not moving:
				var pf:Dictionary=r._moving_tiles[0]
				if x>4907 and pf.x0-x>51:move=0.
				if x>=4901 and pf.x0-x<=51:jump=true
			if x>5160-5 and x<5288 and not moving and x>=5166:jump=true
			if moving and x>=p.x1-13:jump=true
			for m in r.mobs:
				if m.hp>0 and m.x>x and m.x<x+38 and absf(m.y-y)<29:
					attack=true
					if m.x<x+19:jump=true
			if not p.is_empty() and r.p.vx==0 and p.x1-x<8 and not moving:jump=true
		r.step({"axis":move,"jump":jump,"hold":true,"attack":attack,"interact":r.near_exit()})
		if r.support>=0:
			var pf:Dictionary=r.platforms[r.support]
			if pf.kind=="moving":moving_visited[pf.home_x0]=true
			if pf.has("prop") and not visited.has(pf.prop):
				visited[pf.prop]=true
				print("support ",pf.prop," tick ",t)
		if hp!=r.p.hp:
			print("hp ",r.p.hp," x ",r.p.x," y ",r.p.y," damage ",r.damage_events)
			hp=r.p.hp
		if r.checkpoint_changed:print("cp ",r.checkpoint_id())
		if r.p.x>x_old+12.:
			stalled=0;x_old=r.p.x
		else:stalled+=1
		if stalled>350 or r.state!="play":
			print("end ",r.state," tick ",t," x ",r.p.x," y ",r.p.y," hp ",r.p.hp," support ",r.support," visited ",visited," moving ",moving_visited)
			quit(0 if r.state=="won" else 1)
			return
	print("TIME")
	quit(1)

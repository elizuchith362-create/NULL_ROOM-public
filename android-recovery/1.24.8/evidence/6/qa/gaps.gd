extends SceneTree
const Map=preload("res://minigames/dark_ruins/game/map_watcher.gd")
const Run=preload("res://minigames/dark_ruins/game/run.gd")
func _initialize():call_deferred("go")
func isolated(d:Dictionary,a:Dictionary,b:Dictionary)->Dictionary:
	var out:=d.duplicate(false)
	out.platforms=[a.duplicate(true),b.duplicate(true)]
	out.enemies=[]
	out.patrol_posts=[]
	out.hazards=[]
	out.traps=[]
	out.checks=[]
	out.sections=[]
	out.start={"x":a.x0,"y":a.y,"lane":0}
	return out
func try_jump(r,a,b,clock,delta,axis):
	r.reset(-1);r.clock=clock;r.motion_platforms()
	var source:Dictionary=r.platforms[0]
	var dest:Dictionary=r.platforms[1]
	var edge:float=source.x1 if axis>0 else source.x0
	# When shelves overlap, start directly under the destination.
	var overlap:float=minf(source.x1,dest.x1)-maxf(source.x0,dest.x0)
	var px:float=edge-axis*delta
	if overlap>12.:
		px=(minf(source.x1,dest.x1)+maxf(source.x0,dest.x0))*.5
		axis=0.
	r.p.x=px;r.p.y=source.y;r.p.vy=0.;r.p.vx=axis*Run.SPEED
	r.p.ground=true;r.support=0;r.run_intent=9
	for i in range(70):
		var center:float=(r.platforms[1].x0+r.platforms[1].x1)*.5
		var forward:float=axis if axis!=0. else signf(center-r.p.x)
		if axis!=0. and (center-r.p.x)*axis<2.:forward=0.
		r.step({"jump":i==0,"hold":true,"axis":forward})
		if i>0 and r.p.ground:
			return r.support==1
	return false
func pair_check(d,a,b):
	var r=Run.new();r.setup(isolated(d,a,b))
	var moving:bool=a.kind=="moving" or b.kind=="moving"
	var axis:float=signf((b.x0+b.x1)-(a.x0+a.x1))
	if axis==0.:axis=1.
	var hits:=0
	var phase_count:=36 if moving else 1
	for phase in range(phase_count):
		var ok:=false
		for delta in [0.,1.,3.,5.,8.,12.]:
			if try_jump(r,a,b,phase*7,delta,axis):
				ok=true;break
		if ok:hits+=1
	return [hits,phase_count]
func go():
	var d:Dictionary=Map.new().build()
	var failure:=0
	for g:Dictionary in d.gaps:
		var seq:=[]
		for t:Dictionary in d.platforms:
			if t.kind=="floor" and (is_equal_approx(t.x1,g.x) or is_equal_approx(t.x0,g.x+g.width)):
				seq.append(t)
			elif t.has("fitting") and t.x0>=g.x and t.x1<=g.x+g.width:
				seq.append(t)
		seq.sort_custom(func(a,b):return a.x0<b.x0)
		assert(seq.size()>=3)
		for i in range(seq.size()-1):
			var a:Dictionary=seq[i];var b:Dictionary=seq[i+1]
			var res:Array=pair_check(d,a,b)
			if res[0]==0:failure+=1
			print("GAP ",g.x," ",a.get("fitting","bank")," -> ",b.get("fitting","bank")," ",res)
	var tower:=[]
	for t:Dictionary in d.platforms:
		if t.get("flight",0)>0:tower.append(t)
	for i in range(tower.size()-1):
		var res:Array=pair_check(d,tower[i],tower[i+1])
		print("TOWER ",i+1," -> ",i+2," ",res)
		if res[0]==0:failure+=1
	print("FAILURES ",failure)
	quit(1 if failure else 0)

extends SceneTree
const Run=preload("res://minigames/dark_ruins/game/run.gd")
const Map=preload("res://minigames/dark_ruins/game/map_ash.gd")

func _initialize()->void:
	var Ctrl=load(get_script().resource_path.get_base_dir()+"/path.gd")
	var ok:=true
	for arg in OS.get_cmdline_user_args():
		var parts=arg.split(":")
		var cp:=int(parts[0])
		var c=Ctrl.new()
		c.reaction_shift=float(parts[1]) if parts.size()>1 else 0.
		c.branch=parts.size()<3
		var r=Run.new()
		r.setup(Map.new().build())
		if cp>0:r.reset(r.checkpoint_index(cp))
		var rescued:=0
		var route:=[]
		for frame in 12500:
			var hp:float=r.p.hp
			r.step(c.drive(r))
			if r.p.hp<hp and r.recovery>0:rescued+=1
			if r.support>=0:
				var p:Dictionary=r.platforms[r.support]
				if p.has("prop") and not route.has(p.prop):route.push_back(p.prop)
			if r.state=="won" or r.p.hp<=0:break
		print(arg," ",r.state," ",r.clock,"t ",r.p.x," hp=",r.p.hp," pit=",rescued," supports=",route)
		ok=ok and r.state=="won" and rescued==0
	quit(0 if ok else 1)

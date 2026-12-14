extends SceneTree
## Focused phase sweeps: reset to an approach bank and vary the mechanism
## clock. Complete unmodified level input is tested separately in pilot.gd.
const G="res://minigames/dark_ruins/game/"
var run=preload("res://minigames/dark_ruins/game/run.gd").new()
var map=preload("res://minigames/dark_ruins/game/map_storm.gd").new().build()
var failed:=false
func _initialize():call_deferred("go")
func run_up(x:float,y:float,start:int)->void:
	map.start.x=x
	map.start.y=y
	run.setup(map)
	run.clock=start
	run.motion_platforms()
func gate(bottom:bool)->bool:
	run_up(3200.,0.,0)
	var used:=false
	var total:=0
	for t in 145:
		var jump:bool=not used and not bottom and run.p.x>3230.
		if jump:used=true
		run.step({"axis":1.,"jump":jump,"hold":true})
		for v in run.trap_events:
			if v.cue=="omen":
				print("gate x=",run.p.x,", y=",run.p.y," mobs=",run.mobs.size()," traps=",run.trap_started)
				if absf(run.p.y-(0. if bottom else -47.))>.1:return false
				total+=1
	return total==1 and run.storm_door and run.mobs.size()==12 and run.trap_started.size()==1
func phase(lift:bool,offset:int,timing:float)->bool:
	run_up(2259. if lift else 1018.,-27. if lift else 30.,offset)
	var marks:Array=[2292.,2366.,2440.,2508.] if lift else [1068.]
	var i:=0
	for t in 230:
		var jump:=false
		if run.p.ground:
			if i<marks.size() and run.p.x>=marks[i]+timing:
				jump=true
				i+=1
			elif not lift and i==1 and run.support>=0:
				var p=run.platforms[run.support]
				if p.kind=="moving" and run.p.x>p.x1-12.+timing:
					jump=true
					i+=1
		run.step({"axis":1.,"jump":jump,"hold":true})
		if run.p.hp<5:return false
		if run.p.x>(2560. if lift else 1215.) and run.p.ground:return true
	return false
func go():
	for lift in [false,true]:
		var period:=145 if lift else 157
		for timing in [-4.,0.,4.]:
			var missed:=[]
			for i in period:
				if not phase(lift,i,timing):missed.append(i)
			print("pair: ", "mill" if lift else "cable"," offset ",timing," success ",period-missed.size(),"/",period," missed: ",missed.slice(0,14))
			if timing==0 and not missed.is_empty():failed=true
	for bottom in [false,true]:
		if not gate(bottom):failed=true
	print("TIDE ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)


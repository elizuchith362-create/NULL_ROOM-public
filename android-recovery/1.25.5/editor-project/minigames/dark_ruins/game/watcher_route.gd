extends RefCounted
## Lower street gates have a roof bypass. Latches only open from the far side.
const HEIGHT_MARGIN:=2.
var gates:Array=[]
var notes:Array=[]
var open:Dictionary={}
var prompt:Dictionary={}
var shaft_wall:Dictionary={}
var lifts:Array[int]=[]

func reset(data:Dictionary,stored:Variant)->void:
	gates=data.get("doors",[])
	shaft_wall=data.get("shaft_wall",{})
	lifts.clear()
	if int(data.get("id",-1))==6:
		for i in data.platforms.size():
			var tile:Dictionary=data.platforms[i]
			if tile.kind=="moving" and tile.get("vertical",false):lifts.append(i)
	notes=data.get("landmarks",[])
	open=stored.duplicate() if stored is Dictionary else {}
	prompt={}

func closest(px:float,py:float)->Dictionary:
	for g:Dictionary in gates:
		if absf(px-float(g.crank_x))<30. and absf(py-(float(g.y)-21.))<25. and not is_open(g.id):
			return {"text":"从这边能抬起"+str(g.name),"key":"E / 交互","crank":g.id}
		if absf(px-float(g.x))<85. and absf(py-float(g.y))<27. and not is_open(g.id):
			return {"text":"栅门锁着。左边的矮檐能绕到门后。","key":"左上方"}
	return {}

func is_open(id:int)->bool:
	return bool(open.get(str(id),false))

func interact(px:float,py:float)->bool:
	var t:=closest(px,py)
	if not t.has("crank"):return false
	open[str(t.crank)]=true
	return true

# RUN knows the new height of each lift, so a deck which rose through the
# previous foot position may no longer be below either sampled endpoint.
# Complete just that narrow missed interval with a relative segment test;
# never interfere with a normal landing, upward jump, drop-through or skill.
func _catch_rising_deck(run,oldx:float,oldy:float)->void:
	var p:Dictionary=run.p
	if p.ground or p.vy<=0. or p.y<=oldy or run.drop>0 or run.state!="play":return
	if run.skills!=null and not run.skills.ground_ok():return
	for i:int in lifts:
		if i==run.ignore:continue
		var deck:Dictionary=run.platforms[i]
		if deck.lane!=p.lane or oldy<=deck.y+.0001:continue
		if p.x+run.HALF<=deck.x0 or p.x-run.HALF>=deck.x1:continue
		var prior:float=deck.home_y+deck.amp*sin(TAU*float(run.clock-1)/float(deck.period)+float(deck.phase))
		if oldy>prior+.0001:continue
		var before:=maxf(0.,prior-oldy)
		var at_x:=lerpf(oldx,p.x,before/(before+float(p.y)-float(deck.y)))
		if at_x+run.HALF<=deck.x0 or at_x-run.HALF>=deck.x1:continue
		p.y=deck.y
		p.vy=0.
		p.ground=true
		run.support=i
		run.land=6
		if run.buffer>0 and run.knock==0:run.jump()
		if p.state=="fall":
			p.state="land" if p.ground else "takeoff"
			p.phase=0
		return

func block(run,oldx:float,oldy:float)->void:
	if not lifts.is_empty():_catch_rising_deck(run,oldx,oldy)
	var px:float=run.p.x
	var py:float=run.p.y
	# The west masonry ends at the entrance lintel. Once inside the shaft,
	# it stops a missed turn from ejecting the hero past all five galleries.
	# Walking through the base arch in either direction remains unrestricted.
	if not shaft_wall.is_empty() and oldy<=shaft_wall.sill and oldx>=shaft_wall.x-12. and px<shaft_wall.x:
		run.p.x=shaft_wall.x
		run.p.vx=maxf(float(run.p.vx),0.)
		px=run.p.x
	for g:Dictionary in gates:
		if is_open(g.id):continue
		var gx:float=g.x
		var lo:=gx-7.
		var hi:=gx+7.
		var top:float=g.y-g.h
		if minf(py,oldy)<=top-HEIGHT_MARGIN:continue
		if (oldx<=lo and px>lo) or (oldx<gx and px>=gx):
			run.p.x=lo
			run.p.vx=0.
		elif (oldx>=hi and px<hi) or (oldx>gx and px<=gx):
			run.p.x=hi
			run.p.vx=0.

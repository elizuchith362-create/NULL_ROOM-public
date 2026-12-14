extends RefCounted
## QA-only forward run. Only sends inputs; never changes the map, enemies or player.
const LAUNCH = [302.,964.,1118.,1225.,1556.,1682.,1858.,2560.,2711.,3138.,3448.,3978.,4168.,4500.,4724.,5150.,5241.,5341.,5406.,6110.,6740.,6866.,6990.,7630.,7960.,8020.,8207.,9160.,9374.,9870.,10156.,10484.,10652.,10801.,11570.,11610.,12520.,12656.,12790.]
var branch:=true
var reaction_shift:=0.

func drive(r)->Dictionary:
	var p:Dictionary=r.p
	var x:float=p.x
	var jump:=false
	var move:=1.
	var attack:=false
	var is_platform:bool=r.support>=0 and r.platforms[r.support].kind=="moving"
	if p.ground:
		var top:float=r.platforms[r.support].y if r.support>=0 else 0.
		for at in LAUNCH:
			if not branch and at in [302.,4168.,5406.,6740.]:continue
			if x>=at+reaction_shift and x<at+reaction_shift+8.:jump=true
		if p.vx==0 and r.support>=0 and r.platforms[r.support].x1-x<=6. and not is_platform:jump=true
		var distance:=500.
		var enemy:Dictionary={}
		for m in r.mobs:
			var diff:float=m.x-x
			if m.hp>0 and diff>0 and diff<distance and absf(m.y-p.y)<31:
				distance=diff
				enemy=m
		if not enemy.is_empty():
			var warn:bool=enemy.kind=="ruin_ram" and (enemy.mode=="charge" or (enemy.mode=="windup" and enemy.age>=31))
			if distance<=(68. if warn else (55. if enemy.kind=="ruin_archer" and enemy.mode=="windup" and enemy.age>39 else 34.)):jump=true
			if distance<20. or (enemy.kind=="ruin_leaper" and distance<51.):
				attack=true
				if enemy.kind=="ruin_leaper":jump=false
		if x>9308. and x<9556. and (is_platform or top> -40.):
			var tile:Dictionary=r._moving_tiles[-1]
			if is_platform:
				if x-tile.x0>67.:move=0.
				jump=tile.x1>9516 and x-tile.x0>61.
				if jump:move=1.
			else:jump=x>=9314.
	return {"axis":move,"hold":true,"jump":jump,"attack":attack,"interact":r.near_exit()}

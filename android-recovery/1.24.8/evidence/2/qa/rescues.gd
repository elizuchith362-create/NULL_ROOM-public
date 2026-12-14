extends SceneTree
# Isolate each pit sensor: let gravity and the actual rescue collision resolve
# a fall, from three impact locations below the reachable structures.
const GAME="res://minigames/dark_ruins/game/"
func _initialize():
	var m=load(GAME+"map_deep.gd").new().build()
	var r=load(GAME+"run.gd").new()
	r.setup(m)
	var errors=[]
	var n=0
	for tile in m.platforms:
		if tile.kind!="rescue":continue
		for x in [tile.x0+12.,(tile.x0+tile.x1-18.)*.5,tile.x1-27.]:
			r.reset(-1)
			r.mobs.clear()
			r.p.x=x
			r.p.y=tile.y-2.4
			r.p.ground=false
			r.support=-1
			for _j in 48:r.step({})
			var p=r.p
			n+=1
			if p.hp!=4 or not p.ground or r.support<0 or absf(p.x-tile.return_x)>.2 or absf(p.y-tile.return_y)>.2:
				errors.append([x,p.x,p.y,p.hp,r.support])
		print("Pit @",tile.x0+6," → ",tile.return_x,",",tile.return_y," on ",r.platforms[r.support].get("prop",r.platforms[r.support].kind))
	print("Pits: safe after 48 ticks and exactly 1 HP lost ",n-errors.size(),"/",n," ",errors)
	quit(1 if errors.size() or n!=30 else 0)


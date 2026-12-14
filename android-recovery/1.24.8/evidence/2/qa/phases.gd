extends SceneTree
# Isolated crossing fixture, not an end-to-end playthrough. Sweep phase and
# takeoff error at each moving gap independently. No changes to player physics.
const GAME="res://minigames/dark_ruins/game/"
func _initialize():
	var m=load(GAME+"map_deep.gd").new().build()
	var r=load(GAME+"run.gd").new()
	r.setup(m)
	var errors=[]
	var n=0
	for bank in [[3570,3608,3731,165],[7506,7539,7741,188],[8680,8726,8850,142]]:
		m.start.x=bank[0]
		m.start.y=0
		for off in [0.,-3.,3.]:
			var misses=[]
			for phase in int(bank[3]):
				r.reset(-1)
				r.mobs.clear()
				r.clock=phase
				var used=0
				var ok=false
				for t in 225:
					var p=r.p
					var launch=false
					if p.ground and r.support>=0:
						var deck=r.platforms[r.support]
						if deck.kind=="floor":
							if p.x>=bank[2]+4 and absf(p.y)<.1:
								ok=used==(2 if bank[3]==188 else 1)
								break
							launch=p.x>=bank[1]+off
						elif deck.kind=="moving":
							launch=p.x>=deck.x1-12.+off
							if launch:used+=1
					r.step({"axis":1.,"hold":true,"jump":launch})
					if r.p.hp<5:break
				n+=1
				if not ok:
					misses.append(phase)
					errors.append([bank[0],phase,off,r.p.x,used])
			print("Gap ",bank[0]," offset ",off," passes ",bank[3]-misses.size(),"/",bank[3]," failures ",misses.slice(0,8))
	print("Motion phases + early/on-time/late takeoff: ",n-errors.size(),"/",n," ",errors.slice(0,6))
	quit(1 if errors.size() else 0)


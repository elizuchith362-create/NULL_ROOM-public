extends RefCounted
## Watcher — a continuous processional road from the market to the tower.
## The slot, landmark and lantern coordinates are shared with the v2 saves.
const HUNTER=preload("res://minigames/dark_ruins/game/blade_pursuer.gd")
const FLIER=preload("res://minigames/dark_ruins/game/storm_bat.gd")
const START:=75.
const LATE_SHIFT:=37750.
const ARENA_LEFT:=2731.+LATE_SHIFT
const ARENA_RIGHT:=3019.+LATE_SHIFT
const ARENA_Y:=-513.
const BOSS_X:=2918.+LATE_SHIFT
const TOWER_START:=3110.+LATE_SHIFT
const EXIT_X:=3376.+LATE_SHIFT
const EXIT_Y:=-1467.
const BUILD_END:=3436.+LATE_SHIFT
# Half-pace through the west store, climb past the cells, reverse around
# the oath relief, cross below the bell and finish on the eastern parapet.
# The long platforms catch falls and provide room to read the next turn.
const FLIGHTS:=[
	[3138.,3238.,597.],[3262.,3320.,641.],[3338.,3427.,688.],[3110.,3436.,734.],
	[3311.,3426.,780.],[3140.,3290.,827.],[3110.,3436.,871.],[3134.,3193.,916.],
	[3211.,3277.,960.,6.],[3297.,3353.,1006.],[3372.,3424.,1053.],[3110.,3436.,1100.],
	[3293.,3425.,1147.],[3214.,3273.,1191.],[3118.,3191.,1237.],[3110.,3436.,1282.],
	[3122.,3176.,1327.],[3191.,3258.,1374.,7.],[3276.,3418.,1420.],[3120.,3436.,-EXIT_Y],
]
const DISTRICTS:=[20.,6750.,14250.,22300.,30050.,2415.+LATE_SHIFT,TOWER_START,BUILD_END]
# The seven save IDs are deliberately unchanged. Revision 1 migration lives in main.
const REVISION:=2
var d:Dictionary={}
var x:=20.
var y:=0.
func tile(a:float,b:float,h:float,kind:String="floor",extra:Dictionary={})->Dictionary:
	var p:={"x0":a,"x1":b,"y":h,"kind":kind,"lane":0,"s0":a-20.,"s1":b-20.,"home_y":h,"home_x0":a,"home_x1":b}
	p.merge(extra,true)
	return p

func mark(px:float,py:float)->Dictionary:
	return {"x":px,"y":py,"lane":0,"route":px-START,"s":px-20.}

func road(to:float)->void:
	if to>x:d.platforms.append(tile(x,to,y))
	x=to

func rise(to:float,dy:float)->void:
	road(to)
	var before:=y
	y+=dy
	d.rises.append({"s":x-20.,"x":x,"lane":0,"before":before,"after":y})


func cut(at:float,w:float,beam:float=0.,travel:float=0.,period:int=155)->void:
	road(at)
	var to:=at+w
	d.platforms.append(tile(at-5.,to+24.,y+68.,"rescue",{"return_x":at-36.,"return_y":y}))
	d.gaps.append({"a":at-20.,"x":at,"width":w,"lane":0,"y":y,"dy":0.,"moving":1 if beam>0. else 0})
	if beam>0.:
		var left:=at+(w-beam)*.5
		d.platforms.append(tile(left,left+beam,y,"moving",{"amp":absf(travel),"vertical":travel<0.,"period":period,"phase":at*.023}))
	x=to

# The few playable awnings are the tops of real street fixtures. They
# never connect into a second route above a guard, a spike row or a ferry.
func arcade(left:float,right:float,style:String)->void:
	d.platforms.append(tile(left,right,y-46.,"shelf",{"foot":y,"arcade":style}))
	d.waymarks.append({"x":(left+right)*.5,"y":y,"kind":style,"span":right-left,"size":1.})

func thorns(at:float,w:float=17.)->void:
	d.hazards.append({"x0":at,"x1":at+w,"w":w,"y":y,"lane":0,"s":at-20.})

func sentry(at:float,hp:float=4.,space:float=37.)->void:
	d.enemies.append({"x":at,"y":y,"minx":at-space,"maxx":at+space,"hp":hp,"face":-1,"lane":0,"s":at-20.,"kind":"unfaced"})

# A chaser guards a crossing, never a landing or checkpoint.
func scout(at:float,space:float)->void:
	sentry(at,5.,space)
	d.enemies[-1].kind=HUNTER.ID

func beacon(at:float,style:String,scale:float=1.,height:float=0.)->void:
	d.waymarks.append({"x":at,"y":y-height,"kind":style,"size":scale})

func check(at:float,h:float)->void:
	var floor_y:=h
	for piece:Dictionary in d.platforms:
		if piece.kind=="floor" and at>=piece.x0 and at<piece.x1:
			floor_y=float(piece.y)
			break
	var p:=mark(at,floor_y)
	p.save_id=d.checks.size()
	d.checks.append(p)

func district(at:float,h:float,title:String,sub:String)->void:
	var p:=mark(at,h)
	p.title=title
	p.sub=sub
	d.sections.append(p)


func _lantern_market()->void:
	district(x,y,"城镇 · 灯街","天色清冷。沿着街灯走，镇子尽头那座钟始终没响。")
	beacon(178.,"well",1.0)
	sentry(721.,3.,51.)
	beacon(1060.,"stall",1.05)
	rise(1265.,-41.)
	thorns(1506.)
	beacon(1620.,"dial",0.84)
	rise(1760.,-43.)
	sentry(2029.,3.,60.)
	rise(2242.,43.)
	rise(2347.,41.)
	# The cart is the take-off: its actual marked roof and the far bank
	# line up. A miss returns to the approach, not to a dead end below it.
	arcade(2894.,3001.,"barrow")
	cut(3001.,40.)
	d.platforms[-1].return_x=2860.
	d.gaps[-1].dy=-46.
	y-=46.
	rise(3238.,46.)
	sentry(3597.,3.5,53.)
	sentry(4667.,3.5,46.)
	rise(4899.,-44.)
	arcade(5007.,5164.,"dye")
	thorns(5174.,14.)
	sentry(5402.,4.,41.)
	rise(5825.,44.)
	cut(6150.,36.)
	rise(6315.,-39.)
	road(6750.);check(6488.,y)

func _millrace()->void:
	district(x,y,"沉渠 · 平桥","拱桥上能看见下层。")
	# The wheel is now beside the real crossing. The first moving deck,
	# twin spillways and second, lateral ferry can all be read at street level.
	beacon(6894.,"aqueduct",1.13)
	cut(7083.,32.)
	arcade(7196.,7348.,"sluice")
	rise(7450.,39.)
	sentry(7724.,3.5,62.)
	rise(7900.,39.)
	cut(8058.,104.,43.,-6.,168)
	beacon(8310.,"wheel",1.0)
	sentry(8523.,4.,49.)
	cut(8827.,34.)
	cut(8959.,35.)
	rise(9364.,-39.)
	rise(9516.,-39.)
	thorns(9695.,19.)
	scout(9973.,58.)
	cut(10154.,41.)
	rise(10376.,-42.)
	sentry(10709.,3.,51.)
	thorns(10877.)
	rise(11183.,-45.)
	sentry(11440.,4.,53.)
	cut(11784.,117.,52.,9.,182)
	arcade(11992.,12181.,"skiff")
	sentry(12097.,3.5,48.)
	rise(12318.,45.)
	thorns(12808.,18.)
	sentry(13131.,4.,44.)
	road(14250.);check(14096.,y)

func _bronze_hall()->void:
	district(x,y,"青铜内厅","石像在镇外站着。绕进它的影子，才看见里面的通道。")
	# The standing figures frame the stepped dais. Only one surface is
	# playable at each x; the gallery guard now occupies the dais itself.
	beacon(14414.,"sentinel",1.15)
	rise(14547.,-43.)
	sentry(14881.,4.,55.)
	rise(14945.,-41.)
	thorns(15159.,19.)
	rise(15336.,41.)
	beacon(15468.,"sentinel",-0.94)
	rise(15543.,-41.)
	scout(15754.,53.)
	sentry(16325.,3.5,37.)
	cut(16504.,43.)
	rise(16702.,42.)
	beacon(16920.,"bell",1.05)
	thorns(17099.,21.)
	road(17440.);check(17257.,y)
	arcade(17686.,17774.,"reliquary")
	sentry(17882.,3.,40.)
	sentry(18049.,4.,48.)
	rise(18629.,-44.)
	rise(19055.,-44.)
	# Broken nave: the central stone pier is the only safe landing.
	cut(19452.,37.)
	cut(19598.,29.)
	sentry(19802.,4.,42.)
	rise(20171.,45.)
	thorns(20645.,16.)
	sentry(20843.,4.,52.)
	rise(21577.,-41.)
	beacon(21760.,"rosette",1.22)
	sentry(21866.,3.,39.)
	road(22300.);check(22134.,y)

func _votive_gallery()->void:
	district(x,y,"誓心回廊","从窗洞能看见对岸。")
	# Drop into the broken passage in full view of the far sill. There is
	# room to land before the fracture and reset before climbing out.
	rise(22406.,42.)
	cut(22519.,43.)
	rise(22656.,-42.)
	sentry(23052.,4.,63.)
	rise(23247.,-39.)
	cut(23432.,106.,46.,-8.,185)
	sentry(23718.,4.,45.)
	rise(23952.,39.)
	thorns(24138.,17.)
	rise(24539.,41.)
	beacon(24673.,"basin",1.08)
	rise(24990.,-42.)
	rise(25125.,-43.)
	arcade(25224.,25320.,"votive")
	# The choir dips at the clerestory and rejoins the existing sill.
	rise(25737.,43.)
	sentry(25875.,3.,44.)
	thorns(26058.,20.)
	rise(26151.,-43.)
	sentry(26298.,4.,48.)
	beacon(26548.,"rosette",1.29)
	sentry(26760.,4.,68.)
	cut(27332.,102.,55.,-5.,150)
	rise(27680.,-43.)
	sentry(27868.,4.5,53.)
	arcade(28294.,28442.,"votive")
	sentry(28508.,4.,43.)
	thorns(28787.)
	cut(29077.,38.)
	rise(29329.,-44.)
	road(30050.);check(29850.,y)

func _wind_bridge()->void:
	district(x,y,"肩甲风桥","风从桥下的石柱间穿过。")
	beacon(30194.,"hoist",1.12)
	sentry(30461.,4.,55.)
	cut(30844.,39.)
	beacon(31235.,"anchor",1.04)
	rise(31470.,-42.)
	scout(31644.,52.)
	thorns(31904.,19.)
	cut(32076.,114.,48.,-8.,169)
	rise(32383.,-45.)
	sentry(32873.,3.5,50.)
	rise(33237.,43.)
	cut(33410.,42.)
	beacon(33572.,"mast",0.96)
	sentry(33799.,4.,57.)
	# A raised truss carries its lookout. There is no lower catwalk,
	# and the far side gives a full landing before the exposed spike bed.
	rise(34003.,-40.)
	sentry(34127.,3.,28.)
	rise(34199.,40.)
	thorns(34268.,16.)
	sentry(34421.,4.,36.)
	beacon(35051.,"hoist",-0.98)
	rise(35240.,-43.)
	sentry(35485.,4.,48.)
	cut(35691.,106.,46.,8.,172)
	road(36270.);check(36148.,y)
	thorns(36488.,19.)
	sentry(36732.,4.5,44.)
	rise(37118.,-43.)
	cut(37463.,112.,51.,8.,182)
	sentry(37871.,4.,53.)
	beacon(38350.,"mast",-0.77)
	rise(38878.,-45.)
	cut(39175.,36.)
	beacon(39778.,"dial",-0.95)
	road(DISTRICTS[5])

# Extra encounters come AFTER the original patrols. Their indices are used
# in old save slots for loot and defeated enemies; never renumber those.
func _reinforcements()->void:
	var tail_y:=y
	# Look up the final road height after cutting the streets.
	for item:Array in [
		[4280.,80.,FLIER.ID], [5935.,45.,"unfaced"],
		[12580.,86.,FLIER.ID], [15014.,36.,"unfaced"],
		[18807.,48.,HUNTER.ID], [24790.,76.,FLIER.ID],
		[28620.,34.,"unfaced"], [38625.,92.,FLIER.ID],
		[39538.,46.,"unfaced"],
	]:
		var station:=float(item[0])
		var reach:=float(item[1])
		for slab:Dictionary in d.platforms:
			if slab.kind!="floor" or station<slab.x0 or station>=slab.x1:continue
			y=float(slab.y)
			match str(item[2]):
				FLIER.ID:
					sentry(station,2.,reach)
					d.enemies[-1].y=y-46.
					d.enemies[-1].kind=FLIER.ID
					d.enemies[-1].rest_y=y-46.
				HUNTER.ID:scout(station,reach)
				_:sentry(station,3.5,reach)
			break
	y=tail_y

func anchor_local_tail()->void:
	for r:Array in [[2415.,2690.,ARENA_Y],[2690.,3110.,ARENA_Y],[3110.,3436.,-550.]]:
		d.platforms.append(tile(r[0]+LATE_SHIFT,r[1]+LATE_SHIFT,r[2]))
	check(2610.+LATE_SHIFT,ARENA_Y)
	# One-way stone ledges allow the player to rise through the levels.
	# The summit itself is a floor so practice point 50 finds its support.
	for i in FLIGHTS.size():
		var r:Array=FLIGHTS[i]
		var kind:="floor" if i==FLIGHTS.size()-1 else "shelf"
		var sill:={"flight":i+1}
		if r.size()>3:
			kind="moving"
			sill.merge({"amp":r[3],"period":171 if i==8 else 144,"phase":.57*float(i),"vertical":false})
		if i+1 in [4,7,12,16,20]:sill.gallery=true
		d.platforms.append(tile(r[0]+LATE_SHIFT,r[1]+LATE_SHIFT,-float(r[2]),kind,sill))

func build()->Dictionary:
	d={"id":6,"shaft_wall":{"x":TOWER_START+12.,"sill":-586.},"theme":"watcher","revision":REVISION,"start":mark(START,0.),"exit":mark(EXIT_X,EXIT_Y),"exit_title":"守望塔顶","route":EXIT_X-START,"length":BUILD_END,"checkpoint_heal":2,"platforms":[],"hazards":[],"traps":[],"enemies":[],"checks":[],"sections":[],"regions":[],"signs":[],"gaps":[],"rises":[],"turns":[],"seed":62117,"landmarks":[],"doors":[],"waymarks":[]}
	x=20.;y=0.
	_lantern_market()
	_millrace()
	_bronze_hall()
	_votive_gallery()
	_wind_bridge()
	_reinforcements()
	district(DISTRICTS[5],ARENA_Y,"铁誓广场","守门的人还在。")
	district(TOWER_START,-550.,"守望塔","钟停了，天却快亮了。")
	anchor_local_tail()
	for i in range(d.sections.size()):
		var z:Dictionary=d.sections[i]
		var end:float=d.sections[i+1].x if i+1<d.sections.size() else BUILD_END
		d.regions.append({"x0":z.x,"x1":end,"lane":0,"y":z.y,"title":z.title,"index":i})
	return d

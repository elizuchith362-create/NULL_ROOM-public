extends RefCounted
## Watcher — a continuous processional road from the market to the tower.
## Keep the v2 save identifiers independent of the lamp array indices.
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
	[3138.,3218.,597.],[3233.,3344.,641.],[3361.,3428.,688.],[3110.,3436.,734.],
	[3298.,3420.,780.],[3141.,3280.,827.],[3110.,3436.,871.],[3125.,3206.,916.],
	[3224.,3282.,960.,8.],[3298.,3362.,1006.],[3376.,3427.,1053.],[3110.,3436.,1100.],
	[3322.,3426.,1147.],[3227.,3307.,1191.],[3121.,3209.,1237.],[3110.,3436.,1282.],
	[3123.,3190.,1327.],[3207.,3286.,1374.,9.],[3303.,3425.,1420.],[3120.,3436.,-EXIT_Y],
]
const DISTRICTS:=[20.,6750.,14250.,22300.,30050.,2415.+LATE_SHIFT,TOWER_START,BUILD_END]
# Retained IDs 1/4/6 map earlier lamps backward via checkpoint_index. ID 6 records the oath.
const REVISION:=2
const CHOIR_TRENCH:=Vector2(28344.,28496.)
const CANAL_DROP:=32.8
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


# [left offset, span, drop, fitting, ±amplitude (+horizontal), period, phase].
# A gap owns one safe return on solid ground, including gaps with many pieces.
# The art reads the same bearing and travel values as the collision solver.
func crossing(at:float,w:float,spans:Array,dy:float=0.,return_at:float=-1.)->void:
	road(at)
	var drop:=maxf(0.,dy)
	var moving:=0
	for piece:Array in spans:
		if piece.size()>4:moving+=1
		drop=maxf(drop,piece[2]+(maxf(0.,-piece[4]) if piece.size()>4 else 0.))
	var gap:={"a":at-20.,"x":at,"width":w,"lane":0,"y":y,"dy":dy,"moving":moving}
	var rescue_y:=y+drop+62.
	if at>=DISTRICTS[1] and at<DISTRICTS[2]:
		# Water is lethal on contact, never a walkable plane. Both the
		# art and the wet rescue use the same line below the lowest deck.
		rescue_y=y+maxf(CANAL_DROP,drop+10.)
		gap.waterline=rescue_y
	d.platforms.append(tile(at-5.,at+w+8.,rescue_y,"rescue",{"return_x":at-36. if return_at<0 else return_at,"return_y":y}))
	d.gaps.append(gap)
	for piece:Array in spans:
		var left:float=at+piece[0]
		var role:String=piece[3]
		var flags:={"bank":y,"last_bank":y+dy,"fitting":role}
		if gap.has("waterline"):flags.waterline=gap.waterline
		var kind:="shelf"
		if role in ["split","spar"]:flags.fragile=true
		if piece.size()>4:
			flags.merge({"amp":absf(piece[4]),"vertical":piece[4]<0.,"period":piece[5],"phase":piece[6]})
			kind="moving"
		d.platforms.append(tile(left,left+piece[1],y+piece[2],kind,flags))
	x=at+w
	y+=dy

# The playable awnings are the tops of real street fixtures. They
# provide short optional upper lines while retaining ground-level combat.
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

func check(at:float,h:float,save_id:int)->void:
	var floor_y:=h
	for piece:Dictionary in d.platforms:
		if piece.kind=="floor" and at>=piece.x0 and at<piece.x1:
			floor_y=float(piece.y)
			break
	var p:=mark(at,floor_y)
	p.save_id=save_id
	d.checks.append(p)

func district(at:float,h:float,title:String,sub:String)->void:
	var p:=mark(at,h)
	p.title=title
	p.sub=sub
	d.sections.append(p)


func _lantern_market()->void:
	district(x,y,"城镇 · 灯街","天色清冷。沿着街灯走，镇子尽头那座钟始终没响。")
	# The broken belfry from the floodplain now stands at street level. Its
	# stone sill and the shop backs show how the roofs are meant to be used.
	arcade(151.,253.,"west_bell")
	sentry(721.,3.,51.)
	beacon(1060.,"stall",1.05)
	rise(1265.,-41.)
	thorns(1506.)
	crossing(1615.,175.,[[31.,55.,-21.,"crate"],[110.,41.,-43.,"gable"]],-43.)
	sentry(2029.,3.,60.)
	rise(2242.,43.)
	rise(2347.,41.)
	arcade(2894.,3001.,"barrow")
	crossing(3001.,147.,[[27.,53.,-44.,"crate"],[106.,24.,-62.,"gable"]],-46.,2860.)
	rise(3238.,46.)
	sentry(3597.,3.5,53.)
	crossing(3830.,183.,[[27.,95.,-25.,"gable"],[145.,24.,-8.,"crate"]])
	sentry(4667.,3.5,46.)
	# Move the outer watch to this street, within earshot and beyond the
	# first guard. Keep its original save/loot identity and slot.
	sentry(4812.,4.,41.)
	d.enemies[-1].s=5402.-20.
	rise(4899.,-44.)
	arcade(5007.,5164.,"dye")
	thorns(5238.,14.)
	crossing(5618.,152.,[[38.,35.,-12.,"drain"],[106.,25.,14.,"pile"]])
	rise(5825.,44.)
	crossing(6082.,165.,[[29.,37.,-24.,"crate"],[94.,43.,-35.,"gable"]])
	rise(6315.,-39.)
	road(6750.)

func _millrace()->void:
	district(x,y,"沉渠 · 平桥","拱桥上能看见下层。")
	beacon(6894.,"aqueduct",1.13)
	crossing(7040.,121.,[[37.,41.,-12.,"drain"]])
	arcade(7196.,7348.,"sluice")
	rise(7450.,39.)
	sentry(7724.,3.5,62.)
	rise(7900.,39.)
	# A drive wheel, then split moorings, then the full working sluice.
	crossing(8058.,135.,[[42.,54.,-4.,"wheel",-18.,169.,.3]])
	sentry(8523.,4.,49.)
	crossing(8819.,209.,[[31.,26.,-25.,"pile"],[88.,51.,-2.,"boat",9.,177.,.6],[170.,18.,-17.,"pile"]])
	crossing(9333.,169.,[[43.,82.,-39.,"piston",-38.,213.,.72]],-78.)
	# The top landing is empty: step off the sluice and read the spikes
	# before climbing the stone lip into the lookout's patrol.
	thorns(9581.,19.)
	rise(9650.,-26.)
	scout(9735.,58.)
	d.enemies[-1].s=9973.-20. # Keep the lookout's original reward identity.
	rise(9835.,26.)
	crossing(10154.,167.,[[36.,42.,-14.,"arch"],[111.,23.,-30.,"pile"]],-42.)
	sentry(10709.,3.,51.)
	thorns(10877.)
	rise(11183.,-45.)
	sentry(11440.,4.,53.)
	crossing(11732.,204.,[[30.,44.,7.,"boat",12.,180.,0.],[110.,54.,-9.,"boat",10.,180.,3.14159]])
	arcade(11992.,12181.,"skiff")
	sentry(12254.,3.5,48.)
	d.enemies[-1].s=12097.-20.
	rise(12318.,45.)
	thorns(12808.,18.)
	sentry(13131.,4.,44.)
	crossing(13442.,316.,[[37.,44.,-17.,"drain"],[117.,33.,-22.,"split"],[190.,34.,-26.,"arch"],[251.,35.,-5.,"pile"]])
	road(14250.);check(14096.,y,1)

func _bronze_hall()->void:
	district(x,y,"青铜内厅","石像在镇外站着。绕进它的影子，才看见里面的通道。")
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
	crossing(16504.,201.,[[39.,44.,10.,"effigy"],[114.,40.,-19.,"plinth"]],42.)
	beacon(16920.,"bell",1.05)
	thorns(17099.,21.)
	road(17440.)
	arcade(17686.,17774.,"reliquary")
	sentry(17882.,3.,40.)
	sentry(18049.,4.,48.)
	crossing(18300.,169.,[[28.,37.,-32.,"plinth"],[88.,46.,-61.,"effigy"]],-44.)
	rise(19055.,-44.)
	# A fragmented arcade descends into shadow, not another series of holes.
	crossing(19352.,316.,[[42.,55.,12.,"arch"],[139.,38.,36.,"split"],[201.,31.,9.,"plinth"],[258.,35.,-25.,"effigy"]])
	sentry(19802.,4.,42.)
	rise(20171.,45.)
	thorns(20645.,16.)
	sentry(20843.,4.,52.)
	beacon(21102.,"rosette",.78)
	crossing(21405.,191.,[[29.,61.,-18.,"censer",-18.,167.,.2],[122.,46.,-38.,"arch"]],-41.)
	beacon(21760.,"rosette",1.22)
	sentry(21866.,3.,39.)
	road(22300.)

func _votive_gallery()->void:
	district(x,y,"誓心回廊","从窗洞能看见对岸。")
	crossing(22406.,240.,[[43.,46.,28.,"organ"],[117.,40.,8.,"plinth"],[185.,32.,-20.,"organ"]])
	sentry(23052.,4.,63.)
	rise(23247.,-39.)
	crossing(23420.,135.,[[36.,57.,-7.,"censer",-24.,143.,1.8]])
	sentry(23718.,4.,45.)
	rise(23952.,39.)
	thorns(24138.,17.)
	rise(24539.,41.)
	beacon(24673.,"basin",1.08)
	crossing(24934.,230.,[[26.,43.,-29.,"organ"],[95.,51.,-64.,"organ"],[169.,34.,-89.,"plinth"]],-85.)
	arcade(25224.,25320.,"votive")
	rise(25737.,43.)
	sentry(25875.,3.,44.)
	thorns(26058.,20.)
	rise(26151.,-43.)
	sentry(26298.,4.,48.)
	beacon(26548.,"rosette",1.29)
	sentry(26760.,4.,68.)
	# A balance: the two opposing pans share a clock and are never more
	# than 30 units apart vertically. One falls as the other rises.
	crossing(27280.,207.,[[33.,52.,-9.,"scale",-15.,173.,0.],[120.,52.,-9.,"scale",-15.,173.,PI]])
	rise(27680.,-43.)
	check(27585.,y,4) # Sheltered landing between the scales and the choir rise.
	sentry(27868.,4.5,53.)
	# The pipe gallery carries the only road across the missing floor.
	# Step onto it before the break, negotiate the inset blade slot,
	# then make space around the keeper before descending.
	crossing(CHOIR_TRENCH.x,CHOIR_TRENCH.y-CHOIR_TRENCH.x,[],0.,28258.)
	arcade(28294.,28562.,"choir")
	var lower_y:=y
	y-=46.
	thorns(28428.,11.)
	sentry(28513.,4.,34.)
	d.enemies[-1].s=28508.-20.
	y=lower_y
	crossing(29044.,252.,[[32.,46.,-24.,"cantilever"],[114.,36.,-35.,"split"],[186.,40.,-53.,"organ"]],-44.)
	road(30050.)

func _wind_bridge()->void:
	district(x,y,"肩甲风桥","风从桥下的石柱间穿过。")
	beacon(30194.,"hoist",1.12)
	sentry(30461.,4.,55.)
	crossing(30844.,207.,[[36.,49.,-14.,"joint"],[126.,44.,-8.,"saddle"]])
	beacon(31235.,"anchor",1.04)
	rise(31470.,-42.)
	scout(31644.,52.)
	thorns(31904.,19.)
	# The cable car spans more than two full jumps. Wait for the opposite
	# shore instead of jumping off a stationary platform at the midpoint.
	crossing(32042.,242.,[[88.,66.,1.,"trolley",59.,223.,.6]])
	rise(32383.,-45.)
	sentry(32873.,3.5,50.)
	rise(33237.,43.)
	crossing(33410.,147.,[[39.,65.,6.,"saddle"]])
	beacon(33589.,"mast",0.96)
	sentry(33799.,4.,57.)
	rise(34003.,-40.)
	sentry(34127.,3.,28.)
	rise(34199.,40.)
	thorns(34268.,16.)
	beacon(35051.,"hoist",.84)
	rise(35240.,-43.)
	# Keep both reserves on this bank, not beyond the chasm. The far
	# patrol turns back 41 units before the take-off lip.
	sentry(35614.,4.,36.)
	d.enemies[-1].s=34421.-20.
	sentry(35485.,4.,48.)
	crossing(35691.,263.,[[34.,24.,-19.,"joint"],[95.,37.,-29.,"spar"],[175.,46.,-8.,"saddle"]])
	road(36270.)
	thorns(36488.,19.)
	sentry(36732.,4.5,44.)
	rise(37118.,-43.)
	crossing(37302.,295.,[[32.,56.,-24.,"gable"],[123.,38.,-34.,"spar"],[202.,49.,-11.,"cantilever"]],0.,37230.)
	sentry(37871.,4.,53.)
	beacon(38350.,"mast",-0.77)
	rise(38878.,-45.)
	crossing(39010.,250.,[[39.,36.,13.,"spar"],[100.,40.,-19.,"joint"],[173.,45.,-5.,"saddle"]])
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
	check(2610.+LATE_SHIFT,ARENA_Y,6)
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

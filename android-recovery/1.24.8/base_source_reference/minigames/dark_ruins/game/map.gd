extends RefCounted
## Terrain in screen units, positive Y down. Only the five early maps use this builder.
## Save/lesson/enemy IDs refer to the original campaign, independent of new positions.
var d:Dictionary
var left:float
var ground:float

func _start(metadata:Dictionary)->void:
	d=metadata
	left=20.
	ground=0.
	d.merge({"platforms":[],"rises":[],"gaps":[],"sections":[],"regions":[],"signs":[],
		"checks":[],"turns":[],"hazards":[],"enemies":[],"route":d.exit.x-d.start.x})
	if d.get("id",1)>=3:d.traps=[]

func _tile(a:float,b:float,y:float,kind:String,extra:Dictionary={})->void:
	assert(b>a)
	var p:={"kind":kind,"lane":0,"x0":a,"x1":b,"y":y,"s0":a-20.,"s1":b-20.,
		"home_x0":a,"home_x1":b,"home_y":y}
	p.merge(extra)
	d.platforms.append(p)

func _road(to:float)->void:
	assert(to>=left)
	if to>left:_tile(left,to,ground,"floor")
	left=to

func _bank(at:float,height:float)->void:
	_road(at)
	d.rises.append({"s":at-20.,"before":ground,"after":height,"lane":0})
	ground=height

func _gap(at:float,width:float,beams:int=0)->void:
	_road(at)
	var end:=at+width
	var g:={"a":at-20.,"width":width,"y":ground,"dy":0.,"moving":beams,"lane":0}
	if d.get("id",1)==2:g.wet=true
	d.gaps.append(g)
	_tile(at-6.,end+24.,ground+62.,"rescue",{"return_x":at-34.,"return_y":ground})
	left=end

# A named landmark carries its own one-way shelf: no extra invisible collider.
func _bough(a:float,b:float,y:float,trail:String="",prop:String="")->void:
	_tile(a,b,y,"shelf",{} if prop.is_empty() else {"trail":trail,"prop":prop})

# Negative travel moves vertically. A fragile plank uses the original timed collapse.
func _ferry(a:float,b:float,y:float,travel:float,period:int,phase:float,fragile:bool=false)->void:
	var opts:={"vertical":travel<0.,"amp":absf(travel),"period":period,"phase":phase}
	if fragile:opts.fragile=true
	_tile(a,b,y,"moving",opts)

func _surface(x:float)->float:
	for p:Dictionary in d.platforms:
		if p.kind=="floor" and x>=p.x0 and x<p.x1:return p.y
	assert(false,"Unanchored map marker at %s"%x)
	return 0.

func _district(x:float,title:String,sub:String)->void:
	var y:=_surface(x)
	if not d.regions.is_empty():d.regions.back().x1=x
	d.regions.append({"index":d.regions.size(),"x0":x,"x1":d.platforms.back().x1,
		"y":y,"title":title,"lane":0})
	d.sections.append({"x":x,"s":x-20.,"route":x-d.start.x,"lane":0,"y":y,"title":title,"sub":sub})

func _lamp(x:float,id:int)->void:
	d.checks.append({"save_id":id,"x":x,"s":x-20.,"route":x-d.start.x,"y":_surface(x),"lane":0})

func _notice(x:float,lesson:float,words:String,key:String)->void:
	d.signs.append({"x":x,"s":lesson,"y":_surface(x),"lane":0,"text":words,"key":key})

func _thorn(x:float,w:float)->void:
	d.hazards.append({"x0":x,"x1":x+w,"w":w,"y":_surface(x),"s":x-20.,"lane":0})

func _guard(kind:String,x:float,y:float,lo:float,hi:float,hp:float,face:int,identity:float)->void:
	var actor:={"kind":kind,"x":x,"y":y,"lane":0,"minx":lo,"maxx":hi,"face":face,"hp":hp,"s":identity}
	if kind=="stormflyer":actor.rest_y=y
	d.enemies.append(actor)

func _trap(at:float,settings:Dictionary)->void:
	var base:=_surface(at)
	settings.x=at
	settings.lane=0
	settings.y+=base
	settings.head+=base
	d.traps.append(settings)

## 薄明苔径 • 先看见落点，再学会选路
func build()->Dictionary:
	_start({"length":10828, "exit":{"x":10750, "y":0, "s":10730, "lane":0}, "seed":7016, "start":{"x":75, "y":0, "lane":0}})

	# 浅坎、按住跳跃、短沟。初次落脚只处理一个动作。
	_bank(318, -5)
	_bank(392, -12)
	_bank(478, -36)
	_bank(562, -29)
	_bank(597, -22)
	_bank(632, -15)
	_bank(667, -8)
	_bank(702, 0)
	_gap(793, 16)
	_bank(910, -6)
	_bank(991, 0)

	# 倒悬林架。下层连续，有足够空间练习按下穿台。
	_bough(1100, 1262, -46, "timber", "Lintel_1100")
	_bough(1290, 1398, -46, "timber", "Runner_1290")
	_bough(1418, 1550, -86, "watch", "Loft_1418")
	_bough(1572, 1664, -52, "timber", "Outrigger_1572")
	_bank(1480, -6)
	_bank(1640, 0)
	_gap(1775, 23)

	# 先在平地遇见第一只褪面者，再用两种高度绕开巡逻。
	_bank(2190, -25)
	_bank(2470, 0)
	_bough(2272, 2410, -71, "stone", "Arbor_2272")
	_bough(2560, 2680, -46, "stone", "Causeway_2560")
	_bough(2702, 2822, -46, "stone", "Cornice_2702")

	# 苔拱庭 · 沿廊顶跨过两座短拱，或下到石槽，再借两级台阶回到坡前。
	_bank(2910, 27)
	_gap(3020, 24)
	_bank(3150, 57)
	_bank(3330, 26)
	_bank(3440, 0)
	_bough(2864, 3020, -46, "stone", "HighRun_2864")
	_bough(3044, 3180, -19, "stone", "Arcade_3044")
	_bough(3206, 3374, -20, "stone", "Gallery_3206")
	_bank(3550, -32)
	_bank(3780, 0)

	# 青棘坡。看清第一组刺，第二组可从坡顶直接跳过。
	_bank(4080, -27)
	_bank(4355, 0)
	_bough(4108, 4284, -73, "branch", "Briar_4108")
	_bough(4396, 4475, -46, "stone", "Fallen_4396")
	_gap(4475, 27)

	# 雾瀑浮桥。两次独立渡水，接一段高岸和一座可走树冠的桥。
	_gap(4920, 90, 1)
	_ferry(4941, 4989, 0, 6, 144, 1.2)
	_gap(5160, 88, 1)
	_ferry(5182, 5226, -3, -7, 172, 2.2)
	_bank(5490, -35)
	_bank(5620, -65)
	_bank(5830, -32)
	_bank(5960, 0)
	_bough(5650, 5806, -111, "stone", "Stone_5650")
	_gap(6162, 26)
	_bough(6322, 6390, -46, "stone", "WestSeat_6322")
	_bough(6415, 6554, -82, "stone", "Crown_6415")
	_bough(6575, 6690, -46, "stone", "EastSeat_6575")
	_gap(6440, 92, 1)
	_ferry(6464, 6508, 0, 8, 152, 2.5)

	# 观日台 · 上升到林冠后经两座断墩下行。右侧短枝让玩家提前俯瞰渡口。
	_bank(6780, -29)
	_bank(6900, -67)
	_bank(7010, -106)
	_bough(6910, 7012, -152, "solar", "WestSun_6910")
	_gap(7160, 30)
	_bank(7300, -75)
	_bank(7420, -39)
	_bank(7510, 0)
	_bough(7336, 7400, -121, "solar", "EastSun_7336")

	# 落日根环。上层从谷口进入，谷底独立可走，两路在台阶旁汇合。
	_gap(7900, 24)
	_bank(8240, 32)
	_bank(8380, 62)
	_bank(8770, 32)
	_bank(8940, 0)
	_bough(8150, 8305, -46, "branch", "OldRoot_8150")
	_bough(8330, 8474, -14, "branch", "Birch_8330")
	_bough(8496, 8580, -32, "branch", "Canopy_8496")
	_bough(8608, 8772, -32, "branch", "Bower_8608")
	_bough(8800, 8900, -14, "branch", "EastRoot_8800")
	_bank(9110, -32)
	_bank(9380, 0)

	# 晨隙遗门。短的一组起落后，落到能望见门的平地。
	_bough(9650, 9804, -46, "stone", "Causeway_9650")
	_bough(9830, 9980, -46, "stone", "Court_9830")
	_bank(10060, -30)
	_bank(10210, -59)
	_bank(10330, -30)
	_bank(10460, 0)
	_road(10808)

	# Campaign markers • stable IDs and authored text

	_district(20, "薄明苔径", "薄雾还压在草叶上。")
	_district(240, "潮根台阶", "矮坎不停步，高台留一段助跑。")
	_district(1030, "倒悬林架", "脚下的横木不是每一块都要走过去。")
	_district(1920, "褪面林洼", "第一个褪面者独自在薄雾里徘徊。")
	_district(3885, "青棘坡", "牙白色的尖刺在苔面上很醒目。")
	_district(4810, "雾瀑浮桥", "水边浮木会移动；跌落有低台接住。")
	_district(7690, "落日根环", "留意先后的节奏：过刺、落脚、再挥剑。")
	_district(9520, "晨隙遗门", "树根已从旧石缝里长出。")

	_lamp(1892, 2)
	_lamp(4786, 4)
	_lamp(7666, 5)
	_lamp(9495, 6)

	_notice(83, 63, "轻推摇杆慢走；推到底或按住方向奔跑。", "A / D")
	_notice(180, 160.4, "沿小路前进，暖色石灯会记录进度。", "›")
	_notice(268, 248.1, "顺着苔径往前跑，矮坎不用跳。", "A / D")
	_notice(433, 413, "前面的断根很高。按住跳跃，上到岸台。", "K / 空格")
	_notice(744, 564.7, "短按跨沟；想多留些余量就按住。", "K")
	_notice(1060, 1019.5, "按住跳跃，跳上高处横木。站在上面按下，可落回地面。", "S / 下")
	_notice(1940, 2020.2, "点按挥剑，长按连续出招。想绕过褪面者，按住跳跃越过它。", "J")
	_notice(3900, 3254, "留一小步助跑，跳过白色尖刺。", "K")
	_notice(4823, 4356.3, "浮木横向来回。靠近时起跳，落在中间。", "K")
	_notice(5060, 4562, "第二块会上下浮动。踩稳后，再跳向对岸。", "K")
	_notice(7715, 6799.8, "先过刺，再应付下个平台的褪面者。", "K / J")
	_notice(9545, 9106.1, "暖光会指向遗迹，不必消灭路上的生物。", "›")
	_notice(10670, 10650, "靠近遗迹的门，再按交互。", "E")

	_thorn(3976, 12)
	_thorn(4175, 16)
	_thorn(4562, 16)
	_thorn(5712, 16)
	_thorn(6244, 17)
	_thorn(7772, 18)
	_thorn(8430, 16)
	_thorn(8525, 18)
	_thorn(9160, 14)
	_thorn(9730, 16)
	_thorn(10136, 15)

	_guard("unfaced", 2050, 0, 2011, 2089, 2, -1, 4096)
	_guard("unfaced", 2328, -25, 2289, 2367, 2, -1, 4716)
	_guard("unfaced", 2640, 0, 2601, 2679, 2, -1, 5168)
	_guard("unfaced", 3668, -32, 3629, 3707, 3, -1, 5733)
	_guard("unfaced", 4288, -27, 4255, 4321, 2, -1, 6548)
	_guard("unfaced", 4660, 0, 4622, 4698, 2, -1, 7166)
	_guard("unfaced", 5374, 0, 5335, 5413, 2, -1, 8469)
	_guard("unfaced", 6060, 0, 6021, 6099, 3, -1, 9645)
	_guard("unfaced", 6618, 0, 6580, 6656, 2, -1, 10597)
	_guard("unfaced", 8038, 0, 7999, 8077, 3, -1, 12022)
	_guard("unfaced", 8668, 62, 8629, 8707, 2, -1, 12749)
	_guard("unfaced", 9032, 0, 8995, 9069, 2, -1, 13405)
	_guard("unfaced", 9290, -32, 9252, 9328, 3, -1, 14304)
	_guard("unfaced", 9904, 0, 9865, 9943, 2, -1, 16482)

	return d

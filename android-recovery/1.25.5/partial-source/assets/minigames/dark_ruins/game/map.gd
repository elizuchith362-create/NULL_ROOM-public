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

## 薄明苔径 • 一道旧引水渠从林中贯穿至遗门，廊顶、水轮与树冠构成同一条游线。
func build()->Dictionary:
	_start({"length":10828, "exit":{"x":10750, "y":0, "s":10730, "lane":0}, "seed":7016, "start":{"x":75, "y":0, "lane":0}})

	d.aqueduct=1
	# 晨雾。先在没有危险的林间学会跑上树根，再依次长跳上岸和短跳过沟。
	_bank(376, -5)
	_bank(443, -11)
	_bank(613, -45)
	_bank(774, 0)
	_gap(930, 17)

	# 滴水林架。横木横跨干涸的水槽，第一次按下处处有地面；
	# 第二段是抬升到石壁顶端的落脚点，走到底也能原地跳回木架。
	_bank(1240, 31)
	_bank(1393, 0)
	_bough(1164, 1362, -44, "timber", "Trough_1164")
	_bough(1536, 1658, -44, "watch", "Gantry_1536")
	_bank(1658, -72)
	_bank(1762, -36)
	_bank(1831, 0)

	# 初遇。先在平地接敌，第二只守住涵洞出口。
	# 独立的长直道交给冲撞者，末端有石壁供它撞停。
	_bank(2244, 29)
	_bough(2260, 2440, -16, "stone", "Culvert_2260")
	_bank(2458, 0)
	_bank(2808, -34)
	_bank(2914, 0)

	# 雾中断渠。下渠已断，拱顶接回日晷前的岸道。
	_bank(3022, 28)
	_bough(3050, 3234, -17, "stone", "Arcade_3050")
	_gap(3080, 122)
	_bank(3266, -5)
	_bank(3470, -39)
	_bank(3794, 0)

	# 白棘。第一簇单独出现，第二簇与守卫间留出停步区。老树的横枝正好越过刺床。
	_bank(4146, -31)
	_bough(4175, 4398, -76, "branch", "Hawthorn_4175")
	_gap(4272, 102)
	d.platforms.back().return_x=4200.
	d.platforms.back().return_y=-76.
	_bank(4428, 0)
	_gap(4520, 29)

	# 雾瀑。只在此处使用两种浮木，共用同一座水轮、相差四分之一周期。
	# 最远相位也能从正常助跑提前起跳，落水仍由原先的救援面接住。
	_gap(4916, 110, 1)
	_ferry(4946, 4996, 0, 11, 172, 1.2)
	_gap(5180, 108, 1)
	_ferry(5208, 5260, -5, -12, 172, 1.2 + PI/2.)
	_bank(5362, -29)
	_bank(5596, 3)
	_bank(5766, 0)

	# 弓手移到磨坊前庭，接敌后才到檐下。
	_bough(5890, 6156, -45, "roof", "MillLoft_5890")
	_bank(6225, 25)
	_bank(6310, 57)
	_bank(6414, 19)
	_bank(6534, -16)
	_bank(6760, -52)
	_bank(6850, -89)

	# 观日台。完整的石桥只余中央桥墩，真正可踩的是墩顶。
	_gap(6980, 126)
	_bough(7016, 7070, -100, "solar", "SunPier_7016")
	_bank(7240, -58)
	_bank(7360, -29)
	_bank(7490, 0)

	# 回环。先过刺再遇守卫，守卫在树冠尽头的上坡处拦路。
	_bank(7914, -32)
	_bank(8160, 0)
	_bank(8320, 32)
	_bank(8410, 66)
	_bough(8338, 8438, -13, "branch", "Root_8338")
	_bough(8470, 8688, -36, "branch", "Canopy_8470")
	_bank(8750, 31)
	_bank(8866, 0)
	_bank(9146, -36)
	_bank(9372, 0)

	# 遗门。渠尾从树根中露出，借悬臂端跨越最后一段断槽。落地后是平静的门廊。
	_bank(9650, -32)
	_bank(9782, -67)
	_bank(10028, -32)
	_bank(10162, 0)
	_gap(10256, 148)
	_bough(10286, 10374, -16, "stone", "Lintel_10286")
	_bank(10538, -5)
	_bank(10612, 0)
	_road(10808)

	# Campaign markers • stable IDs and authored text

	_district(20, "薄明苔径", "薄雾还压在草叶上。")
	_district(310, "潮根台阶", "矮坎不停步，高台留一段助跑。")
	_district(1060, "倒悬林架", "脚下的横木不是每一块都要走过去。")
	_district(1920, "褪面林洼", "第一个褪面者独自在薄雾里徘徊。")
	_district(3885, "青棘坡", "牙白色的尖刺在苔面上很醒目。")
	_district(4810, "雾瀑浮桥", "水边浮木会移动；跌落有低台接住。")
	_district(7690, "落日根环", "留意先后的节奏：过刺、落脚、再挥剑。")
	_district(9520, "晨隙遗门", "树根已从旧石缝里长出。")

	_lamp(9495, 6)

	_notice(106, 63, "轻推摇杆慢走；推到底或按住方向奔跑。", "A / D")
	_notice(235, 160.4, "沿小路前进，暖色石灯会记录进度。", "›")
	_notice(363, 248.1, "顺着苔径往前跑，矮坎不用跳。", "A / D")
	_notice(556, 413, "前面的断根很高。按住跳跃，上到岸台。", "K / 空格")
	_notice(873, 564.7, "短按跨沟；想多留些余量就按住。", "K")
	_notice(1108, 1019.5, "按住跳跃，跳上高处横木。站在上面按下，可落回地面。", "S / 下")
	_notice(1960, 2020.2, "点按挥剑，长按连续出招。想绕过褪面者，按住跳跃越过它。", "J")
	_notice(3948, 3254, "留一小步助跑，跳过白色尖刺。", "K")
	_notice(4840, 4356.3, "浮木横向来回。靠近时起跳，落在中间。", "K")
	_notice(5085, 4562, "第二块会上下浮动。踩稳后，再跳向对岸。", "K")
	_notice(7730, 6799.8, "先过刺，再应付下个平台的褪面者。", "K / J")
	_notice(9600, 9106.1, "暖光会指向遗迹，不必消灭路上的生物。", "›")
	_notice(10670, 10650, "靠近遗迹的门，再按交互。", "E")

	_thorn(4024, 13)
	_thorn(4230, 23)
	_thorn(5662, 18)
	_thorn(7822, 19)
	_thorn(8226, 13)
	_thorn(8488, 24)
	_thorn(9040, 16)

	_guard("unfaced", 2100, 0, 2060, 2140, 2, -1, 4096)
	_guard("unfaced", 2542, 0, 2524, 2558, 2, -1, 4716)
	_guard("unfaced", 2660, 0, 2628, 2692, 2, -1, 5168)
	_guard("unfaced", 3630, -39, 3566, 3710, 3, -1, 5733)
	_guard("unfaced", 4338, -76, 4310, 4382, 2, -1, 6548)
	_guard("unfaced", 4660, 0, 4622, 4698, 2, -1, 7166)
	_guard("unfaced", 5480, -29, 5440, 5528, 2, -1, 8469)
	_guard("unfaced", 5826, 0, 5800, 5864, 3, -1, 9645)
	_guard("unfaced", 6662, -16, 6620, 6700, 2, -1, 10597)
	_guard("unfaced", 8056, -32, 8004, 8112, 3, -1, 12022)
	_guard("unfaced", 8818, 31, 8782, 8840, 2, -1, 12749)
	_guard("unfaced", 8950, 0, 8914, 8982, 2, -1, 13405)
	_guard("unfaced", 9282, -36, 9240, 9324, 3, -1, 14304)
	_guard("unfaced", 9910, -67, 9862, 9958, 2, -1, 16482)

	# Match the same archer slot to the new landing, preserving patrol identity and HP.
	d.patrol_posts=preload("res://minigames/dark_ruins/game/ruin_patrol.gd").POSTS[1].duplicate(true)
	for post:Array in d.patrol_posts:
		if post[0]==7:
			post[2]=5826;post[3]=0;post[4]=5800;post[5]=5864
	return d

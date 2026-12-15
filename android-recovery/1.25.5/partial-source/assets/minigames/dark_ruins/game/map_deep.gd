extends "res://minigames/dark_ruins/game/map.gd"

## 雾沉林 · 一座废弃水坊的上游和下游
# All flooded cuts share the same estuary, not a series of floating
# rescue strips relative to each bank. +Y points down in the run.
const ESTUARY_DEPTH:=2.22/.035
func _gap(at:float,width:float,beams:int=0)->void:
	super._gap(at,width,beams)
	var sensor:Dictionary=d.platforms.back()
	sensor.y=ESTUARY_DEPTH
	sensor.home_y=ESTUARY_DEPTH

func build()->Dictionary:
	_start({"id":2, "length":11961.075, "seed":43361, "checkpoint_heal":1, "theme":"drowned", "exit_title":"沉林石门", "mage_start":{"x":252.495, "y":0, "lane":0}, "mage_end":{"x":11772.435, "y":0, "lane":0}, "exit":{"s":11849.075, "x":11869.075, "y":0, "lane":0}, "start":{"x":75, "y":0, "lane":0}})

	# 01. 浅堤。碎石坡可以一口气跑上去。两株柳树过后，守卫在船屋入口。
	_bank(414, -7)
	_bank(526, -14)
	_bank(794, -7)
	_bank(830, 0)
	_bough(930, 1116, -46, "branch", "Willow_930")
	_bough(1140, 1340, -46, "branch", "Salix_1140")

	# 02. 柳根→船屋屋脊。船泊入旧道，宽口不能平跳；屋顶本身就是桥。
	_bank(1370, 24)
	_bough(1474, 1620, -22, "branch", "Rootline_1474")
	_bough(1640, 1808, -62, "dock", "SlipRoof_1640")
	_gap(1684, 424)
	# 回到刚才看见的树根上；不能把落水者放在比屋檐低 86、原地跳不上去的死角。
	d.platforms.back().return_x=1588.
	d.platforms.back().return_y=-22.
	_bough(1830, 1945, -62, "dock", "Capstan_1830")
	_bough(1968, 2180, -24, "net", "Nets_1968")
	_bank(2228, 0)

	# 船坞。让出冲撞的平地。高处接上晒船场，露出的横梁是唯一的渡口。
	_bank(2606, 32)
	_bough(2626, 2704, -14, "dock", "Head_2626")
	_bough(2724, 2932, -54, "dock", "Boatyard_2724")
	_gap(2700, 116)
	d.platforms.back().return_x=2650.
	d.platforms.back().return_y=-14.
	_bank(2835, 0)
	_bank(2985, -36)
	_bank(3168, 0)

	# 03. 独木渡船横向漂移。越过守桥人后，在桥头跳上水车相连的梁架。
	_gap(3620, 111, 1)
	_ferry(3649, 3702, 0, 14, 165, 1.6)
	_bank(3890, -26)
	_bank(4160, -32)
	_bank(4220, -38)
	_bough(4284, 4420, -84, "dock", "MillRace_4284")
	_gap(4300, 102)
	_bank(4485, 0)

	# 04. 悬根脊。横木比石阶提前一拍抬高，塔侧一步下至旧河床。
	_bank(4940, -36)
	_bough(5020, 5132, -82, "branch", "Cedar_5020")
	_bank(5172, -74)
	_bough(5250, 5446, -120, "temple", "Ridge_5250")
	_gap(5330, 102)
	d.platforms.back().return_x=5270.
	d.platforms.back().return_y=-120.
	_bank(5470, -110)
	_bough(5530, 5730, -156, "temple", "Belfry_5530")
	_bank(5775, -72)
	_bank(5838, -34)
	_bank(5915, 0)

	# 05. 从渠顶跃过冲开的拱洞。河床露出的两块断碑是仅有的落脚点。
	_bough(6168, 6340, -46, "stone", "Aqueduct_6168")
	_bough(6363, 6560, -46, "stone", "Lockhouse_6363")
	_gap(6328, 186)
	d.platforms.back().return_x=6220.
	d.platforms.back().return_y=-46.
	_bank(6625, 30)
	_bough(6995, 7154, -16, "stone", "Sunken_6995")
	_bough(7180, 7254, -16, "stone", "Stele_7180")
	_gap(7045, 174)
	_bank(7316, 0)

	# 两个吊盘共用一根绞索，升降反相，能等到齐平再跳，也能趁落差直接越过。
	# 极端相位最大落差 30，跨距 30。以绳轮为轴，场景直接读取两个吊盘的位置。
	_gap(7553, 188, 2)
	_ferry(7581, 7632, -10, -15, 188, .35)
	_ferry(7662, 7713, -10, -15, 188, .35 + PI)
	d.hoist=[d.platforms.size()-2, d.platforms.size()-1]

	# 06. 第一湾冲开了短口。第二湾先过守湾弓手，再从绞架下的吊船过水。
	_gap(8350, 34)
	_bough(8659.075, 8873.075, -84, "dock", "Lift_8659")
	_bough(8901.075, 9001.075, -46, "net", "Ropeway_8901")
	_gap(8737, 113, 1)
	_ferry(8766, 8821, 0, 13, 142, .1)
	_bank(9079.075, -28)
	_bank(9359.075, 0)

	# 07. 疏林让出残钟的轮廓。斜柏的末端对着高处的钟架，落下后也能从坡脚重上。
	_bank(9652, -42)
	_bough(9877.075, 9959.075, -88, "branch", "Elder_9877")
	_bough(9983.075, 10151.075, -88, "branch", "EastCedar_9983")
	_gap(10017, 110)
	_bank(10209.075, -75)
	_bough(10249.075, 10429.075, -121, "temple", "GreatBell_10249")
	_bank(10509.075, -38)
	_bank(10649.075, 0)

	# 08. 最后一次从树上转到石门。避开堤上的冲撞，留出安静距离与法师汇合。
	_bough(10799.075, 10954.075, -46, "branch", "Knee_10799")
	_bough(10983.075, 11131.075, -86, "temple", "Torii_10983")
	_gap(10960, 126)
	d.platforms.back().return_x=10840.
	d.platforms.back().return_y=-46.
	_road(11961.075)
	d.waterline=ESTUARY_DEPTH
	# Only true cut faces continue down to water, never a pass-through roof.
	for tile:Dictionary in d.platforms:
		if tile.kind!="floor":continue
		for gap:Dictionary in d.gaps:
			var at:float=gap.a+20.
			if is_equal_approx(tile.x1,at):tile.wet_right=true
			if is_equal_approx(tile.x0,at+gap.width):tile.wet_left=true

	# Campaign markers • stable IDs and authored text
	_district(20, "雾沉林", "薄明苔径在这里沉入水面。")
	_district(1340, "白柳浅滩", "柳根从水中拱起，搭上了船屋的檐。")
	_district(3470, "沉桥水道", "残桥断作两截，浮木在雾里来回碰着桥墩。")
	_district(4860, "悬根脊", "树根从沟里拱起，要先上去，再沿背面下行。")
	_district(6110, "断碑环林", "水纹围着倒下的石碑，断口只剩窄窄的拱顶。")
	_district(8189.075, "双湾堤道", "倒木把黑水分成了两道，桥面始终在晃。")
	_district(9589.075, "倾钟林坡", "半只石钟斜挂在树根下，湿苔盖住了旧台阶。")
	_district(10749.075, "根门余光", "林间最后一点光，落在那根法杖上。")

	_lamp(9529.075, 5)

	_notice(153, 133, "水没过了旧路，沿贴着树根的石岸走。", "")
	_notice(1400, 1509.45, "船屋的长梁接着对岸的晒网架。", "K")
	_notice(3510, 2995.93, "先踩上浮木，再跳到对岸。落水可从下方的旧水台返回。", "K")
	_notice(8229.075, 7521.05, "看清浮木的方向，分两次跳过水口。", "K")
	_notice(11661.075, 11623.865, "沿根须走到沉林石门，靠近后按交互。", "E")

	# 地刺只用于建立选择，或标出一处必须留心的断层；不按固定间隔填路。
	_thorn(1010, 24)
	_thorn(1555, 21)
	_thorn(5292, 21)
	_thorn(6282, 23)
	_thorn(10898.075, 19)

	# 维持 s 与数组顺序，供旧档的击杀、金币与法师回应使用。弓手、冲撞者仍由巡逻表替换。
	_guard("unfaced", 697, -14, 653, 741, 3, -1, 1054)
	_guard("unfaced", 1426, 24, 1410, 1450, 3, -1, 1813)
	_guard("unfaced", 1918, -62, 1890, 1932, 3, -1, 2950)
	_guard("unfaced", 2096, -24, 2050, 2142, 4, -1, 3506)
	_guard("unfaced", 2450, 0, 2411, 2489, 3, -1, 4180)
	_guard("unfaced", 4062, -26, 3990, 4134, 3, -1, 5215)
	_guard("unfaced", 4600, 0, 4558, 4650, 3, -1, 6326)
	_guard("unfaced", 5350, -120, 5315, 5405, 3, -1, 6740)
	_guard("unfaced", 5882, -34, 5866, 5898, 3, -1, 7804)
	_guard("unfaced", 6040, 0, 6003, 6077, 4, -1, 9038)
	_guard("unfaced", 6460, -46, 6396, 6524, 3, -1, 10145)
	_guard("unfaced", 6840, 30, 6750, 6900, 3, -1, 10878)
	_guard("unfaced", 8558.075, 0, 8500.075, 8610.075, 4, -1, 13066)
	_guard("unfaced", 9267.075, -28, 9227.075, 9307.075, 3, -1, 14372)
	_guard("unfaced", 9815, -42, 9772, 9860, 4, -1, 15545)
	_guard("unfaced", 10578.075, -38, 10545.075, 10618.075, 3, -1, 15902)
	_guard("unfaced", 11219.075, 0, 11176.075, 11262.075, 4, -1, 17598)

	# Match the same archer slot to the new landing, preserving patrol identity and HP.
	d.patrol_posts=preload("res://minigames/dark_ruins/game/ruin_patrol.gd").POSTS[2].duplicate(true)
	for post:Array in d.patrol_posts:
		if post[0]==12:
			post[2]=8558.075;post[3]=0;post[4]=8500.075;post[5]=8610.075
	return d


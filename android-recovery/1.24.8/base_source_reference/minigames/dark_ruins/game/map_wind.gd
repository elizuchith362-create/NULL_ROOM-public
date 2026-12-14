extends "res://minigames/dark_ruins/game/map.gd"

## 折枝林 • 用同一段长脊完成上坡、越顶和下坡
func build()->Dictionary:
	_start({"id":4, "length":5440, "seed":47305, "checkpoint_heal":1, "theme":"windwood", "exit_title":"折枝林", "exit":{"x":5345, "s":5325, "y":-2, "lane":0}, "start":{"x":75, "y":0, "lane":0}})

	# 林缘先看见两处交替的预警。跳过低沟后再遇到第一座浮台。
	_gap(340, 24)
	_gap(1050, 90, 1)
	_ferry(1075, 1115, 0, 7, 136, 1.2)
	_bough(1230, 1420, -44, "roof", "KiteLoft_1230")

	# 裂木坡。存档灯落在坡顶前的肩部。脆木两侧的落点稳定。
	_bank(1510, -32)
	_bank(1770, -67)
	_bank(1870, -100)
	_bank(2260, -136)
	_gap(2410, 120, 1)
	_ferry(2424, 2473, -148, 0, 128, 0, true)
	_bough(2488, 2520, -179, "stone", "Breakwater_2488")

	# 树根夹道。沿山背下切，在低处穿过横箭。
	_bank(2660, -104)
	_bank(2760, -72)
	_bank(2940, -38)
	_bank(3298, -2)
	_bough(2575, 2675, -179, "stone", "WindShrine_2575")
	_bough(2796, 2914, -116, "branch", "Hornbeam_2796")
	_bough(3420, 3550, -46, "stone", "FallenGate_3420")

	# 风车缺口 · 借风车叶片辨认绞盘屋顶和侧翼，右侧收边留出整个人的下落空间。
	_gap(3830, 104, 1)
	_ferry(3857, 3907, -14, -14, 177, 2.4)
	_bank(4016, -38)
	_bank(4108, -2)
	_bough(3755, 3814, -45, "stone", "Abutment_3755")
	_bough(3842, 3922, -86, "roof", "MillGantry_3842")
	_bough(3943, 3982, -53, "roof", "MillWing_3943")

	# 无风林缘。到达末端才再遇到两道箭，这一次从下坡接入。
	_bank(4235, -33)
	_gap(4355, 92, 1)
	_ferry(4380, 4422, -35, -8, 164, 2.2)
	_bank(4535, -2)
	_bough(4935, 5045, -46, "branch", "Windfall_4935")
	_road(5430)

	# Campaign markers • stable IDs and authored text

	_district(20, "折枝林", "风停了，满地的断枝却像刚刚落下。")
	_district(1450, "裂木坡", "踩上裂开的横木，就别停太久。")
	_district(2700, "树根夹道", "半埋在树根里的弩，正对着林间小路。")
	_district(3740, "无风林缘", "浮木桥后还有落石和两道箭。过了这里才算出林。")

	_lamp(2180, 0)
	_lamp(3670, 1)

	_notice(510, 490, "前面两处红光交替亮起。过了第一道箭，别急着闯第二道。", "")
	_notice(1900, 1875, "先让吊石砸下来。等它升回去，再贴地通过。", "")
	_notice(2910, 3380, "横箭贴着地面。看到红光，就留出一步助跑。", "")

	_thorn(1605, 18)
	_thorn(2850, 17)
	_thorn(4975, 19)

	_guard("unfaced", 1330, 0, 1288, 1372, 4, -1, 1378)

	_trap(723, {"y":0, "head":-79, "period":112, "phase":54})
	_trap(805, {"y":0, "head":-79, "period":112, "phase":18})
	_trap(2050, {"axis":"rock", "y":-10, "head":-67})
	_trap(3110, {"axis":"x", "y":-13, "head":-13, "period":107, "phase":26, "dir":-1, "range":98})
	_trap(3214, {"axis":"rock", "y":-10, "head":-67})
	_trap(3528, {"axis":"x", "y":-13, "head":-13, "period":114, "phase":53, "dir":-1, "range":170})
	_trap(4645, {"axis":"rock", "y":-10, "head":-67})
	_trap(4791, {"y":0, "head":-79, "period":116, "phase":93})
	_trap(4873, {"y":0, "head":-79, "period":116, "phase":54})
	return d

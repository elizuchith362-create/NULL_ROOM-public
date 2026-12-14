extends "res://minigames/dark_ruins/game/map.gd"

## 暴雨林 • 从被冲断的堤岸过渡到城镇的屋檐
func build()->Dictionary:
	_start({"id":5, "length":7205, "seed":55349, "checkpoint_heal":1, "theme":"storm", "exit_title":"暴雨林", "decoy":{"x":3355, "y":-47, "lane":0}, "exit":{"x":7120, "s":7100, "y":0, "lane":0}, "start":{"x":75, "y":0, "lane":0}, "ambush":[{"x": 3225.0, "y": 0.0, "minx": 3130.0, "maxx": 3410.0, "face": 1}, {"x": 3520.0, "y": 0.0, "minx": 3415.0, "maxx": 3610.0, "face": -1}]})

	# 蝠灵第一次俯冲保留完整净空；渡过急流后沿低洼河槽下探。
	_bank(294, -7)
	_bank(371, 0)
	_bank(860, 30)
	_gap(1050, 90, 1)
	_ferry(1075, 1115, 30, 8, 157, 0.5)
	_bank(1242, 62)
	_bank(1575, 28)
	_bank(2040, 0)
	_bough(1602, 1740, -16, "roof", "Fishery_1602")
	_bough(1768, 1908, -16, "timber", "NetLoft_1768")

	# 折木急流。两级脆木后紧接稳定的窄台，再上对岸。
	_bank(2200, -27)
	_gap(2310, 182, 2)
	_ferry(2323, 2373, -39, 0, 128, 0, true)
	_ferry(2387, 2431, -50, 0, 128, 0, true)
	_bough(2446, 2484, -70, "stone", "Flooded_2446")
	_bank(2590, 0)

	# 无路之门。门前分成坡顶和地面，两路都经过同一触发线。
	_bough(2785, 2934, -44, "branch", "Drift_2785")
	_bough(2962, 3065, -84, "stone", "SplitGate_2962")
	_bough(3090, 3216, -84, "stone", "HalfGate_3090")
	_bough(3245, 3418, -47, "stone", "OmenGate_3245")
	_gap(3710, 90, 1)
	_ferry(3735, 3775, 0, -7, 168, 2.3)

	# 雨幕纵道。下沉一层再经过机关，给飞行敌人留出完整的第二个空场。
	_bank(3950, 32)
	_bank(4540, 0)
	_bough(3984, 4020, -12, "branch", "Snag_3984")
	_bough(4480, 4560, -44, "roof", "BirdBlind_4480")
	_gap(4850, 94, 1)
	_ferry(4876, 4918, -2, 8, 137, 1.8)

	# 林外旧路。两级石台接到第一段屋檐，低路有守卫，上路需要跨檐。
	_bank(5050, -33)
	_bank(5170, -68)
	_bank(5420, -34)
	_bank(5816, 0)
	_bough(5080, 5134, -76, "stone", "StreetPier_5080")
	_bough(5169, 5310, -111, "roof", "Storehouse_5169")
	_bough(5338, 5465, -111, "roof", "Cottage_5338")
	_bough(5494, 5692, -78, "roof", "Tenement_5494")
	_gap(5880, 88, 1)
	_ferry(5904, 5944, 0, -7, 154, 0.2)

	# 雨中村口。踩过染坊雨篷和钟楼。中段主动断开，留出蝠灵的俯冲空场和街巷。
	_bough(6255, 6360, -44, "roof", "Porch_6255")
	_bough(6385, 6488, -71, "canvas", "DyersMarket_6385")
	_bough(6592, 6671, -44, "roof", "Lodge_6592")
	_bough(6690, 6725, -82, "stone", "Timekeeper_6690")
	_bough(6876, 6952, -44, "stone", "Arcade_6876")
	_bough(6974, 7044, -82, "roof", "Loft_6974")
	_road(7200)

	# Campaign markers • stable IDs and authored text

	_district(20, "暴雨林", "风一回来，雨就把远处的树全吞了。")
	_district(1280, "折木急流", "湿透的木头已经撑不住第二个人。")
	_district(2610, "无路之门", "树根抱着一扇门，雨却从门背后漏了进来。")
	_district(3980, "雨幕纵道", "雨声盖住机关。看准那几处红光，过箭道再等吊石落下。")
	_district(5090, "林外旧路", "树根让开了一条石路。雾里隐约能看见几间屋舍。")
	_district(6110, "雨中村口", "再往前，雨水顺着屋檐流了下来。")

	_lamp(2120, 0)
	_lamp(3840, 1)
	_lamp(6040, 2)

	_notice(415, 395, "蝠灵俯冲前会停在空中。等它掠过，再贴近动手。", "")

	_thorn(1652, 18)
	_thorn(3120, 21)
	_thorn(6324, 19)
	_thorn(6910, 20)

	_guard("stormflyer", 640, -46, 520, 760, 2, -1, 620)
	_guard("unfaced", 1844, 28, 1805, 1883, 4, -1, 1830)
	_guard("blade_pursuer", 2910, 0, 2840, 2980, 5, -1, 2890)
	_guard("stormflyer", 4330, -14, 4200, 4460, 2, -1, 4300)
	_guard("blade_pursuer", 5280, -68, 5210, 5350, 5, 1, 5260)
	_guard("unfaced", 5538, -34, 5499, 5577, 4, -1, 5500)
	_guard("stormflyer", 6455, -46, 6393, 6517, 2.5, -1, 6435)
	_guard("blade_pursuer", 6660, 0, 6594, 6726, 5, 1, 6640)
	_guard("unfaced", 7000, 0, 6961, 7039, 4, -1, 6990)

	_trap(1485, {"axis":"rock", "y":-10, "head":-67})
	_trap(1799, {"axis":"x", "y":-13, "head":-13, "period":101, "phase":72, "dir":-1, "range":92})
	_trap(1968, {"y":0, "head":-79, "period":114, "phase":37})
	_trap(2725, {"axis":"rock", "y":-10, "head":-67})
	_trap(3470, {"axis":"rock", "y":-10, "head":-67, "requires_door":true})
	_trap(4095, {"y":0, "head":-79, "period":101, "phase":63})
	_trap(4172, {"y":0, "head":-79, "period":101, "phase":91})
	_trap(4620, {"axis":"rock", "y":-10, "head":-67})
	_trap(4758, {"axis":"x", "y":-13, "head":-13, "period":106, "phase":16, "dir":-1, "range":95})
	_trap(5660, {"axis":"x", "y":-13, "head":-13, "period":106, "phase":53, "dir":-1, "range":168})
	_trap(5758, {"y":0, "head":-79, "period":104, "phase":96})
	_trap(6180, {"y":0, "head":-79, "period":110, "phase":37})
	_trap(6555, {"axis":"rock", "y":-10, "head":-67})
	_trap(6750, {"y":0, "head":-79, "period":99, "phase":46})
	_trap(6820, {"axis":"rock", "y":-10, "head":-67})
	return d

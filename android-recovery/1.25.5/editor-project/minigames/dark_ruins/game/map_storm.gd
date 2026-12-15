extends "res://minigames/dark_ruins/game/map.gd"

## 暴雨林 • 从被冲断的堤岸过渡到城镇的屋檐
func build()->Dictionary:
	_start({"id":5, "length":7205, "seed":55349, "checkpoint_heal":1, "theme":"storm", "exit_title":"暴雨林", "decoy":{"x":3355, "y":-47, "lane":0}, "exit":{"x":7120, "s":7100, "y":0, "lane":0}, "start":{"x":75, "y":0, "lane":0}, "ambush":[{"x": 3266.0, "y": -47.0, "minx": 3253.0, "maxx": 3410.0, "face": 1}, {"x": 3520.0, "y": 0.0, "minx": 3415.0, "maxx": 3610.0, "face": -1}]})

	# The crest of the uprooted pine is the crossing. Wait until the player
	# has both feet back on the bank before introducing the first dive.
	_gap(247, 111)
	_bough(271, 333, -28, "branch", "FloodPine_271")
	_bank(860, 30)

	# A cable punt drifts between the two bank winches. The downhill run
	# into the fishery is deliberately clear of enemies and projectiles.
	_gap(1080, 118, 1)
	_ferry(1116, 1162, 30, 14, 157, 0.5)
	_bank(1242, 62)
	_gap(1438, 34)
	_bank(1575, 28)
	# Tackle the fishery ridge, then the archer on the nets. A miss
	# between them is recoverable, but both sheds have solid sides.
	_bank(1602, -16)
	_bank(1740, 28)
	d.platforms.back().merge({"prop":"Fishery_1602","trail":"roof"})
	_bank(1768, -16)
	_bank(1908, 28)
	d.platforms.back().merge({"prop":"NetLoft_1768","trail":"timber"})
	_bank(2040, 0)

	# Mill race. The wheel raises the cradle; the single split span drops
	# under sustained load. The far abutment is a permanent landing.
	_bank(2200, -27)
	_gap(2310, 239, 2)
	_ferry(2334, 2382, -47, -14, 145, 0.0)
	_ferry(2406, 2456, -27, 0, 128, 0, true)
	_bough(2482, 2523, -60, "stone", "SluicePier_2482")
	_bank(2590, 0)

	# Approach the false door from one broken arch, not two matching roads.
	# The door is on the crest. The rear pursuer starts on that same deck.
	_gap(3006, 114)
	_bough(3030, 3096, -34, "stone", "Spandrel_3030")
	_bank(3245, -47)
	_bank(3418, 0)
	d.platforms.back().merge({"prop":"OmenGate_3245","trail":"stone"})
	_bank(3685, -6)
	_bank(3717, -12)
	_bank(3754, -18)
	_bank(3800, 0)

	# A single watch gantry, then a clear bat pass and a suspended stone.
	# The failed weir downstream is crossed on two uneven, static piers.
	_bank(3950, 32)
	_bank(4540, 0)
	_gap(4794, 178)
	_bough(4818, 4860, -31, "stone", "FloodCut_4818")
	_bough(4888, 4944, -6, "timber", "CatchBay_4888")

	# The road itself becomes the elevated aqueduct, then drops to the
	# street. The leaper guards the ridge; the arrow covers the descent.
	_bank(5050, -33)
	_bank(5170, -68)
	_bank(5420, -34)
	_bank(5494, -78)
	_bank(5692, -34)
	d.platforms.back().merge({"prop":"Tenement_5494","trail":"roof"})
	_bank(5816, 0)
	_gap(5855, 130)
	_bough(5879, 5961, -26, "canvas", "DyersCanal_5879")

	# One market roof. A clear plaza for the last dive, an open line
	# of sight for the archer, then a wagon beside the belfry's lost span.
	_bank(6255, -44)
	_bank(6360, 0)
	d.platforms.back().merge({"prop":"Porch_6255","trail":"roof"})
	_gap(6742, 206)
	_bough(6764, 6813, -24, "timber", "Cart_6764")
	_bough(6837, 6924, -54, "stone", "BelfryWalk_6837")
	_road(7200)
	# Campaign markers • stable IDs and authored text

	_district(20, "暴雨林", "风一回来，雨就把远处的树全吞了。")
	_district(1280, "折木急流", "湿透的木头已经撑不住第二个人。")
	_district(2610, "无路之门", "树根抱着一扇门，雨却从门背后漏了进来。")
	_district(3980, "雨幕纵道", "雨声盖住机关。看准那几处红光，过箭道再等吊石落下。")
	_district(5090, "林外旧路", "树根让开了一条石路。雾里隐约能看见几间屋舍。")
	_district(6110, "雨中村口", "再往前，雨水顺着屋檐流了下来。")


	_notice(415, 395, "蝠灵俯冲前会停在空中。等它掠过，再贴近动手。", "")

	_thorn(1681, 18)
	_thorn(6315, 22)

	_guard("stormflyer", 640, -46, 520, 760, 2, -1, 620)
	_guard("unfaced", 1844, -16, 1805, 1883, 4, -1, 1830)
	_guard("blade_pursuer", 2910, 0, 2840, 2980, 5, -1, 2890)
	_guard("stormflyer", 4330, -14, 4200, 4460, 2, -1, 4300)
	_guard("blade_pursuer", 5280, -68, 5210, 5350, 5, 1, 5260)
	_guard("unfaced", 5538, -78, 5499, 5577, 4, -1, 5500)
	_guard("stormflyer", 6455, -46, 6393, 6517, 2.5, -1, 6435)
	_guard("blade_pursuer", 6660, 0, 6594, 6726, 5, 1, 6640)
	_guard("unfaced", 7000, 0, 6961, 7039, 4, -1, 6990)

	# Six sights tied to structures, instead of fifteen repeated hazards.
	_trap(2020, {"axis":"x", "y":-13, "head":-13, "period":111, "phase":72, "dir":-1, "range":114})
	_trap(3470, {"axis":"rock", "y":-10, "head":-67, "requires_door":true})
	_trap(4068, {"y":0, "head":-79, "period":103, "phase":63})
	_trap(4134, {"y":0, "head":-79, "period":103, "phase":91})
	_trap(4620, {"axis":"rock", "y":-10, "head":-67})
	_trap(5782, {"axis":"x", "y":-13, "head":-13, "period":106, "phase":53, "dir":-1, "range":168})
	return d


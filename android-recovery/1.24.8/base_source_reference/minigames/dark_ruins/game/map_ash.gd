extends "res://minigames/dark_ruins/game/map.gd"

## 赤杉密林 • 视野开合，先识别危险再决定走哪层
func build()->Dictionary:
	_start({"id":3, "length":13535, "seed":37543, "checkpoint_heal":1, "theme":"redwood", "exit_title":"赤杉密林", "mage_end":{"x":13308, "y":0, "lane":0}, "exit":{"s":13430, "x":13450, "y":0, "lane":0}, "start":{"x":75, "y":0, "lane":0}})

	# 赤杉的树根。先从守卫脚下通过，再从另一棵树的上方越过。
	_bough(340, 526, -44, "branch", "Hornbeam_340")
	_bough(693, 835, -44, "branch", "Windfall_693")
	_bough(856, 976, -84, "branch", "LookoutOak_856")
	_bank(576, -7)
	_bank(667, 0)
	_bank(962, -38)
	_bank(1070, -70)
	_gap(1160, 30)
	_bank(1280, -36)
	_bank(1350, 0)

	# 伐木场 · 顺着料坡下降，跨越锯木槽，再从堆料斜架分段爬回。
	_bank(1430, 32)
	_bank(1540, 68)
	_gap(1660, 39)
	_bank(1830, 36)
	_bank(1950, 0)
	_bough(1585, 1704, 24, "timber", "LogLift_1585")
	_bough(1729, 1822, -16, "timber", "LogSkid_1729")
	_bough(1845, 1990, -56, "roof", "Sawmill_1845")

	# 缚箭树径。第一处落点敞开，后面的岸台把三次过机关分隔开。
	_bank(2570, -30)
	_bank(2870, 0)
	_bough(2614, 2808, -73, "branch", "SplitTrunk_2614")
	_gap(3130, 94, 1)
	_ferry(3156, 3198, 0, 8, 158, 1.7)
	_bank(3460, -29)
	_bank(3660, 0)

	# 枝台岔路。上路连跳三次可绕过巡逻，下路只需处理一处尖刺。
	_bough(3930, 4058, -43, "branch", "Dogwood_3930")
	_bough(4082, 4200, -83, "branch", "ArchCedar_4082")
	_bough(4226, 4392, -83, "branch", "HeartCedar_4226")
	_bough(4415, 4516, -43, "branch", "FallenTree_4415")
	_bank(4288, 27)
	_bank(4520, 0)
	_gap(4630, 30)
	_bank(4760, -29)
	_bank(5030, 0)

	# 吊运栈桥 · 地面可经两处深槽，空中路线沿吊梁起伏。守卫调到中间的落木台。
	_gap(5170, 102, 1)
	_ferry(5197, 5245, -2, -10, 137, 0.4)
	_bank(5420, -34)
	_bough(5340, 5510, -79, "timber", "Stockpile_5340")
	_bough(5536, 5630, -119, "timber", "Rigging_5536")
	_bough(5654, 5810, -119, "timber", "Trestle_5654")
	_bough(5833, 5930, -81, "timber", "LogDam_5833")
	_gap(5790, 33)
	_bank(5950, -6)
	_bank(6040, 0)

	# 密林刀声。给追击留整片空地，越过横枝后从斜坡脱身。
	_bough(6460, 6575, -44, "branch", "TwinStem_6460")
	_bough(6600, 6694, -84, "branch", "OakBend_6600")
	_bough(6718, 6860, -84, "branch", "OakSnap_6718")
	_bough(6886, 6974, -43, "branch", "TwinStem_6886")
	_bank(7010, -35)
	_bank(7270, 0)
	_gap(7422, 28)

	# 鹿脊高坡。三次起跳，在山脊上回到追击者的视野。
	_bank(7650, -37)
	_bank(7980, -75)
	_bank(8270, -114)
	_bank(8750, -76)
	_bank(8890, -38)
	_bank(8990, 0)
	_bough(7716, 7882, -80, "branch", "Windfall_7716")
	_bough(8042, 8180, -119, "branch", "ArchCedar_8042")
	_bough(8320, 8434, -158, "branch", "SplitTrunk_8320")

	# 悬木裂谷。首渡要读吊台，第二渡可在断枝和升降台间选路。
	_gap(9340, 96, 1)
	_ferry(9366, 9410, -2, 9, 149, 0.8)
	_bough(9540, 9616, -44, "stone", "Pier_9540")
	_bough(9642, 9804, -84, "timber", "Span_9642")
	_bough(9832, 9930, -44, "stone", "Pier_9832")
	_gap(9686, 94, 1)
	_ferry(9712, 9754, -2, -8, 161, 2.4)
	_bank(10176, -29)
	_bank(10330, 0)

	# 鹿角祠 · 随石阶登上祭台，山门后的悬空残梁可下穿回到谷底。
	_bank(10412, -38)
	_bank(10534, -78)
	_bank(10670, -114)
	_gap(10846, 34)
	_bank(10984, -78)
	_bank(11100, -38)
	_bank(11218, 0)
	_bough(10690, 10808, -157, "stone", "HartCourt_10690")
	_bough(10830, 10975, -157, "stone", "Chapel_10830")
	_bough(11020, 11100, -122, "stone", "RuinWall_11020")
	_bough(11136, 11225, -84, "stone", "RuinPier_11136")

	# 暗冠深径。先过带刺的树根，最后一名追击者在独立的缓坡下。
	_bank(11580, -34)
	_bank(11800, 0)
	_bank(12120, 30)
	_bank(12540, 0)
	_bough(11630, 11764, -77, "roof", "Warehouse_11630")
	_bough(12050, 12205, -44, "branch", "OakBend_12050")
	_bough(12234, 12374, -44, "branch", "OakSnap_12234")
	_bough(12400, 12506, -14, "branch", "Windfall_12400")
	_gap(12650, 31)

	# 杉门遗址。矮阶下行，收出一小段无威胁的对话空间。
	_bank(12810, -29)
	_bank(13080, -16)
	_bank(13170, 0)
	_road(13535)

	# Campaign markers • stable IDs and authored text

	_district(20, "赤杉密林", "离开水边，赤杉的根从干土里拱了出来。")
	_district(2190, "缚箭树径", "有人把旧机关缚在树枝上，箭落下来前有一点红光。")
	_district(3860, "枝台岔路", "半截倒木还卡在树上，正好能绕过地上的刺。")
	_district(6320, "密林刀声", "那东西没有回头。踩碎枯枝的声音，是后来才响起来的。")
	_district(7550, "鹿脊高坡", "树根在坡上露出一排，顺着跳上去。")
	_district(9120, "悬木裂谷", "崖边的根盘撑住了旧吊台，谷底看不见水。")
	_district(11390, "暗冠深径", "树冠合拢了，最后一处箭孔正藏在枝缝里。")
	_district(12750, "杉门遗址", "森林没有到头，树下却已经有了一扇门。")

	_lamp(3780, 1)
	_lamp(6250, 2)
	_lamp(9050, 4)
	_lamp(11320, 5)

	_notice(2270, 1680, "头顶的箭孔亮红时，先站在落点标记外，等箭落地再过。", "")
	_notice(6390, 5310, "利刃追击者看得更远。它亮起暖光时仍会受伤，但砍击不再打断它。", "")
	_notice(9190, 9010, "等吊台靠近再起跳。踩空了会回到裂谷边，不必重走。", "K")

	_thorn(2695, 18)
	_thorn(4150, 22)
	_thorn(7340, 18)
	_thorn(8110, 22)
	_thorn(11670, 20)

	_guard("unfaced", 432, -44, 385, 479, 4.5, -1, 462)
	_guard("unfaced", 817, 0, 771, 863, 4.5, -1, 840)
	_guard("unfaced", 3340, 0, 3294, 3386, 6, -1, 3030)
	_guard("unfaced", 4400, 27, 4357, 4443, 4.5, -1, 4220)
	_guard("unfaced", 5640, -34, 5595, 5685, 4.5, -1, 4800)
	_guard("blade_pursuer", 6730, 0, 6556, 6904, 5, -1, 5690)
	_guard("unfaced", 7800, -37, 7754, 7846, 6, -1, 7110)
	_guard("blade_pursuer", 8520, -114, 8346, 8694, 5, 1, 7970)
	_guard("unfaced", 11500, 0, 11462, 11538, 4.5, -1, 10720)
	_guard("blade_pursuer", 12328, 30, 12172, 12484, 5, -1, 11630)
	_guard("unfaced", 12940, -29, 12894, 12986, 4.5, -1, 12320)

	_trap(2440, {"y":0, "head":-84, "period":142, "phase":3})
	_trap(2990, {"y":0, "head":-84, "period":132, "phase":73})
	_trap(3550, {"y":0, "head":-84, "period":141, "phase":27})
	_trap(7160, {"y":0, "head":-84, "period":133, "phase":66})
	_trap(10040, {"y":0, "head":-84, "period":149, "phase":91})
	_trap(11930, {"y":0, "head":-84, "period":124, "phase":53})
	return d

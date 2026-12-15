extends "res://minigames/dark_ruins/game/map.gd"

## 赤杉密林 • 沿废驿道走过赤杉、锯场、鹿脊与断祠。
func build()->Dictionary:
	_start({"id":3, "length":13535, "seed":37543, "checkpoint_heal":1, "theme":"redwood", "exit_title":"赤杉密林", "mage_end":{"x":13308, "y":0, "lane":0}, "exit":{"s":13430, "x":13450, "y":0, "lane":0}, "start":{"x":75, "y":0, "lane":0}})

	# The guard watches the far side of the toll house. The next support is the
	# broken masonry of the road itself; its crown bridges a collapsed bank.
	_bough(326, 516, -46, "roof", "TollHouse")
	_bank(984, -36)
	_gap(1130, 136)
	_bough(1160, 1236, -64, "stone", "BrokenPier")
	_bank(1358, 0)

	# Take the suspended load across the pit, then the sloping side of the
	# mill. The saw tower and the outgoing skid support the two landings.
	_bank(1446, 46)
	_gap(1618, 185)
	_bough(1576, 1692, 0, "timber", "Sling")
	_bough(1717, 1840, -38, "roof", "MillLoft")
	_bank(1878, 7)
	_bank(1990, 0)

	# First arrow has a clear run-up. The fallen lintel makes a safe ramp
	# across a bed of barbs. At the ruined bridge the road edge, not an
	# unnecessary ferry in a narrow gap, is the takeoff point.
	_bough(2580, 2722, -45, "stone", "Aqueduct")
	_bank(2744, -36)
	_bank(2912, 0)
	_gap(3148, 43)
	_bank(3468, -40)
	_bank(3654, 0)

	# The snagged log leads onto a guarded colonnade above the cut.
	_bough(3998, 4176, -46, "branch", "LodgedCedar")
	_bough(4206, 4486, -75, "timber", "Gallery")
	_gap(4104, 104)
	d.platforms.back().return_x=4088.
	d.platforms.back().return_y=-46.
	_bank(4288, 27)
	_bank(4520, 0)
	_bank(4744, -29)
	_bank(5040, 0)

	# The ore sling moves vertically. Even at its upper limit the first
	# jump is within ordinary reach. The archer patrols the road past the eave.
	_gap(5160, 122, 1)
	_ferry(5190, 5252, -22, -15, 156, .25)
	_bank(5360, -34)
	_bough(5426, 5658, -81, "roof", "Storehouse")
	_bank(5810, 0)
	_bank(5980, 35)
	_bank(6130, 0)

	# An open court makes the first pursuit legible. Vault its broken
	# edge or use the projecting branch to clear it in one long arc.
	_gap(6878, 38)
	_bough(6758, 6874, -46, "branch", "Roots")
	_bank(7010, -37)
	_bank(7290, 0)

	# The deer spine has three distinct banks. The crown of the uprooted
	# cedar at the middle one carries directly to the last crest.
	_bank(7650, -37)
	_bank(7980, -76)
	_bough(8040, 8216, -121, "branch", "SplitCedar")
	_bank(8244, -114)
	_bank(8760, -68)
	_bank(8900, -28)
	_bank(8980, 0)

	# Catch a single horizontal carriage from a sheltered loading dock.
	# Its high lip keeps pursuers from shoving waiting players into the cut.
	_bough(9182, 9384, -51, "stone", "Gantry")
	_gap(9330, 226, 1)
	_ferry(9417, 9501, -3, 26, 208, .4)
	_bank(9694, 35)
	_bank(9890, 0)
	_bank(10176, -29)
	_bank(10344, 0)

	# The shrine lost its nave. Use the west arcade, the elevated baldachin
	# and the broken east eave in sequence. No chosen ability is required.
	_gap(10604, 308)
	_bough(10502, 10662, -45, "stone", "WestArcade")
	_bough(10688, 10810, -82, "roof", "AntlerShrine")
	_bough(10842, 10970, -47, "stone", "EastArcade")

	# The barbs are beyond the kiln. The last arrow is set
	# into the woods before the open pursuit bowl.
	_bank(11590, -40)
	_bough(11630, 11774, -85, "roof", "CharcoalHut")
	_bank(11800, 0)
	_bank(12120, 30)
	_bank(12540, 0)
	_gap(12667, 42)

	# Clear ground for the last ram, followed by a protected conversation.
	_bank(12810, -29)
	_bank(13086, 0)
	_road(13535)

	# Campaign markers • stable IDs and authored text

	_district(20, "赤杉密林", "离开水边，赤杉的根从干土里拱了出来。")
	_district(2190, "缚箭树径", "有人把旧机关缚在树枝上，箭落下来前有一点红光。")
	_district(3860, "断枝长廊", "半截倒木还卡在树上，另一端接着长廊。")
	_district(6320, "密林刀声", "那东西没有回头。踩碎枯枝的声音，是后来才响起来的。")
	_district(7550, "鹿脊高坡", "树根在坡上露出一排，顺着跳上去。")
	_district(9120, "悬木裂谷", "崖边的根盘撑住了旧吊台，谷底看不见水。")
	_district(11390, "暗冠深径", "树冠合拢了，最后一处箭孔正藏在枝缝里。")
	_district(12750, "杉门遗址", "森林没有到头，树下却已经有了一扇门。")

	_lamp(11320, 5)

	_notice(2270, 1680, "头顶的箭孔亮红时，先站在落点标记外，等箭落地再过。", "")
	_notice(6390, 5310, "利刃追击者看得更远。它亮起暖光时仍会受伤，但砍击不再打断它。", "")
	_notice(9190, 9010, "等吊台靠近再起跳。踩空了会回到裂谷边，不必重走。", "K")

	_thorn(2620, 64)
	_thorn(4038, 46)
	_thorn(8094, 37)
	_thorn(11878, 20)

	_guard("unfaced", 623, 0, 604, 652, 4.5, -1, 462)
	_guard("unfaced", 817, 0, 771, 863, 4.5, -1, 840)
	_guard("unfaced", 3340, 0, 3294, 3386, 6, -1, 3030)
	_guard("unfaced", 4400, -75, 4357, 4443, 4.5, -1, 4220)
	_guard("unfaced", 5750, -34, 5730, 5790, 4.5, -1, 4800)
	_guard("blade_pursuer", 6730, 0, 6556, 6868, 5, -1, 5690)
	_guard("unfaced", 7800, -37, 7754, 7846, 6, -1, 7110)
	_guard("blade_pursuer", 8520, -114, 8346, 8694, 5, 1, 7970)
	_guard("unfaced", 11500, 0, 11462, 11538, 4.5, -1, 10720)
	_guard("blade_pursuer", 12328, 30, 12172, 12484, 5, -1, 11630)
	_guard("unfaced", 12940, -29, 12894, 12986, 4.5, -1, 12320)

	_trap(2440, {"y":0, "head":-84, "period":142, "phase":3})
	_trap(3568, {"y":0, "head":-84, "period":141, "phase":27})
	_trap(7160, {"y":0, "head":-84, "period":133, "phase":66})
	_trap(10040, {"y":0, "head":-84, "period":149, "phase":91})
	_trap(11930, {"y":0, "head":-84, "period":124, "phase":53})
	# Match the same archer slot to the new landing, preserving patrol identity and HP.
	d.patrol_posts=preload("res://minigames/dark_ruins/game/ruin_patrol.gd").POSTS[3].duplicate(true)
	for post:Array in d.patrol_posts:
		if post[0]==4:
			post[2]=5750;post[3]=-34;post[4]=5730;post[5]=5790
	return d

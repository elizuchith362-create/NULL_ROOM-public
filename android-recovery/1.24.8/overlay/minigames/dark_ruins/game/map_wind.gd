extends "res://minigames/dark_ruins/game/map.gd"

## 折枝林 • 林沟 → 风筝阁 → 越脊 → 坠枝 → 风磨 → 林道
## Every named surface is the upper edge of its own landmark in woodland_4.
## The route needs no particular chapter-three gift.
func build()->Dictionary:
	_start({"id":4, "length":5440, "seed":47305, "checkpoint_heal":1, "theme":"windwood", "exit_title":"折枝林", "exit":{"x":5345, "s":5325, "y":-2, "lane":0}, "start":{"x":75, "y":0, "lane":0}})

	# Wind-scoured hollow. First clear the briar bed, then bound up to the
	# straight where a charging shell has room to run out its whole dash.
	_bank(216, 30)
	_bank(409, 0)
	# The rafters cross the broken bank. The eaves leave full headroom.
	_gap(1030, 160)
	_bough(1054, 1245, -46, "roof", "KiteLoft")

	# Up the buttress of the bell house; no extra slab across its roof.
	_bank(1526, -35)
	_gap(1685, 126)
	_bough(1707, 1784, -74, "stone", "BellPillar")
	_bank(1811, -109)
	# One solid shoulder between the press and the timed crest. The plank
	# bows after landing, so its take-off corner is close to the arch.
	_bank(2250, -146)
	_gap(2370, 174, 1)
	_ferry(2400, 2454, -158, 0, 128, 0, true)
	_bough(2479, 2590, -193, "stone", "WindShrine")

	# High hornbeam patrolled; the lower hollow allows a short hop under
	# the branch and below the line of sight of the patrolling leaper.
	_bank(2632, -113)
	_bank(2695, -76)
	_bank(2745, -36)
	_bough(2768, 2914, -116, "branch", "Hornbeam")
	_bank(2970, -42)
	_bank(3300, -2)
	_bough(3342, 3470, -49, "stone", "FallenGate")

	# The mill lifts a load up to the slate roof. No lower bypass: at the
	# bottom of its stroke the upper roof is just too high; at the top it
	# is a normal 33-unit jump. Step off onto the lit annex to descend.
	_gap(3776, 280, 1)
	_bough(3738, 3798, -48, "stone", "MillFoot")
	_ferry(3821, 3879, -61, -14, 176, 2.4)
	_bough(3901, 3986, -108, "roof", "MillGantry")
	_bough(4008, 4064, -56, "roof", "MillWing")

	# Ride the carrier across, then choose an upper or lower approach.
	_gap(4340, 150, 1)
	_ferry(4385, 4445, -11, 17, 158, 2.2)
	_bank(4550, -34)
	# The border rack now supports a true elevated maintenance deck.
	# Jump onto it to avoid the stone press below, or pass underneath
	# during the return stroke. Both routes rejoin before the last arrow.
	_bough(4605, 4725, -78, "roof", "BorderDeck")
	_bank(4850, -2)
	_road(5430)

	_district(20, "折枝林", "风停了，满地的断枝却像刚刚落下。")
	_district(1496, "裂木坡", "踩上裂开的横木，就别停太久。")
	_district(2662, "树根夹道", "半埋在树根里的弩，正对着林间小路。")
	_district(3710, "无风林缘", "跨过吊桥，压架上层和棚下都能通过。棚外仍有落箭。")
	_lamp(2180, 0)
	_lamp(3670, 1)
	_notice(618, 490, "前面两处红光交替亮起。过了第一道箭，别急着闯第二道。", "")
	_notice(1850, 1875, "先让吊石砸下来。等它升回去，再贴地通过。", "")
	_notice(3010, 3380, "横箭贴着地面。看到红光，就留出一步助跑。", "")

	_thorn(295, 21)
	_thorn(2850, 17)
	_thorn(3376, 39)
	_guard("unfaced", 1330, 0, 1288, 1372, 4, -1, 1378)
	_trap(768, {"y":0, "head":-79, "period":116, "phase":54})
	_trap(858, {"y":0, "head":-79, "period":116, "phase":11})
	_trap(2022, {"axis":"rock", "y":-10, "head":-67})
	_trap(3236, {"axis":"x", "y":-13, "head":-13, "period":112, "phase":26, "dir":-1, "range":138})
	_trap(4652, {"axis":"rock", "y":-10, "head":-24})
	_trap(4782, {"y":0, "head":-79, "period":116, "phase":93})
	return d


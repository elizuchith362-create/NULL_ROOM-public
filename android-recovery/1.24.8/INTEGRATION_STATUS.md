# Integrated QA — 2026-12-15

Exact release 1.24.8 verified; original 20-file restoration plus one new
L1 rig resource. The final overlay contains 21 resources; no changes to
existing public Web project. Current overlay hashes are tracked separately.

| Chapter | Integrated work | Verification |
|---|---|---|
| 1 | Native aqueduct waterwheel and suspended lift driven by the same 172-tick cycle; fixed rope tops, following rope ends | All 172 phases; ordinary-input route won, 10 structure surfaces and both ferries visited, 0 pits, 5 HP |
| 2 | Estuary roots, slip roof, river ferry, mill and high/low route integrated from final author package | Native route won, four original lamp slots, mage conversation and exit, 0 rescues, 4 HP |
| 3 | Functional toll house, waterworks, timber and masonry arcades integrated from final author package | Eight physics runs won; seven skill/story paths won and next level 4 selected |
| 4 | BorderRack playable deck plus lower timed press route; removed extra horizontal arrow and aligned press contact | Six author route runs won; final high/low reruns won, 0 pits; 20/20 scene checks; upper damage 0 vs lower 1 |
| 5 | Windfall forest, mill, ferry, wet arcades, drying frames and bell town integrated from final author package | Native route won in 4055 ticks; 3 lamps, 1 ambush, all planned shelf and dynamic supports, 0 pits, 4 HP |
| 6 | Supported bell arcade and choir loft, fewer duplicate fragile deck obstacles, preserve existing boss | 86 gap + 19 tower transitions have a feasible jump; 12 native camera streaming locations; 47 enemies and seven old lamp IDs; boss 56.25 HP, 16-tick turn, normal/skill front damage multipliers 0.25/0.75, unguarded rear/open 1.0 |

Final map/setup parity: **1095 checks, 0 failures**, six native chapter
instances loaded. All six chapters now have individual input-driven clears.

## Chapter 6 replay from the delivered Android package

Godot 4.7.2 loaded the resources extracted from the delivered test APK
(SHA-256 `4420aeb0a7aa267c83947b4b55a45e76c8e6b48abd1ca6c8afdcd38364b91d64`).
The test starts a fresh chapter at x=75 with five HP, accepts the first
offered skill and drives the native scene through its tick input. It reads
terrain and enemy state to choose inputs. It never activates the skill,
writes player coordinates or health, or uses practice mode or respawns.

The route touched lamps 0–6, defeated Iron Oath, landed on all 20 tower
flights, triggered the summit conversation and reached won with 2 HP and
zero pit falls in 25,035 simulation ticks. See
[evidence/integrated/l6_apk_journey.log](evidence/integrated/l6_apk_journey.log).
The timing is a scripted run, not an estimate of player completion time.

The QA harness closes music and allows audio cleanup before process exit.
Older logs are preserved for comparison. No runtime gameplay code changed.

Desktop QA used Godot 4.7.2. L1 and L4 also received desktop software-render
spot checks. Actual Android installation, full native world progression,
frame-rate, touch responsiveness, and the entire L6 visual sequence still
require manual testing. No official signed upgrade or new Web deployment is
claimed.

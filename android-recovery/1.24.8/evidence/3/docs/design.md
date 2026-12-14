# 赤杉密林 · Forest Post Road

A campaign remake made against 1.24.8. No changes to global movement, skill pool, actors, dialogue, checkpoint data format, or chapter transition logic. Chapter identifiers, eight regions, signs and voice lines, the actors’ slot order/loot IDs, four saved-lamp IDs and final mage location are retained. The long forest is crossed at ground level. Roofs, struts, broken stonework and the antler shrine carry the actual contact surfaces rather than a second generic platform. Every bright rim is a landing, with double brass flashes shared by ordinary and hanging ledges.

A separate QA-only tap controller runs the route from gameplay commands rather than granting health, warping, erasing enemies or opening progression. Capture spots in render/final are static scene previews and independent of the full input-only traversals.

## Integration and route

Overlay only the three files under overlay/ at the game resource root and rebuild its sparse index. No shared script edits or patrol hook required. The seven campaign patrol assignments keep their footing. The 38 local pieces of architecture are prebuilt as Woodland; qa/bake.gd is its editable scene source. Do not install QA files into the game.

- Guardhouse bypass, broken stone pier, suspended log and mill landing.
- Aqueduct over the first trap bed; the fallen branches lead to a raised arcade over a second guard, or a lower combat line.
- Vertical freight hoist, storehouse roof, pursuit courtyard, deer ridge and split cedar.
- A sheltered western dock, cable carriage and antler shrine. Only the two broken stone wings and the shrine canopy carry you across the nave.
- An optional charcoal hut, last charge lane and quiet space before the mage and exit.

33 → 15 walkable props; 4 → 2 moving carriages; 11 → 8 broken-road sections; 5 → 4 thorn beds; 6 → 5 arrow placements. Minimum clearance under a walkable canopy is 45 map units. Warm highlights recede behind brass edge markers. The new cedar boughs occupy four parallax bands behind the actor. No added fullscreen passes or live lights.

## Reproduction

From campaign_redesign/l3 in the restored 1.24.8 workspace, with ../base and ../stage.py, plus Godot Linux 4.7.2. Optional screenshots use the shared Xvfb and Vulkan llvmpipe setup.

    chmod +x qa/*.sh
    ./qa/test.sh             # bake, verify surfaces, inputs, dialogue, skill choices and handoff
    ./qa/test.sh --render    # same plus 15 static visual previews at 1280 × 576

Route variations include ±4 units in takeoff position, the lower alternative and four lamp resumes (1, 2, 4, 5). The main scene test selects each skill through an actual three-choice offer, runs through without requiring skill activation, and checks the mage and exit dialogues, retained skill and transition to chapter 4. These are Godot desktop engine tests, not measurements from an Android handset.

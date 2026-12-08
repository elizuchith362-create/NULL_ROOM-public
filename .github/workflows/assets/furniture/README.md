# Current imported bedroom assets

This inventory documents only the GLBs referenced by the active 3D runtime on `release/3d-latest`. Old asset names are intentionally omitted so they are not accidentally reintroduced. Original collision bodies and interaction areas remain in the scene; imported models replace visuals only.

| Active asset | File size | Runtime role |
|---|---:|---|
| `../bed/20261203170524_b269ac59.glb` | 4,795,796 bytes | Uploaded bed visual |
| `bedside_cabinet.glb` | 2,659,444 bytes | Uploaded bedside cabinet |
| `bedside_lamp.glb` | 6,582,112 bytes | Uploaded bedside lamp |
| `desk_chair_set.glb` | 13,483,604 bytes | Desktop desk/chair visual |
| `desk_chair_set_mobile_optimized.glb` | 6,127,068 bytes | Mobile/Web desk/chair visual |
| `optimized_computer_set.glb` | 2,270,980 bytes | Previous validated CRT, tower, keyboard and mouse; retained as temporary fallback |
| `vintage_computer_set_20261206.glb` | 19,470,716 bytes (uploaded locally; repository copy pending) | Replacement computer assembly; 329,570 vertices / 497,250 triangles; target 0.79 m world scale |
| `rear_door.glb` | 5,468,192 bytes | Fixed rear-door casing and leaf; original locked-door collision remains |
| `optimized_wall_clock.glb` | 1,915,148 bytes | Current clock shell; original three animated hand pivots remain |
| `Operable_Double_Door_Wardrobe.glb` | 8,470,752 bytes (generated during CI) | Uploaded carcass plus mirrored left/right doors; independent pivots, 1.55 m leaves, preserved PBR/UV data |
| `20261203203413_990d241e.glb` | 6,469,984 bytes | Newly uploaded independent wooden window frame; transparent glass, night view and interaction remain separate |
| `full_length_mirror_optimized.glb` | 9,732,688 bytes | Ornate mirror frame; a glass surface is generated when the source contains frame only |
| `bookshelf_optimized_mobile.glb` | 7,999,116 bytes | Uploaded bookshelf visual |
| `antique_book_stack_mobile_optimized.glb` | 4,312,696 bytes | Four-book stack placed on the bookshelf |

## Wardrobe source and generation

- The two uploaded source files remain at repository root: `20261206155806_678e54e3.glb` (carcass, 5,338,624 bytes) and `20261206160453_f8aaa67e.glb` (single door leaf, 3,276,712 bytes).
- `scripts/build_wardrobe_model.py` builds `assets/furniture/Operable_Double_Door_Wardrobe.glb` before Godot import. It rotates the door upright, mirrors it, fits both leaves to the measured carcass, preserves UV/PBR maps, and verifies a zero-width centre seam and zero outer gaps.
- The generated GLB is a build product, not a manually edited binary checked into the source branch. Godot imports it during the same CI run that validates the native hinge pivots, collision and animation.

## Integration rules

- `vintage_computer_set_20261206.glb` is the intended replacement. The runtime selects it automatically when present, fits its measured base to the desktop at a uniform 0.72 m world scale, isolates its +Z-facing 16:9 CRT face, and applies one full-width blue overlay. It contains 497,250 triangles, below the 550,000-triangle mobile budget. Until the GLB is added at the listed path, the previous `optimized_computer_set.glb` remains as a temporary fallback. The original ComputerInteraction area, screen power animation, screen light, seated/standing flow and game-launch bridge remain intact.
- The desk/chair GLB is visual-only. The merged chair-side vertices are translated upward by 5.5 cm without stretching the chair; the separate chair physics body is lifted by the matching world-space amount so the seat, back, legs and seat transition stay aligned. The desk footprint is widened by 12% and its collision is enlarged to match. The uploaded computer is enlarged by a further 8% to about 0.92 m uniform world scale. The desk and chair retain separate collision bodies and the ComputerInteraction area.
- The previous wardrobe GLB has been removed pending a complete replacement. See `WARDROBE_AI_HANDOFF.md` for the exact importer contract, preserved scene nodes, controller, tests and audio. The temporary articulated placeholder remains active; collision and interaction are preserved.
- The new window GLB contains the independent frame. The original transparent pane, distant night scenery, and WindowInteraction area are retained; legacy window trim and curtain meshes are hidden to prevent doubled geometry. The roller blind is generated separately with lightweight primitives.
- The rear door remains locked. Its uploaded casing/leaf are visual replacements; the original collision barrier is preserved.
- The optimized clock shell is used with the existing hour, minute and second pivots, preserving ticking and story animation.
- The bookshelf and four-book stack are separate assets. The book stack is not a replacement for the bookshelf.
- Missing or invalid imported assets must never silently remove gameplay collision or interaction nodes. Fallback visuals should remain visible when an imported replacement fails validation.

## Validation

The current Godot smoke tests cover imported furniture geometry/materials, window aperture alignment, computer model visibility, original collision bodies, and mobile interaction input. Wardrobe-specific GLB assertions are conditional and resume when the replacement asset is restored. Browser regression covers title entry, the live 3D room, room/computer interaction, and the embedded v4 game bridge.

# Current imported bedroom assets

This inventory documents only the GLBs referenced by the active 3D runtime on `release/3d-latest`. Old asset names are intentionally omitted so they are not accidentally reintroduced. Original collision bodies and interaction areas remain in the scene; imported models replace visuals only.

| Active asset | File size | Runtime role |
|---|---:|---|
| `../bed/20261203170524_b269ac59.glb` | 4,795,796 bytes | Uploaded bed visual |
| `bedside_cabinet.glb` | 2,659,444 bytes | Uploaded bedside cabinet |
| `bedside_lamp.glb` | 6,582,112 bytes | Uploaded bedside lamp |
| `desk_chair_set.glb` | 13,483,604 bytes | Desktop desk/chair visual |
| `desk_chair_set_mobile_optimized.glb` | 6,127,068 bytes | Mobile/Web desk/chair visual |
| `optimized_computer_set.glb` | 2,270,980 bytes | Current uploaded CRT, tower, keyboard and mouse; 48,910 triangles |
| `rear_door.glb` | 5,468,192 bytes | Fixed rear-door casing and leaf; original locked-door collision remains |
| `optimized_wall_clock.glb` | 1,915,148 bytes | Current clock shell; original three animated hand pivots remain |
| `Operable_Double_Door_Wardrobe.glb` | 13,076,400 bytes | Current wardrobe: fixed carcass plus separate left/right door-pivot meshes |
| `20261203203413_990d241e.glb` | 6,469,984 bytes | Newly uploaded independent wooden window frame; transparent glass, night view and interaction remain separate |
| `full_length_mirror_optimized.glb` | 9,732,688 bytes | Ornate mirror frame; a glass surface is generated when the source contains frame only |
| `bookshelf_optimized_mobile.glb` | 7,999,116 bytes | Uploaded bookshelf visual |
| `antique_book_stack_mobile_optimized.glb` | 4,312,696 bytes | Four-book stack placed on the bookshelf |

## Integration rules

- `optimized_computer_set.glb` is the active computer model. Its complete assembly is scaled down by 10% from the previous fit while preserving the authored proportions; it remains below the 550,000-triangle mobile budget and replaces the old monitor, keyboard and mouse visuals. The original ComputerInteraction area and seated/standing flow remain.
- The desk/chair GLB is visual-only. The desk and chair retain separate collision bodies, the ComputerInteraction area, and the seat transition.
- `Operable_Double_Door_Wardrobe.glb` contains a fixed `Wardrobe_Body` plus separate left/right door meshes under pivot-named nodes. In the uploaded file both pivot nodes are at the model origin. The left leaf occupies negative model X and hinges on its outer -X edge; the right leaf occupies positive model X and hinges on its outer +X edge. `main_world.gd` derives both real hinges from the transformed door-mesh bounds and offsets each leaf to preserve the closed silhouette. `WardrobeDoorController.gd` animates the leaves inward in opposite directions (the GLB has no baked animation clips). The original wardrobe collision and interaction group remain.
- The new window GLB contains the independent frame. The original transparent pane, distant night scenery, and WindowInteraction area are retained; legacy window trim and curtain meshes are hidden to prevent doubled geometry. The roller blind is generated separately with lightweight primitives.
- The rear door remains locked. Its uploaded casing/leaf are visual replacements; the original collision barrier is preserved.
- The optimized clock shell is used with the existing hour, minute and second pivots, preserving ticking and story animation.
- The bookshelf and four-book stack are separate assets. The book stack is not a replacement for the bookshelf.
- Missing or invalid imported assets must never silently remove gameplay collision or interaction nodes. Fallback visuals should remain visible when an imported replacement fails validation.

## Validation

The current Godot smoke tests cover imported furniture geometry/materials, wardrobe open/close interaction, window aperture alignment, computer model visibility, original collision bodies, and mobile interaction input. Browser regression covers title entry, the live 3D room, room/computer interaction, and the embedded v4 game bridge.

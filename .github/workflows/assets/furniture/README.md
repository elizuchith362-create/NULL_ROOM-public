# Imported bedroom furniture

These GLBs are the current runtime assets for the 3D bedroom. The main scene loads them from `main_world.gd`; the original collision bodies and interaction areas remain separate so visual replacements do not break movement or interaction.

| Asset | File size | Runtime role |
|---|---:|---|
| `bedside_cabinet.glb` | 2,659,444 bytes | Compact two-drawer bedside cabinet |
| `bedside_lamp.glb` | 6,582,112 bytes | Bedside lamp visual; lighting remains controlled by the scene's OmniLight3D |
| `bookshelf_optimized_mobile.glb` | 7,999,116 bytes | Mobile bookshelf visual; original collision and interaction target are retained |
| `antique_book_stack_mobile_optimized.glb` | 4,312,696 bytes | Four-book stack placed on the bookshelf lower tier |
| `desk_chair_set.glb` | 13,483,604 bytes | Combined desk-and-chair visual assembly; 402,204 triangles currently exceed the 180,000-triangle mobile/Web budget, so mobile/Web still use the procedural fallback |
| `optimized_computer_set.glb` | 2,270,980 bytes (2.17 MiB) | Mobile-optimized CRT, tower, keyboard and mouse assembly |
| `rear_door.glb` | 5,468,192 bytes (5.21 MiB) | Optimized wooden rear door; runtime separates the fixed casing from the animated leaf/handle |
| `optimized_wall_clock.glb` | 1,915,148 bytes (1.83 MiB) | Mobile-optimized textured clock case/dial; original scene hands and independent animation pivots are retained |
| `window_curtains_optimized.glb` | 4,319,996 bytes (4.12 MiB) | Imported curtain visual; 74,019 triangles, fitted to the measured wall aperture while the original rod/tie details and interaction remain |
| `optimized_window_frame.glb` | 3,105,916 bytes | Separate window-frame visual fitted to the measured wall aperture |
| `full_length_mirror_optimized.glb` | 9,732,688 bytes | Ornate mirror frame; 191,950 triangles currently exceed the 120,000-triangle mobile/Web budget, so mobile/Web still use the procedural fallback; reflective surface is generated separately |

The bed model is stored separately at `res://assets/bed/optimized_bed.glb`.

## Compatibility notes

- The computer, clock, bed and window-frame runtime constants point to their optimized filenames. Do not restore the older `computer_set.glb`, `wall_clock.glb`, `bed.glb` or `window_frame.glb` names.
- The optimized clock GLB supplies only the textured case/dial. Runtime fits it to the original clock envelope and keeps the three scene-authored animated hands; no geometry-based hand splitter is needed.
- The bookshelf and book stack are separate assets. The stack is not a bookshelf replacement.
- The curtain GLB is actively instantiated by `main_world.gd` and replaces the old procedural curtain panels only after its geometry and mobile triangle budget pass; the procedural panels remain as a safe fallback.
- The merged, permanently closed wardrobe GLB has been removed because it was only loaded invisibly as a reference. The visible hollow cabinet and independently hinged left/right doors are built by the runtime; the original collision body and interaction area remain active.
- The mirror GLB supplies the frame; the mirror glass/reflection surface is generated separately. Its current triangle count also means the GLB is not used on mobile/Web until a lighter export is supplied.
- The desk/chair GLB is present and wired, but its 402,204 triangles exceed the current mobile/Web budget. Do not describe it as active on those targets until the model is decimated or a lighter mobile export replaces it.
- Keep the original scene collision bodies and interaction areas. Imported visual models must not replace player-facing physics or interaction logic.

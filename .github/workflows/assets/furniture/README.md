# Imported bedroom furniture

The imported furniture GLBs listed below load as visual replacements when present. The original scene collision bodies and interaction areas remain in place; the procedural meshes are kept as fallbacks. The rear door and wall clock are single-mesh source assets, so the runtime partitions their triangles into a fixed door frame/locked leaf and a clock shell/three independently animated hands.

| Asset | File size | Runtime role |
|---|---:|---|
| `bedside_cabinet.glb` | 2,659,444 bytes | Compact two-drawer nightstand; approximately 0.60 x 0.58 x 0.53 m after scene scaling |
| `bedside_lamp.glb` | 6,582,112 bytes | Bedside lamp; approximately 0.30 x 0.48 x 0.30 m after scene scaling |
| `desk_chair_set.glb` | 13,483,604 bytes | Combined desk-and-chair visual assembly; original desk and chair physics remain separate |
| `computer_set.glb` | 21,120,968 bytes (20.14 MiB) | Retro CRT, tower, keyboard and mouse assembly; approximately 0.645 x 0.404 x 0.617 m after the 0.875 model scale and 0.85 desk-node scale |
| `rear_door.glb` | 5,468,192 bytes (5.21 MiB) | Optimized wooden rear door; split at runtime so the casing remains fixed and the leaf/handle follow the original hinge animation |
| `wall_clock.glb` | 5,887,560 bytes (5.62 MiB) | Optimized vintage wall clock; shell and three pointer meshes are separated at runtime so ticking and chapter-event animations remain active |
| `wardrobe_optimized.glb` | 4,139,456 bytes (3.95 MiB) | Retained as a hidden source reference because it is one merged mesh; the visible hollow cabinet uses independent procedural left/right hinged leaves so the doors can actually open |
| `window_curtains_optimized.glb` | 4,319,996 bytes (4.12 MiB) | Complete wooden window plus paired curtain visual; fitted to the measured wall aperture from the four window-opening collision solids while retaining the transparent glass, distant night view and interaction area |
| `antique_book_stack_mobile_optimized.glb` | 4,312,696 bytes (4.11 MiB) | Four-book stack; 99,110 triangles and three embedded 1024 x 1024 JPEG textures, placed on the bookshelf lower tier |

## Compatibility notes

- The optimized four-book stack is committed as `antique_book_stack_mobile_optimized.glb` (4,312,696 bytes; 99,110 triangles; three embedded 1024 x 1024 JPEG textures). Runtime loads it from `res://assets/furniture/antique_book_stack_mobile_optimized.glb`.
- The separate optimized bookshelf file is supplied as `bookshelf_optimized_mobile.glb` (7,999,116 bytes; 159,665 triangles; three 1024 x 1024 PBR maps). Upload it to `.github/workflows/assets/furniture/bookshelf_optimized_mobile.glb` in the private repository. Runtime expects `res://assets/furniture/bookshelf_optimized_mobile.glb`; when present it replaces the procedural carcass and shelf boards. It is fitted to a natural `1.85 x 1.22 x 0.48 m` envelope and the original StaticBody3D collider is resized only after the imported model passes validation; the BookshelfInteraction target is refitted from visible model bounds.
- The four-book stack is not a bookshelf replacement. Once the separate bookshelf GLB is installed, the stack is positioned on its lower shelf; until then, it remains aligned with the procedural fallback shelf.

- The nightstand is the small two-drawer bedside cabinet, not the room's full-size wardrobe.
- The desk/chair GLB is a combined visual model, but the scene retains separate desk and chair collision bodies, the computer interaction Area3D, and the seated/standing transition.
- The computer is scaled to fit inside the existing 1.70 x 0.61 m tabletop footprint. Its screen faces the player seat, and the original `computer_interaction` group remains active.
- The computer GLB's source bounds are offset toward +Z relative to its origin. The runtime applies a `-0.065` desk-local Z alignment so the assembly is centered on the tabletop depth.
- The dimensions above are calculated from the GLB position accessor bounds. The measured depth is approximately 0.617 m, slightly greater than the documented 0.61 m tabletop depth; verify the imported tabletop edge clearance in the rendered scene before treating the fit as visually confirmed.
- Missing or invalid optional furniture GLBs generally leave their procedural visuals visible. The bookshelf books are the exception: their hand-built placeholders are hidden so the wrong book model is never shown.
- The rear door GLB casing is fitted to the measured back-wall aperture using the left/right wall collision edges and header underside. Its fixed casing and leaf are separated from the single source mesh; the original DoorBody and CollisionShape3D remain fitted to the imported leaf bounds. The door is intentionally permanently locked and cannot swing open.
- The wall-clock GLB is centred on the existing WallClock node. Its three source pointers are separated from the dial mesh and attached to the original HourHandPivot, MinuteHandPivot and SecondHandPivot nodes, preserving the existing story animation and ticking logic. Dark base-color textures are brightened at runtime; emission and local accent lights are disabled.
- The optimized wardrobe GLB is instantiated and validated but kept hidden because it is a merged surface with no independently movable door leaves. The visible hollow cabinet has a fixed carcass/interior and separate left/right hinged doors, animated through 118-degree opposing swings. The original Wardrobe StaticBody3D, BoxShape3D collider and WardrobeInteraction Area3D/group remain unchanged.
- The optimized window-and-curtain GLB contains the wooden frame, crossbars, rod, tie-backs and both cloth panels. Its target width/height and centre are measured at runtime from the rear/front wall segments, sill and header collision shapes, rather than using a hardcoded outer-frame guess. Legacy frame/trim/curtain hardware is hidden to prevent double geometry; the original transparent glass, distant night scenery, WindowInteraction Area3D and group remain active.
- CircleCI and the public GitHub Actions workflow both run `imported_wardrobe_curtains_smoke.gd` after Godot imports the project. The dedicated test checks imported geometry, UVs/materials, legacy-mesh visibility and the original wardrobe/window interaction colliders.
- CircleCI and the public GitHub Actions workflow also run `bedroom_layout_smoke.gd`. It measures transformed world-space collision bounds and guards the wardrobe/right-wall, bed/nightstand, desk/chair, bookshelf/desk and bed/rug clearances against accidental layout regressions.
- The runtime separates the clock's three hands including their back-facing caps, so the original pointer silhouettes are not left behind on the static dial. The current triangle partition is 80,739 clock-shell triangles plus 784 hour-hand, 1,291 minute-hand and 662 second-hand triangles (83,476 total). Split meshes compact their vertex/UV buffers instead of duplicating the full source mesh for every part.
- These files are visual-only replacements; no imported model is allowed to silently replace or remove gameplay collision and interaction nodes.

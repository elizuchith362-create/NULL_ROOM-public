# Imported bedroom furniture

All four furniture GLBs listed below are committed in this directory and load as optional visual replacements. The original scene collision bodies and interaction areas remain in place; the procedural meshes are kept as fallbacks.

| Asset | File size | Runtime role |
|---|---:|---|
| `bedside_cabinet.glb` | 2,659,444 bytes | Compact two-drawer nightstand; approximately 0.60 x 0.58 x 0.53 m after scene scaling |
| `bedside_lamp.glb` | 6,582,112 bytes | Bedside lamp; approximately 0.30 x 0.48 x 0.30 m after scene scaling |
| `desk_chair_set.glb` | 13,483,604 bytes | Combined desk-and-chair visual assembly; original desk and chair physics remain separate |
| `computer_set.glb` | 21,120,968 bytes (20.14 MiB) | Retro CRT, tower, keyboard and mouse assembly; approximately 0.645 x 0.404 x 0.617 m after the 0.875 model scale and 0.85 desk-node scale |

## Compatibility notes

- The nightstand is the small two-drawer bedside cabinet, not the room's full-size wardrobe.
- The desk/chair GLB is a combined visual model, but the scene retains separate desk and chair collision bodies, the computer interaction Area3D, and the seated/standing transition.
- The computer is scaled to fit inside the existing 1.70 x 0.61 m tabletop footprint. Its screen faces the player seat, and the original `computer_interaction` group remains active.
- The computer GLB's source bounds are offset toward +Z relative to its origin. The runtime applies a `-0.065` desk-local Z alignment so the assembly is centered on the tabletop depth.
- The dimensions above are calculated from the GLB position accessor bounds. The measured depth is approximately 0.617 m, slightly greater than the documented 0.61 m tabletop depth; verify the imported tabletop edge clearance in the rendered scene before treating the fit as visually confirmed.
- Missing or invalid optional GLBs leave the original procedural visuals visible.
- These files are visual-only replacements; no imported model is allowed to silently replace or remove gameplay collision and interaction nodes.

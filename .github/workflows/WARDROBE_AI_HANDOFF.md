# Wardrobe replacement handoff

Status: the previous wardrobe GLB has been removed from the active project. The room currently uses the lightweight articulated placeholder. Do not spend time repairing the old model.

## Files to inspect

| File | Role | What the replacement AI should change |
|---|---|---|
| `.github/workflows/main_world.gd` | Model path, GLB validation, mesh fitting, hinge creation, fallback and open/close dispatch | Replace the old GLB node-name adapter and remove obsolete measured-geometry corrections once the new model is approved. Preserve collision and interaction setup. |
| `.github/workflows/main_world.tscn` | Wardrobe placeholder visuals, collision body and interaction area | Keep `BedroomFurniture/Wardrobe`, its `CollisionShape3D`, and `BedroomFurniture/WardrobeInteraction`; placeholder meshes may be hidden/replaced. |
| `.github/workflows/WardrobeDoorController.gd` | Tween-based two-door animation | Keep the public `set_both_open(is_open, animate)` entry point, or update the caller and tests together. |
| `.github/workflows/tests/godot/imported_wardrobe_curtains_smoke.gd` | Mixed wardrobe/curtain/computer smoke test | Wardrobe asset assertions are guarded by `ResourceLoader.exists(WARDROBE_MODEL_PATH)`; they should be re-enabled and updated for the new model. Do not delete the curtain or computer checks in this file. |
| `.github/workflows/assets/furniture/README.md` | Asset inventory and integration notes | Update after the new GLB is integrated. |
| `.github/workflows/Audio/NULL_ROOM_Audio/kuzu420-opening-closing-wardrobe-v1-402296.mp3` | Existing wardrobe open/close sound | Retained; not part of the model and should not be deleted. |

Removed asset:
- `.github/workflows/assets/furniture/Operable_Double_Door_Wardrobe.glb`

## Required scene integration contract

Preferred replacement path:
`res://assets/furniture/Operable_Double_Door_Wardrobe.glb`

The current adapter expects this hierarchy (or the adapter must be updated to match the new names):

```text
GLB root (Node3D)
├── Wardrobe_Body
│   └── one complete carcass MeshInstance3D
├── Door_Left_Pivot
│   └── Door_Left_Mesh
└── Door_Right_Pivot
    └── Door_Right_Mesh
```

Model authoring requirements:
- Export real separate meshes for the fixed carcass and both door leaves.
- Door leaves must be separate, non-overlapping pieces; do not bake the open/close animation into the mesh.
- Keep the model upright, with its base at local Y=0.
- Keep both doors closed and aligned flush with the carcass in the exported rest pose.
- Use consistent units and apply transforms before export.
- The current adapter derives hinge edges from the door mesh bounds; pivots may be authored at the origin, but the leaf geometry must be on the correct side of the carcass.
- Keep the left door on the negative-X side and the right door on the positive-X side if retaining the current adapter's assumptions.
- Provide a clean front-facing surface, a closed center seam, and no gaps between carcass sections.
- Avoid oversized decorative trim that changes the measured bounds or intersects the door swing.
- Include UVs and packed PBR textures; target a mobile-friendly GLB below 25 MB.

## Runtime behavior that must remain intact

- Preserve `BedroomFurniture/Wardrobe` as the physics body.
- Preserve the fitted permanent carcass collision and `wardrobe_interaction` ray-pick area/group.
- Keep independent left/right door pivots and moving door collision shapes.
- Keep the doors node-driven (the old importer explicitly disables `AnimatableBody3D.sync_to_physics` after world-space fitting).
- Preserve the existing open/close interaction and sound.
- The new GLB should replace visuals only; do not remove the room's interaction logic or collision.

## Code areas

In `.github/workflows/main_world.gd`, search for:
- `WARDROBE_MODEL_PATH` and `WARDROBE_MODEL_SCALE`
- `_setup_native_wardrobe_model`
- `_fit_wardrobe_doors_to_carcass`
- `_replace_native_wardrobe_hinge`
- `_close_wardrobe_body_center_join` (old-model-specific correction; likely obsolete for a clean replacement)
- `_setup_imported_wardrobe_visual`
- `_activate_animated_wardrobe_fallback`
- `_set_wardrobe_visual_state`

The old GLB-specific mesh bounds, fixed center-gap correction and node names are not universal requirements. Re-measure the new model instead of copying old numeric offsets blindly.

## Validation

After the replacement is integrated:
1. Confirm the GLB imports and all three visual parts are visible.
2. Confirm the cabinet rests on the floor and the doors align with the carcass while closed.
3. Confirm each door opens independently/in opposite directions without clipping.
4. Confirm door collision follows the moving leaves and the carcass remains solid.
5. Confirm the interaction prompt/ray-pick still targets the wardrobe.
6. Update the conditional wardrobe section in `imported_wardrobe_curtains_smoke.gd` with new geometry and animation expectations.
7. Run the Godot import/smoke tests, then the full browser regression before deployment.

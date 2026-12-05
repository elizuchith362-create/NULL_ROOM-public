# Optimized bedroom bed

Runtime path: `res://assets/bed/optimized_bed.glb`

Replace the original purple-textile version with the warm-cream recolor supplied for this integration.

- Geometry: 71,656 vertices / 112,322 triangles (unchanged)
- Bounds: approximately 0.730 x 0.710 x 1.000 source units
- Base-color texture: 2048 x 2048
- Warm linen recolor is restricted to the fabric UV islands; the dark walnut wood texture is retained
- Metallic/roughness and normal texture payloads are copied byte-for-byte from the source GLB

The existing scene loader applies a scale of `Vector3(3.425, 2.0, 3.5)` under the original `BedroomFurniture/Bed` node. The existing StaticBody3D collision and `bed_interaction` Area3D are not replaced.

With the camera pitch set to -3 degrees, the current regression calculation checks the far rear headboard edge (the highest bed point), including the rotated local camera offset. It estimates about 0.139 m of vertical clearance between the crosshair centerline and the headboard top. This is a static geometry calculation, not a live in-game camera capture; real-device framing still needs visual confirmation.

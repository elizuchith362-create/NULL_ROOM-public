# Bedroom bed asset

Active runtime model: `res://assets/bed/20261203170524_b269ac59.glb`

The uploaded model above is the current bed visual. The older `bed.glb` has been retired and removed after checking the active bedroom script and scene: the loader now points to the uploaded filename, while the original `BedroomFurniture/Bed` StaticBody3D, collision shape, and `BedInteraction` Area3D remain in place.

The current runtime scale is `Vector3(3.425, 2.0, 3.5)`. The uploaded GLB has no animation or separate child parts; it is used as a single visual model. Device-side framing and appearance still require visual confirmation in the running game.

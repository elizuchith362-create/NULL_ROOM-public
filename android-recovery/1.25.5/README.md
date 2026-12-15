# NULL ROOM 1.25.5 — partial recovery of D's latest cumulative work

**This directory is incomplete and not a buildable Godot project. Do not replace the active game or web deployment with it.**

Recovered source files in partial-source/assets/ are unmodified originals from D's cumulative hallway/kitchen/bathroom patch. Their Git blob IDs were checked against the original ZIP entries before committing.

## Recovery inputs (not yet uploaded to this repository)

- Base: 你思故我在_1.25.5.zip, containing 你思故我在.apk (versionCode 57).
- Cumulative overlay: NULL_ROOM_1.25.5_走廊与厨卫累计补丁.zip, also embedded in NULL_ROOM_1.25.5_Dev_Handoff.zip under original_patch/.
- Apply the latest cumulative overlay only; do not repeat earlier patches.

SHA-256 of original base ZIP:
`87443319e00828f8537f8d5dfac0343429589d7969c07b78a264d34bf6320272`

SHA-256 of original base APK:
`e7c6f2f1e40cf895f805280ef7f640ee8f78fdd3d7b87c3f60cb47822411a14a`

## Reproduce the verified export tree

Unzip the cumulative overlay into a fresh folder. Run its original verification script:

```sh
python verification/hallway/replay.py --base /path/to/original_1.25.5.zip --stage-out /path/to/new/assets --assets-only
```

Expected: 867 resource files, 865 sparse-pack records, tree SHA-256
`31be51696d9b1af586fd9c35da61f72bad3811ed03852293761b06ccb50ff5bf`.

The recovery session successfully reproduced that exact fingerprint. This is a byte-level verification, not a Godot runtime, Android installation, or editor import test. The resulting tree contains exported resources including project.binary, .gdc, .ctex and .scn files, not the missing original editor project. Keep .godot/imported/ intact. Use the original editor project if available, or explicitly reconstruct an editor-compatible project before exporting.

## Outstanding work

1. Upload the base APK and latest full cumulative overlay as release assets.
2. Transfer the entire recovered export tree or true editor source to the repository, retaining asset credits.
3. Build and sign a new APK containing the latest updates and test on Android. Do not relabel the original base APK as the updated version.

Existing main-branch game and deployment files have not been replaced by this partial recovery.

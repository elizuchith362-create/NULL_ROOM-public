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

## Recovery checkpoint — 2026-12-16

All nine original text files for the new hallway subsystem are now present in `partial-source/assets/`: six scenes, two shaders, and the runtime script. The source files' Git blob hashes were compared with the original D patch. The binary meshes, materials, other scripts and dependencies are not all present, so this directory is still not a complete project.

The recovered export tree has been repackaged into a locally generated test APK (not uploaded to GitHub):
- Filename: NULL_ROOM_1.25.5_D_recovery_test.apk
- Size: 386369633 bytes
- SHA-256: 333f4e5d20e88bc721ba32f8b3411164c1063c90102c906dcd64420b56e57157
- 867 game asset entries matched the validated export tree byte-for-byte; 97 other original application entries matched the base APK. ZIP CRC and stored entry alignment checks passed.
- Re-signed using a new test certificate (APK Signature Scheme v2); signature and content digest independently checked in Python. No official apksigner verification or Android installation/run test performed. This is not an official Godot Android export and the new signing identity cannot update the original installation. Back up saves before considering uninstalling any existing APK.
- The original signing key was unavailable and is not included or committed.

A separate local text-source archive, NULL_ROOM_1.25.5_D_editable_source.zip, contains 431 recovered text assets (including 62 GDScript files and six scenes), not a complete Godot editor project. Size: 659308 bytes. SHA-256: 50cb8176e79b337fda9d14142529d7f5d6b3ec74a46252f052d86aa0d203c383.

The complete recovered export archive and new test APK still need binary transfer to GitHub; this checkpoint does not claim those uploads are complete. Existing web deployment files remain unchanged.

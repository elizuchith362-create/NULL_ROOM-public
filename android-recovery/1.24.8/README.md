# DARK RUINS — Android campaign recovery

This directory is the continuation of D's 1.24.8 Android campaign redesign. It
is intentionally separate from the older 3D/Web project already in main. Do
**not** copy the overlay into `.github/workflows` or the HTML game.

## Contents and baseline

- `overlay/` — current version of the changed resources, relative to Godot's
  `res://`. Use this directory as one overlay, not the individual old author
  packages in sequence.
- `base_source_reference/` — 65 readable scripts and shaders extracted from
  the exact original 1.24.8 export for maintenance/reference. Some unchanged
  resources in the APK are compiled or imported binaries, so this is **not**
  a complete Godot editor project.
- `evidence/` — D's original author QA scripts, notes and historical logs.
  Historical logs are not a substitute for the latest integrated QA.
- `D_ORIGINAL_RECOVERY_MANIFEST.json` — original recovery-pack hashes before
  further work. Current file hashes are in `CURRENT_OVERLAY_SHA256.txt`.

Required baseline: the owner's original `你思故我在_1.24.8.zip`
containing `你思故我在.apk`. The original released binary is not committed
and must be obtained separately from the owner's saved release.

- ZIP SHA-256: `3762fbd820a45ba7be99c006751ec4ba41b7bd98290260da495f7197200bad3d`
- APK SHA-256: `24b8125e96040b2748e4be3fc27a0d24affff55783bfc6c8e99e98f8d996b64b`

## Reproduce the desktop integration checks

Use Godot 4.7.2 and Python 3.11+. From this directory:

```sh
python3 tools/prepare_base.py /absolute/path/to/你思故我在_1.24.8.zip
bash tools/qa.sh
```

The prepare step verifies the original release and old-file hashes. It
extracts to a fresh ignored `tools/base`. The staging step rebuilds the
Godot sparse resource index and writes an ignored `tools/stage` tree without
overwriting the base. It rejects a stage that does not belong to this tool.

## Build a separate Android test installation

This is a QA build, not an official signed update. Python's `cryptography`
package is required. Extract the APK from the original release ZIP if needed.

```sh
python3 tools/build_test_apk.py /absolute/path/to/你思故我在.apk \
    tools/stage /absolute/path/to/NULL_ROOM_1.24.8_QA.apk \
    --key /private/path/null_room_qa.pem
```

The build uses package ID `com.nullroom.qa48` and a separate QA signing
certificate, so it does not replace the installed original game or share its
saved progress. Keep the generated QA key and adjacent certificate private
for future updates to this QA installation. No signing key belongs in Git.

The script verifies the generated v2 signature, content hashes, ZIP CRCs,
alignment and Godot sparse index; this is not a substitute for actual Android
installation, playability or performance testing. Do not treat desktop
headless QA as a mobile-frame-rate or visual-fit test.

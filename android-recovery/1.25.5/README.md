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

## Transfer checkpoint — 2026-12-16

All three recovery packages have now been staged in the existing Google Drive `NULL_ROOM_SHARED` folder without changing its sharing settings. The test APK is split into eight 50,000,000-byte-or-smaller parts; the recovered export is split into seven. The editable text ZIP and a transfer manifest are separate files. All remote file sizes were read back, and local reassembly reproduced both complete SHA-256 digests.

- Test APK: 386,369,633 bytes, SHA-256 `333f4e5d20e88bc721ba32f8b3411164c1063c90102c906dcd64420b56e57157`.
- Recovered Godot export ZIP: 305,371,757 bytes, SHA-256 `5983e476a0a5d7b74d1310db800d54f4fb5843593e9195078d34d1743dec3876`.
- Editable text ZIP: 659,308 bytes, SHA-256 `50cb8176e79b337fda9d14142529d7f5d6b3ec74a46252f052d86aa0d203c383`; 436 archive entries including credits and integrity files.

The manual [Import D 1.25.5 recovery packages](https://github.com/elizuchith362-create/NULL_ROOM-public/actions/workflows/import-d-recovery-1255.yml) workflow is registered. It downloads only the listed packages, verifies full lengths, SHA-256 and ZIP CRC, imports the text files under `partial-source/` without replacing differing files, and publishes the three packages as a prerelease. Run on main. Drive access from a GitHub-hosted runner has not been verified; if the links cannot be read, the workflow will stop before writing source or publishing a release. It does not deploy the website. The workflow has not run and no APK release is claimed.

For offline recovery, download the named parts to one directory and run:
```sh
python android-recovery/1.25.5/import_from_drive.py --offline --parts /path/to/parts --output /path/to/reassembled
```

A reconstructed `partial-source/assets/project.godot` captures all 13 explicit project settings from `project.binary`. It is not the original editor project. The exported tree has 53 missing text-script paths (52 compiled targets and one text-script alias) and seven scene remaps. The older source tree under `.github/workflows/` contains editor source and may assist reconstruction, but must not be treated as a verified matching version. Keep the current web source intact.

## Blob reuse and editor candidate checkpoint

The recovery directory now contains 54 files: 24 GDScript scripts, 18 shaders/includes, 10 scenes (6 text, 4 exported binary), one material and one reconstructed project.godot. Of these, 53 were matched to the original 1.25.5 export by Git blob hash; the project configuration is reconstructed. 41 files were added by reusing existing verified blobs; older code that did not match was excluded. This is still only a subset of the 867 exported game assets.

The existing manual import workflow now also stages the verified APK and text-source ZIP for a separate read-only recovery job. The job downloads the official GDRE Tools v2.7.4 Linux ZIP (pinned SHA-256), attempts to recover the APK, overlays exact original text assets, and audits required script/scene paths. It preserves a log and audit report, and uploads a candidate artifact only if the structural check passes. It does not publish that candidate as a finished editor project or run game code. GDRE compatibility with the actual APK format and editor import are untested.

Manual launch is still required: open [Import D 1.25.5 recovery packages](https://github.com/elizuchith362-create/NULL_ROOM-public/actions/workflows/import-d-recovery-1255.yml), choose Run workflow, branch main, and Run workflow. The current connector cannot dispatch it. Drive runner access and the workflow itself have not been verified by an actual run. No release has been created as of this checkpoint.

## Successful import — 2026-12-16

[Actions run 49601072406](https://github.com/elizuchith362-create/NULL_ROOM-public/actions/runs/49601072406) completed successfully in both jobs. This checkpoint supersedes the earlier pending status notes.

- All three package SHA-256 checks passed, and the [prerelease](https://github.com/elizuchith362-create/NULL_ROOM-public/releases/tag/1.25.5-d-recovery) contains the verified APK (386,369,633 bytes), recovered export ZIP (305,371,757 bytes), and editable text ZIP (659,308 bytes).
- 436 source archive entries were verified and 387 additional files committed to main at `1c405928b7c1383cbf9d5840821a26536cafb463`. The recovery subtree contains 441 files including 62 GDScript files.
- GDRE recovery succeeded. The structural audit reported 104 exact original text assets restored and zero missing required script/scene paths. This is not a comprehensive dependency check or a successful Godot editor import/runtime test.
- [Reconstructed editor candidate](https://github.com/elizuchith362-create/NULL_ROOM-public/actions/runs/49601072406/artifacts/16910295234): 547,700,207 bytes; artifact ZIP SHA-256 `55da2d4e99ee4134a1cc00270985076ba0b9467c443a345de09e0006e19bdfd8`. [Recovery report](https://github.com/elizuchith362-create/NULL_ROOM-public/actions/runs/49601072406/artifacts/16909845696). Both expire 2026-12-29 17:23 UTC. Download or archive before expiration.
- The reconstructed editor candidate is not yet committed in full to main or permanently attached to the release. Android installation and gameplay have not been tested; the APK uses a new test signing identity.

## Permanent archive — 2026-12-16

[Archive run 49604650871](https://github.com/elizuchith362-create/NULL_ROOM-public/actions/runs/49604650871) completed successfully. The [release](https://github.com/elizuchith362-create/NULL_ROOM-public/releases/tag/1.25.5-d-recovery) now contains the permanent 547,700,207-byte reconstructed Godot editor archive and its 9,783-byte report; their published digests match the original Actions artifacts. The full staged editor project is under `android-recovery/1.25.5/editor-project/` on main at commit `bcc8dead7de6d1d90591c99b07881e6a31e4bbcd`: 1,474 files, 116 GDScript files, 615,124,583 bytes. All staged file hashes matched the archive. Two disposable cache files were omitted. The original web project was not overwritten.

For Codex development, use this editor-project directory as the Godot project root, not partial-source or the older web project. Preserve imported assets and do not assume reconstructed scripts are byte-identical to the original pre-export source. The manual [Godot validation workflow](https://github.com/elizuchith362-create/NULL_ROOM-public/actions/workflows/validate-d-editor-1255.yml) uses official Godot 4.7.2, a read-only checkout, editor import and a bounded headless title-scene launch, retaining logs. It has not yet run. Android install, gameplay and rendering are still untested.

## Verified editor import and title lifecycle — 2026-12-16 (current status)

[Validation run 49608078663](https://github.com/elizuchith362-create/NULL_ROOM-public/actions/runs/49608078663), using commit `0796a2ec1d66b95f1a5b3dabb3f825f2df520273`, passed with official Godot 4.7.2. Editor import and headless title lifecycle both returned exit code 0 with zero classified errors. The test confirmed four menu buttons after 180 frames and normal scene unloading. The earlier forced-exit test reported residual resources; this normal-lifecycle test did not. No gameplay code was modified to obtain the passing result. This is not proof that every gameplay scene or every exit path is leak-free. [Validation report](https://github.com/elizuchith362-create/NULL_ROOM-public/actions/runs/49608078663/artifacts/16912871622).

### Codex handoff

- Work only in public repository main, with `android-recovery/1.25.5/editor-project/` as the Godot project root.
- Treat the permanent release archive as the recovery baseline; never substitute the older website project or partial-source directory for the full editor project.
- Use Godot 4.7.2. Preserve recovered imported resources, and inspect reconstructed scripts before changing them.
- The next engineering task is to test the transition from title to bedroom, then save/load, corridor doors, kitchen/bathroom interactions, and DARK RUINS gameplay. Record actual failures before changing behavior; preserve D's newest content.
- Android installation, visual rendering, full gameplay, and native APK export remain unverified. The recovery APK has a different signing identity from the original. Do not uninstall an existing installation without safeguarding its saves.
- Do not deploy this native recovery project over the current website or create unnecessary branches. Keep new build products separate from the preserved baseline.

The original upload and permanent recovery tasks are complete. No additional workflow dispatch is required for handoff.

## Extended validation and native export preparation

The Android Recovery Debug preset targets arm64 and deliberately uses the separate application ID `com.nullroom.recoverytest`. This is a reconstructed development preset, not the original signing identity or export configuration. CI generates an ephemeral debug signing key, so future builds may not update even this test package without reinstalling. Never replace the original installed game or delete its saves. No keys are committed.

[Validate D rooms and native Android export](https://github.com/elizuchith362-create/NULL_ROOM-public/actions/workflows/validate-d-room-android-1255.yml) is a manual, read-only workflow. It exercises the real Continue transition with isolated user data, checks three door controllers (synthetic positions, not full collision traversal or reticle input), reads stored door states and verifies restoration after reloading. The independent export step uses official Godot 4.7.2 and pinned templates, JDK 17, and verifies the resulting APK's signature and distinct package ID. The APK is uploaded only if export and verification succeed; logs are retained on failure. Neither the new test nor the new export configuration has been executed yet. No original gameplay scene or script was modified for this preparation. The previously identified static kitchen/bathroom fixtures and visual/performance issues remain open.

## Native Android export and six chapter validation — 2026-12-16 (current status)

Both [native export run 49709103185](https://github.com/elizuchith362-create/NULL_ROOM-public/actions/runs/49709103185) and its automatically triggered [six chapter run 49709398546](https://github.com/elizuchith362-create/NULL_ROOM-public/actions/runs/49709398546) succeeded using `393e4bd0706695a24efcb37d535e3c810e473cb4`.

- Real Continue transition, room installation, opening/closing all three doors at synthetic safe positions, and persistence across room reload passed.
- Official Godot 4.7.2 native arm64 debug export succeeded. The narrowly scoped binary XML workaround converted the two Vulkan declarations' string-typed required/version values to boolean/integer types without changing their values. The output was realigned, re-signed and verified with apksigner (v2/v3), aapt and aapt2.
- [Native APK artifact ZIP](https://github.com/elizuchith362-create/NULL_ROOM-public/actions/runs/49709103185/artifacts/16958477639): 325,316,500 bytes, ZIP SHA-256 `1442e41935d56a72cf9a08076bebe12a021f555cf51c0f06121e5a4c6a2e552a`. Contains the APK and SHA256SUMS.txt. Expires 2026-12-30 03:21:53 UTC. It is separate from the permanent baseline release. Application ID `com.nullroom.recoverytest`; ephemeral debug signing key. Existing original installation and saves should remain untouched.
- [Room and Android diagnostics](https://github.com/elizuchith362-create/NULL_ROOM-public/actions/runs/49709103185/artifacts/16957728868). [Six chapter diagnostics](https://github.com/elizuchith362-create/NULL_ROOM-public/actions/runs/49709398546/artifacts/16959271778). All six chapters initialized and ran for 60 process frames each without classified errors. This is not a playthrough.
- Remaining: room lifecycle reports eight leaked ObjectDB instances at exit; investigate with verbose diagnostics rather than suppressing the warning. Physical traversal, raycast interaction, full gameplay, rendered visual quality and Android installation/runtime are not verified. Kitchen/bathroom fixtures remain static. Mobile rendering cost needs actual measurement.
- Temporary scheduled retries were removed after success at `8d7f860b5ab4765c471bf7ccaeac91ff3c5564c7`; manual native export remains available and successful runs still trigger chapter validation. No game scripts or scenes changed during this build-tool repair.

The reconstruction, native build restoration and initialization validation milestones are complete. Next step is manual Android testing of the newly exported APK and targeted fixes based on actual observations.

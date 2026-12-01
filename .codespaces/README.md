# NULL_ROOM Codespaces environment

This repository can create a private GitHub Codespace with Godot 4.7.2, the pinned
fontTools version, and the libraries needed by the headless Godot test suite.

## Create the environment

1. Open https://github.com/codespaces.
2. Create a codespace for this repository and branch:
   fix/door-window-clock-wardrobe-geometry-2026-12-01
3. Select a 2-core machine to conserve included compute usage.
4. Wait for the dev container to finish building and for the post-create bootstrap
   to verify Godot 4.7.2 and the pinned fontTools environment.

The Godot project directory is .github/workflows.

## Run the local test suite

From the repository root, run:

    bash scripts/codespaces-test-bridge.sh all

To run only the wardrobe/window test:

    bash scripts/codespaces-test-bridge.sh smoke imported_wardrobe_curtains_smoke

The runner builds the generated CJK UI font in an isolated worktree, imports the
project, launches the main scene headlessly, and runs the selected Godot smoke tests. It uses the
existing test scripts under .github/workflows/tests/godot.

## Request tests from ChatGPT

The file .codespaces/test-request.json is a small, allowlisted request queue.
A request can only select these actions:

- import
- scene
- all_smoke
- smoke:<test_name>

The runner never executes arbitrary shell commands from this JSON file.

To process a queued request, run:

    bash scripts/codespaces-test-bridge.sh request

The runner fetches the current source branch, checks out the exact requested commit
in a temporary Git worktree, runs the selected tests, then publishes the latest
summary and logs to the separate codespaces-test-results branch.

ChatGPT can read the report directly from that branch. The result branch is kept
separate so logs do not get committed into the game source branch.


## Export an Android Debug APK

The Android toolchain is installed on demand so a normal Godot test session does
not download several gigabytes of mobile build tools. The setup works in the
existing Codespace; it does not require a container rebuild.

1. Pull the latest branch.
2. Run:

       bash scripts/install-android-export-env.sh

   Review and accept the Android SDK license prompts in the terminal. The
   installer adds OpenJDK 17, Android Platform 35, Build Tools 35.0.1,
   Platform-Tools, NDK 28.1.13356709, CMake 3.10.2.4988404, and the matching
   Godot 4.7.2 Android debug template. It verifies the downloaded command-line
   tools and export template with SHA-256 before installing them.
3. Open a new terminal, or run `source ~/.bashrc`.
4. Export and validate the APK:

       bash scripts/export-android-debug.sh

   The result is written to `build/android/NULL_ROOM-debug.apk`. The script
   checks the APK archive, package identifier, and Android signature.
5. Download `build/android/NULL_ROOM-debug.apk` from the Codespaces file
   explorer and install it on the Android phone for real-device testing.

The Android preset is named `Android Debug` and targets ARM64 only. Its current
application identifier is `com.nullroom.game`; treat that as a development
identifier, not a final store identity. The export is a debug-signed APK for
local testing, not a release-signed Play Store package.

The Codespaces test bridge can also run the export as a reportable step. After
installing the Android toolchain, set `.codespaces/test-request.json` to select
`android_export`, then run:

    bash scripts/codespaces-test-bridge.sh request

The APK remains in the Codespace at `build/android/NULL_ROOM-debug.apk`; only
the export log and verification summary are published to the
`codespaces-test-results` branch. The Android SDK and export template are
stored in the Codespace user's home directory, not in Git.

This setup verifies the Android export pipeline. It does not replace physical
phone checks for GPU rendering, touch input, audio, thermals, or frame rate.

## Git authentication and safety

Codespaces normally provides repository-scoped Git HTTPS authentication. The
runner uses git fetch and git push; it does not ask you to paste a personal access
token into a file or terminal command.

The runner only pushes test reports to codespaces-test-results. It does not push
project source changes. If the push fails, the report remains in
build/codespaces-test-results for manual retrieval.

## Included Codespaces quota

GitHub personal Free accounts currently include 120 core-hours and 15 GB-month of
Codespaces storage. A 2-core Codespace consumes 2 core-hours per active hour, so
120 core-hours corresponds to about 60 active hours on that machine. Stopped
Codespaces still occupy storage. These are Codespaces quotas, separate from
GitHub Actions usage. When you are finished, use the Codespaces menu to stop the
environment; delete it when you no longer need its stored workspace.

## Usage control

Stop the Codespace when you are not using it. An active Codespace consumes compute
usage even when Godot is idle. The dev container uses 2 cores and does not install
Web export templates by default; this setup is intended first for headless Godot
tests and source-level runtime checks.

## Share selected Codespaces files with ChatGPT

A separate file bridge publishes only files that you deliberately place in
`build/share-to-chatgpt/`. It writes them to
`.codespaces/shared/latest/` on the `codespaces-test-results` branch, where
ChatGPT can read supported text files through the connected GitHub repository.

1. Pull the latest source branch:

       git pull --ff-only origin fix/door-window-clock-wardrobe-geometry-2026-12-01

2. Copy only the files you want to share into `build/share-to-chatgpt/`.
   Keep the original files in their normal project locations.
3. Review the staging folder to make sure it contains no passwords, tokens,
   private keys, personal data, or unrelated files.
4. Publish the selected files:

       bash scripts/publish-codespaces-files.sh

5. Ask ChatGPT to read the latest files from the NULL_ROOM shared folder.

Safety limits: text files only; 2 MiB per file; 10 MiB total per transfer.
Supported extensions: log, txt, md, json, csv, gd, tscn, tres, cfg, ini, xml,
html, js, css, sh, py, gdshader. Files with sensitive-looking names such as
.env, *secret*, *token*, *password*, *.pem, *.key, and keystores are blocked.
The script replaces the previous `latest` shared folder on the results branch,
but does not modify the game source branch. It uses the existing Codespaces Git
authentication and does not require a personal access token.

This bridge is for selected text artifacts, not direct access to the Codespaces
filesystem. APKs and other binary files are deliberately excluded; download
those from Codespaces and attach them in chat if the app's upload limit allows.

## Android phone command agent (Termux + Shizuku)

This optional agent lets the phone poll a command file on the private
`codespaces-test-results` branch, execute a strict allowlist of Android UI
actions through Shizuku, and publish a text result back to that branch. It does
not provide live video streaming or arbitrary shell execution.

1. In Termux, install the GitHub CLI and JSON parser:

       pkg update
       pkg install gh jq coreutils

2. Authenticate locally on the phone:

       gh auth login

   Choose GitHub.com, HTTPS, and browser/device activation. Complete the
   authorization in the browser. Do not paste the token into ChatGPT or commit
   it to the repository.

3. Put the exported Shizuku `rish` and `rish_shizuku.dex` files in
   `~/.local/bin/`, then run:

       chmod +x ~/.local/bin/rish
       export PATH="$HOME/.local/bin:$PATH"

   Confirm `rish -c 'id'` reports the Android shell identity.

4. Download this repository's `scripts/android-device-agent.sh` to Termux,
   or update your local repository copy, then run:

       bash scripts/android-device-agent.sh

   Keep Shizuku active and Termux running. The agent checks for commands every
   15 seconds by default. Stop it with Ctrl+C.

5. ChatGPT can publish a new JSON command to
   `.codespaces/device-agent/command.json` on the result branch. Each command
   must use a new unique `request_id`. The phone publishes its latest text
   response at `.codespaces/device-agent/results/latest.json`.

Example command document:

    {
      "schema_version": 1,
      "request_id": "phone-check-001",
      "actions": [
        {"type": "launch"},
        {"type": "wait", "seconds": 5},
        {"type": "screenshot"},
        {"type": "logcat"}
      ]
    }

Supported actions: `launch`, `tap`, `swipe`, `back`, `wait`,
`screenshot`, and `logcat`. Coordinates are absolute screen pixels.
Screenshots are saved locally in the phone's Download folder; this first
version does not upload image files. The logcat capture is local to Termux.
Only the compact action summary is returned to GitHub.

Security: the agent validates the JSON schema and action names, limits action
count and wait/swipe durations, and never evaluates command text as shell code.
The GitHub CLI credential remains on the phone. Treat the private repository
and its result branch as trusted; do not use this agent with untrusted command
writers.

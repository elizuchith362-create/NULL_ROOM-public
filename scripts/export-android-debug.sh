#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PROJECT_DIR="$REPO_ROOT/.github/workflows"
ANDROID_SDK_ROOT="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-$HOME/Android/Sdk}}"
ANDROID_SDK_ROOT="$(readlink -f "$ANDROID_SDK_ROOT")"
OUTPUT="${NULL_ROOM_ANDROID_APK:-$REPO_ROOT/build/android/NULL_ROOM-debug.apk}"
GODOT_VERSION="4.7.2"
PACKAGE_ID="com.nullroom.game"
BUILD_TOOLS="$ANDROID_SDK_ROOT/build-tools/35.0.1"

if ! command -v godot >/dev/null 2>&1; then
  echo "Godot is not installed or is not on PATH." >&2
  exit 1
fi
ACTUAL_GODOT_VERSION="$(godot --version)"
if [[ "$ACTUAL_GODOT_VERSION" != "$GODOT_VERSION".* ]]; then
  echo "Expected Godot $GODOT_VERSION, found: $ACTUAL_GODOT_VERSION" >&2
  exit 1
fi
if [[ ! -x "$ANDROID_SDK_ROOT/platform-tools/adb" ]]; then
  echo "Android SDK is missing. Run: bash scripts/install-android-export-env.sh" >&2
  exit 1
fi
if [[ ! -f "$ANDROID_SDK_ROOT/platforms/android-35/android.jar" ]]; then
  echo "Android SDK Platform 35 is not installed." >&2
  exit 1
fi
if [[ ! -d "$ANDROID_SDK_ROOT/ndk/28.1.13356709" ]]; then
  echo "Android NDK 28.1.13356709 is not installed." >&2
  exit 1
fi
if [[ ! -x "$BUILD_TOOLS/apksigner" || ! -x "$BUILD_TOOLS/aapt2" ]]; then
  echo "Android Build Tools 35.0.1 are incomplete (apksigner/aapt2 missing)." >&2
  exit 1
fi
if [[ ! -f "$HOME/.local/share/godot/export_templates/${GODOT_VERSION}.stable/android_debug.apk" ]]; then
  echo "Godot's Android debug export template is missing. Run the installer script first." >&2
  exit 1
fi
if [[ ! -f "$PROJECT_DIR/export_presets.cfg" ]] || ! grep -Fq 'name="Android Debug"' "$PROJECT_DIR/export_presets.cfg"; then
  echo "The Android Debug export preset is missing from export_presets.cfg." >&2
  exit 1
fi
if ! command -v javac >/dev/null 2>&1; then
  echo "OpenJDK 17 javac is not on PATH. Run scripts/install-android-export-env.sh." >&2
  exit 1
fi
JAVAC_PATH="$(readlink -f "$(command -v javac)")"
JAVA_HOME="$(dirname "$(dirname "$JAVAC_PATH")")"
if [[ ! -x "$JAVA_HOME/bin/java" ]]; then
  echo "Could not resolve a valid Java SDK from javac: $JAVAC_PATH" >&2
  exit 1
fi
if [[ "$("$JAVA_HOME/bin/java" -version 2>&1 | head -n 1)" != *'17.'* ]]; then
  echo "Expected Java 17, found: $("$JAVA_HOME/bin/java" -version 2>&1 | head -n 1)" >&2
  exit 1
fi
export JAVA_HOME ANDROID_SDK_ROOT
export ANDROID_HOME="$ANDROID_SDK_ROOT"
export PATH="$JAVA_HOME/bin:$ANDROID_SDK_ROOT/cmdline-tools/latest/bin:$ANDROID_SDK_ROOT/platform-tools:$PATH"

# Godot 4.7 uses editor_settings-4.7.tres. The installer must not write to
# the legacy editor_settings-4.tres file used by older Godot 4 releases.
EDITOR_SETTINGS="${XDG_CONFIG_HOME:-$HOME/.config}/godot/editor_settings-4.7.tres"
mkdir -p "$(dirname "$EDITOR_SETTINGS")"
python3 - "$EDITOR_SETTINGS" "$ANDROID_SDK_ROOT" "$JAVA_HOME" <<'PY'
import json
import sys
from pathlib import Path

settings_path = Path(sys.argv[1])
values = {
    "export/android/android_sdk_path": sys.argv[2],
    "export/android/java_sdk_path": sys.argv[3],
}
if settings_path.exists():
    lines = settings_path.read_text(encoding="utf-8").splitlines()
else:
    lines = ['[gd_resource type="EditorSettings" format=3]', '', '[resource]']

try:
    resource_index = lines.index("[resource]")
except ValueError:
    lines.extend(["", "[resource]"])
    resource_index = len(lines) - 1

for key, value in values.items():
    replacement = f"{key} = {json.dumps(value)}"
    for index, line in enumerate(lines):
        if line.startswith(key + " ="):
            lines[index] = replacement
            break
    else:
        lines.insert(resource_index + 1, replacement)
        resource_index += 1

settings_path.write_text("\n".join(lines) + "\n", encoding="utf-8")
PY

if ! grep -Fq "export/android/java_sdk_path = \"$JAVA_HOME\"" "$EDITOR_SETTINGS"; then
  echo "Godot 4.7 Java SDK setting was not written correctly." >&2
  exit 1
fi
if ! grep -Fq "export/android/android_sdk_path = \"$ANDROID_SDK_ROOT\"" "$EDITOR_SETTINGS"; then
  echo "Godot 4.7 Android SDK setting was not written correctly." >&2
  exit 1
fi

echo "Java SDK: $JAVA_HOME"
echo "Android SDK: $ANDROID_SDK_ROOT"
echo "Godot 4.7 EditorSettings: $EDITOR_SETTINGS"

# Start adb explicitly to avoid a first-use daemon connection warning.
"$ANDROID_SDK_ROOT/platform-tools/adb" start-server

mkdir -p "$(dirname "$OUTPUT")"
FONT_PYTHON="/opt/null-room-font-tools/bin/python"
if [[ -x "$FONT_PYTHON" ]]; then
  "$FONT_PYTHON" "$REPO_ROOT/scripts/build_cjk_font.py"
else
  python3 "$REPO_ROOT/scripts/build_cjk_font.py"
fi

echo "==> Importing the Godot project"
godot --headless --path "$PROJECT_DIR" --editor --import

echo "==> Exporting Android Debug APK (ARM64)"
godot --headless --path "$PROJECT_DIR" --export-debug "Android Debug" "$OUTPUT"

if [[ ! -s "$OUTPUT" ]]; then
  echo "Godot did not create a non-empty APK at: $OUTPUT" >&2
  exit 1
fi
unzip -tq "$OUTPUT"
# Use AAPT2's package-name command. The legacy aapt dump parser can
# reject modern typed AndroidManifest.xml attributes emitted by Godot.
APK_PACKAGE="$("$BUILD_TOOLS/aapt2" dump packagename "$OUTPUT" | tr -d '\r\n')"
if [[ "$APK_PACKAGE" != "$PACKAGE_ID" ]]; then
  echo "APK package identifier mismatch: expected $PACKAGE_ID, found $APK_PACKAGE." >&2
  exit 1
fi
"$BUILD_TOOLS/apksigner" verify --verbose "$OUTPUT"

echo
echo "Android Debug APK export and structural validation passed."
echo "APK: $OUTPUT"
echo "Size: $(du -h "$OUTPUT" | cut -f1)"
echo "SHA-256: $(sha256sum "$OUTPUT" | cut -d ' ' -f1)"
echo "Package: $APK_PACKAGE"

#!/usr/bin/env bash
set -euo pipefail

GODOT_VERSION="4.7.2"
ANDROID_SDK_ROOT="${ANDROID_SDK_ROOT:-$HOME/Android/Sdk}"
CMDLINE_TOOLS_VERSION="15859902"
CMDLINE_TOOLS_URL="https://dl.google.com/android/repository/commandlinetools-linux-${CMDLINE_TOOLS_VERSION}_latest.zip"
CMDLINE_TOOLS_SHA256="4e4c464f145a7512b57d088ac6c278c03c9eea610886b35a5e0804e74eedf583"
DEBUG_TEMPLATE_URL="https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_android_debug.perfetto.apk"
DEBUG_TEMPLATE_SHA256="7e480a90a763bbef7af2d9cc2873b094cc278d1ed26c13c0d2e72a36e4c815d0"
TEMPLATE_DIR="$HOME/.local/share/godot/export_templates/${GODOT_VERSION}.stable"
EDITOR_SETTINGS="${XDG_CONFIG_HOME:-$HOME/.config}/godot/editor_settings-4.7.tres"

if [[ "$EUID" -eq 0 ]]; then
  SUDO=()
elif command -v sudo >/dev/null 2>&1; then
  SUDO=(sudo)
else
  echo "sudo is required to install OpenJDK 17." >&2
  exit 1
fi

echo "==> Installing OpenJDK 17 and download tools"
"${SUDO[@]}" apt-get update
"${SUDO[@]}" apt-get install -y --no-install-recommends openjdk-17-jdk-headless curl unzip ca-certificates

JAVAC_PATH="$(readlink -f "$(command -v javac)")"
JAVA_HOME="$(dirname "$(dirname "$JAVAC_PATH")")"
export JAVA_HOME
export ANDROID_SDK_ROOT
export ANDROID_HOME="$ANDROID_SDK_ROOT"
mkdir -p "$ANDROID_SDK_ROOT"

SDKMANAGER="$ANDROID_SDK_ROOT/cmdline-tools/latest/bin/sdkmanager"
if [[ ! -x "$SDKMANAGER" ]]; then
  echo "==> Downloading Android command-line tools"
  TMP_DIR="$(mktemp -d)"
  trap 'rm -rf "$TMP_DIR"' EXIT
  curl -fL --retry 3 --retry-delay 3 "$CMDLINE_TOOLS_URL" -o "$TMP_DIR/commandlinetools.zip"
  echo "$CMDLINE_TOOLS_SHA256  $TMP_DIR/commandlinetools.zip" | sha256sum --check -
  mkdir -p "$TMP_DIR/unpacked" "$ANDROID_SDK_ROOT/cmdline-tools"
  unzip -q "$TMP_DIR/commandlinetools.zip" -d "$TMP_DIR/unpacked"
  test -x "$TMP_DIR/unpacked/cmdline-tools/bin/sdkmanager"
  rm -rf "$ANDROID_SDK_ROOT/cmdline-tools/latest"
  mkdir -p "$ANDROID_SDK_ROOT/cmdline-tools/latest"
  cp -a "$TMP_DIR/unpacked/cmdline-tools/." "$ANDROID_SDK_ROOT/cmdline-tools/latest/"
  rm -rf "$TMP_DIR"
  trap - EXIT
fi

echo
echo "==> Android SDK license review"
echo "Review the license text and type y when you agree to each Android SDK license."
"$SDKMANAGER" --sdk_root="$ANDROID_SDK_ROOT" --licenses

echo
echo "==> Installing the Godot 4.7.2 Android SDK components"
"$SDKMANAGER" --sdk_root="$ANDROID_SDK_ROOT" --install \
  "platform-tools" \
  "build-tools;35.0.1" \
  "platforms;android-35" \
  "cmake;3.10.2.4988404" \
  "ndk;28.1.13356709"

echo
echo "==> Installing the matching Godot 4.7.2 Android debug export template"
mkdir -p "$TEMPLATE_DIR"
if [[ ! -f "$TEMPLATE_DIR/android_debug.apk" ]] || [[ "$(sha256sum "$TEMPLATE_DIR/android_debug.apk" | cut -d ' ' -f1)" != "$DEBUG_TEMPLATE_SHA256" ]]; then
  TMP_TEMPLATE="$(mktemp)"
  trap 'rm -f "$TMP_TEMPLATE"' EXIT
  curl -fL --retry 3 --retry-delay 3 "$DEBUG_TEMPLATE_URL" -o "$TMP_TEMPLATE"
  echo "$DEBUG_TEMPLATE_SHA256  $TMP_TEMPLATE" | sha256sum --check -
  install -m 0644 "$TMP_TEMPLATE" "$TEMPLATE_DIR/android_debug.apk"
  rm -f "$TMP_TEMPLATE"
  trap - EXIT
else
  echo "Matching Godot Android debug template already installed; reusing it."
fi
printf '%s\n' "${GODOT_VERSION}.stable" > "$TEMPLATE_DIR/version.txt"

echo
echo "==> Configuring Godot's per-user Android SDK paths"
mkdir -p "$(dirname "$EDITOR_SETTINGS")"
python3 - "$EDITOR_SETTINGS" "$ANDROID_SDK_ROOT" "$JAVA_HOME" <<'PY'
import json
import sys
from pathlib import Path

settings_path = Path(sys.argv[1])
sdk_path = sys.argv[2]
java_path = sys.argv[3]
if settings_path.exists():
    lines = settings_path.read_text(encoding="utf-8").splitlines()
else:
    lines = ['[gd_resource type="EditorSettings" format=3]', '', '[resource]']

values = {
    "export/android/android_sdk_path": sdk_path,
    "export/android/java_sdk_path": java_path,
}
for key, value in values.items():
    replacement = f"{key} = {json.dumps(value)}"
    for index, line in enumerate(lines):
        if line.startswith(key + " ="):
            lines[index] = replacement
            break
    else:
        try:
            resource_index = lines.index("[resource]")
        except ValueError:
            lines.extend(["", "[resource]"])
            resource_index = len(lines) - 1
        lines.insert(resource_index + 1, replacement)

settings_path.write_text("\n".join(lines) + "\n", encoding="utf-8")
PY

BASHRC="$HOME/.bashrc"
MARKER="# NULL_ROOM Android export environment"
if [[ ! -f "$BASHRC" ]] || ! grep -Fq "$MARKER" "$BASHRC"; then
  cat >> "$BASHRC" <<EOF

$MARKER
export JAVA_HOME="$JAVA_HOME"
export ANDROID_SDK_ROOT="$ANDROID_SDK_ROOT"
export ANDROID_HOME="$ANDROID_SDK_ROOT"
export PATH="$ANDROID_SDK_ROOT/cmdline-tools/latest/bin:$ANDROID_SDK_ROOT/platform-tools:\$PATH"
EOF
fi

echo
echo "Android export environment is installed."
echo "Java: $(java -version 2>&1 | head -n 1)"
echo "SDK: $ANDROID_SDK_ROOT"
echo "Godot template: $TEMPLATE_DIR/android_debug.apk"
echo "Open a new terminal or run: source ~/.bashrc"
echo "Next: bash scripts/export-android-debug.sh"

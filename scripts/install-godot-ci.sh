#!/usr/bin/env bash
set -euo pipefail

sudo apt-get update
sudo apt-get install -y unzip libfontconfig1 libx11-6 libxcursor1 libxinerama1 libxrandr2 libxi6 libgl1 libpulse0 libudev1 libwayland-client0 libxkbcommon0 libdbus-1-3
sudo apt-get install -y libasound2 || sudo apt-get install -y libasound2t64
curl -fL --retry 3 --retry-delay 5 "https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_linux.x86_64.zip" -o /tmp/godot-editor.zip
mkdir -p /tmp/godot-editor
unzip -q /tmp/godot-editor.zip -d /tmp/godot-editor
sudo install -m 0755 /tmp/godot-editor/Godot_v4.7.2-stable_linux.x86_64 /usr/local/bin/godot
godot --version

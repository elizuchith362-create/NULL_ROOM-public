#!/usr/bin/env bash
set -euo pipefail
curl -fL --retry 3 --retry-delay 5 "https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_linux.x86_64.zip" -o /tmp/godot-editor.zip
curl -fL --retry 3 --retry-delay 5 "https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_export_templates.tpz" -o /tmp/godot-templates.tpz
mkdir -p /tmp/godot-editor /tmp/godot-templates "$HOME/.local/share/godot/export_templates/4.7.2.stable"
unzip -q /tmp/godot-editor.zip -d /tmp/godot-editor
sudo install -m 0755 /tmp/godot-editor/Godot_v4.7.2-stable_linux.x86_64 /usr/local/bin/godot
unzip -q /tmp/godot-templates.tpz -d /tmp/godot-templates
test -d /tmp/godot-templates/templates
cp -a /tmp/godot-templates/templates/. "$HOME/.local/share/godot/export_templates/4.7.2.stable/"
godot --version

#!/bin/bash
set -eu
L3="$(cd "$(dirname "$0")"/.. && pwd)"
SCENE="$(realpath "$1")"; T="$(realpath "$2")"; shift 2
export XDG_DATA_HOME="$L3/tmp/data" XDG_CONFIG_HOME="$L3/tmp/config" XDG_CACHE_HOME="$L3/tmp/cache"
mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
cd "$SCENE"
exec timeout 120 /opt/godot/4.7.2/Godot_v4.7.2-stable_linux.x86_64 --headless --fixed-fps 60 --path "$SCENE" --main-pack "$SCENE/assets.sparsepck" --script "$T" -- "$@"

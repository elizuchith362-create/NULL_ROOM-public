#!/usr/bin/env bash
set -euo pipefail
L3="$(cd "$(dirname "$0")"/.. && pwd)"
SCENE="$(realpath "$1")"; T="$L3/qa/capture.gd"; OUT="$L3/render/$2"; shift 2
exec 9>>"$L3/../render.lock"; flock -x 9
export XDG_DATA_HOME="$L3/tmp/data" XDG_CONFIG_HOME="$L3/tmp/config" XDG_CACHE_HOME="$L3/tmp/cache"
mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME" "$OUT"
D="$(realpath "$L3/../../prologue_release")"
X="$(realpath "$L3/../../grip_release/tooling/xvfb/usr/bin/Xvfb")"
export DISPLAY=127.0.0.1:203 LIBGL_ALWAYS_SOFTWARE=1
export LD_LIBRARY_PATH="$D/vk/usr/lib/x86_64-linux-gnu:${LD_LIBRARY_PATH-}"
export VK_DRIVER_FILES="$D/vk/usr/share/vulkan/icd.d/lvp_icd.json"
export LP_NUM_THREADS=3
RES="${RES:-1280x576}"
"$X" :203 -screen 0 "${RES}x24" -ac -nolisten local -nolisten unix -listen tcp -noreset > "$OUT/xvfb.log" 2>&1 & xp=$!
trap 'kill "$xp" 2>/dev/null || true' EXIT
sleep .4
cd "$SCENE"
timeout 95 /opt/godot/4.7.2/Godot_v4.7.2-stable_linux.x86_64 --rendering-method mobile --audio-driver Dummy --resolution "$RES" --disable-vsync --fixed-fps 60 --path "$SCENE" --main-pack "$SCENE/assets.sparsepck" --script "$T" -- "$OUT" "$@"

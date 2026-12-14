#!/usr/bin/env bash
set -eu
U="$(cd "$(dirname "$0")/.." && pwd)"; D="$(dirname "$U")"; repo="$(dirname "$D")"
stage="$(realpath "$1")"; out="$U/frames/$2"; coords="$3"; RES="${RES:-960x540}"
q="${CAPTURE:-$D/qa/capture.gd}"
exec 9>>"$D/render.lock"; flock -x 9
mkdir -p "$out" "$U/local/render"
export XDG_DATA_HOME="$U/local/render/data" XDG_CACHE_HOME="$U/local/render/cache" XDG_CONFIG_HOME="$U/local/render/config"
export VK_DRIVER_FILES="$repo/prologue_release/vk/usr/share/vulkan/icd.d/lvp_icd.json"
export LD_LIBRARY_PATH="$repo/prologue_release/vk/usr/lib/x86_64-linux-gnu:${LD_LIBRARY_PATH:-}"
export DISPLAY=127.0.0.1:305 LP_NUM_THREADS=4
export XAUTHORITY="$(mktemp "$U/local/render/xa.XXXXXXXXXX")"
xauth -f "$XAUTHORITY" add "$DISPLAY" . "$(mcookie)"
"$repo/grip_release/tooling/xvfb/usr/bin/Xvfb" :305 -screen 0 "${RES}x24" -auth "$XAUTHORITY" -nolisten local -nolisten unix -listen tcp -noreset >"$out/xvfb.log" 2>&1 &
xv=$!; trap 'kill "$xv" 2>/dev/null || true; rm -f "$XAUTHORITY"' EXIT
sleep .38
cd "$stage"
timeout 95 /opt/godot/4.7.2/Godot_v4.7.2-stable_linux.x86_64 --path "$stage" --main-pack "$stage/assets.sparsepck" --rendering-method mobile --resolution "$RES" --audio-driver Dummy --disable-vsync --fixed-fps 60 --script "$q" -- 5 "$out" "$coords"

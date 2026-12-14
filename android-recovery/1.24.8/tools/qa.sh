#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT="$PWD"; TOOLS="$ROOT/tools"; STAGE="$TOOLS/stage"
mkdir -p "$ROOT/qa_logs"
python3 "$TOOLS/stage.py" "$STAGE" "$ROOT/overlay"
run() {
  local name="$1"; shift
  (cd "$STAGE"; env XDG_DATA_HOME="$ROOT/qa_logs/data-$name" XDG_CONFIG_HOME="$ROOT/qa_logs/config-$name" timeout 120 godot --headless --fixed-fps 60 --path "$STAGE" --main-pack "$STAGE/assets.sparsepck" --script "$@") 2>&1 | tee "$ROOT/qa_logs/$name.log"
}
run parity "$ROOT/evidence/1/qa/parity.gd"
run l2 "$ROOT/evidence/2/qa/play.gd" -- mill 0 -1 walk
run l3 "$ROOT/evidence/3/qa/route.gd" -- -1 -1:-4 -1:4 -1:0:low 1 2 4 5
run l3_story "$ROOT/evidence/3/qa/story.gd"
run l5 "$ROOT/evidence/4/qa/pilot.gd" -- scene
run l1_pilot "$ROOT/evidence/1/qa/l1_pilot.gd"
run l1_mill "$ROOT/evidence/1/qa/l1_mill_contract.gd"
run l4_high "$ROOT/evidence/4/qa/l4_pilot.gd" -- 35 0 quiet
run l4_low "$ROOT/evidence/4/qa/l4_pilot.gd" -- 95 0 quiet low
run l4_press "$ROOT/evidence/4/qa/l4_press.gd"
run l4_contract "$ROOT/evidence/4/qa/l4_contract.gd"
run l6_contract "$ROOT/evidence/6/qa/contract.gd"
run l6_gaps "$ROOT/evidence/6/qa/gaps.gd"
run l6_journey "$ROOT/evidence/6/qa/journey.gd"

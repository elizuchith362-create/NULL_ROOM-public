#!/bin/bash
set -eu
cd "$(dirname "$0")"/..
OUT="$PWD/overlay/minigames/dark_ruins/game"
./qa/check.sh ../base qa/bake.gd "$OUT/map_ash.gd" "$OUT/woodland_3.scn" >docs/bake.log 2>&1
head -20 docs/bake.log
grep -q 'Saved .* OK' docs/bake.log
if grep -qE 'SCRIPT ERROR|ERROR: ' docs/bake.log; then exit 1; fi
python ../stage.py stage overlay
./qa/check.sh stage qa/art_check.gd >docs/art.log 2>&1
head -12 docs/art.log
grep -q 'L3_ART_CHECK_OK' docs/art.log
if grep -qE 'SCRIPT ERROR|ERROR: ' docs/art.log; then exit 1; fi

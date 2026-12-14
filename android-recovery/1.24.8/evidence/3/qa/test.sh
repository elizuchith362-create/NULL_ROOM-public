#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"/..
mkdir -p docs tmp render
./qa/build.sh
./qa/check.sh stage qa/route.gd -1 -1:-4 -1:4 -1:0:low 1 2 4 5 >docs/route.log 2>&1
test "$(grep -c ' won .* pit=0' docs/route.log)" = 8
./qa/check.sh stage qa/story.gd >docs/story.log 2>&1
test "$(grep -c 'pass=true' docs/story.log)" = 7
if grep -Eq 'SCRIPT ERROR|ERROR: ' docs/route.log docs/story.log; then exit 1; fi
tail -10 docs/story.log
if [[ "${1-}" == --render ]]; then
   RES=1280x576 ./qa/render.sh stage final 414:-46 1185:-64 1660 2624:-45 4000:-46 4290:-75 5221 5500:-81 6826:-46 8140:-121 9298:-51 9460:-3 10740:-82 11765:-85 13334 >docs/final.log 2>&1
   test "$(grep -c '^Snap ' docs/final.log)" = 15
   tail -4 docs/final.log
fi
echo L3_ALL_PASS

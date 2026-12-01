#!/usr/bin/env bash
set -uo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO_ROOT"

RESULTS_BRANCH="codespaces-test-results"
FONT_PYTHON="/opt/null-room-font-tools/bin/python"
MODE="request"
if [[ "$#" -gt 0 ]]; then
  MODE="$1"
fi

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "This command must run inside the NULL_ROOM Git repository." >&2
  exit 1
fi
if ! command -v godot >/dev/null 2>&1; then
  echo "Godot is not installed. Create the Codespace from .devcontainer first." >&2
  exit 1
fi
if [[ ! -x "$FONT_PYTHON" ]]; then
  echo "Pinned fontTools environment is missing. Rebuild the Codespace container." >&2
  exit 1
fi

SOURCE_BRANCH="$(git branch --show-current)"
if [[ -z "$SOURCE_BRANCH" ]]; then
  echo "The working copy is in detached-HEAD state. Check out the project branch first." >&2
  exit 1
fi

TMP_DIR="$(mktemp -d /tmp/nullroom-codespaces.XXXXXX)"
SOURCE_WORKTREE=""
RESULTS_WORKTREE=""
TEMP_BRANCH=""
cleanup() {
  if [[ -n "$SOURCE_WORKTREE" ]]; then
    git -C "$REPO_ROOT" worktree remove --force "$SOURCE_WORKTREE" >/dev/null 2>&1 || true
  fi
  if [[ -n "$RESULTS_WORKTREE" ]]; then
    git -C "$REPO_ROOT" worktree remove --force "$RESULTS_WORKTREE" >/dev/null 2>&1 || true
  fi
  if [[ -n "$TEMP_BRANCH" ]]; then
    git -C "$REPO_ROOT" branch -D "$TEMP_BRANCH" >/dev/null 2>&1 || true
  fi
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

ACTION_FILE="$TMP_DIR/actions.txt"
REQUEST_FILE="$TMP_DIR/request.json"
SOURCE_SHA=""

case "$MODE" in
  request)
    if ! git fetch --no-tags origin "+refs/heads/$SOURCE_BRANCH:refs/remotes/origin/$SOURCE_BRANCH"; then
      echo "Could not fetch source branch $SOURCE_BRANCH. Check Codespaces Git access." >&2
      exit 1
    fi
    SOURCE_SHA="$(git rev-parse "refs/remotes/origin/$SOURCE_BRANCH")"
    if ! git show "$SOURCE_SHA:.codespaces/test-request.json" > "$REQUEST_FILE"; then
      echo "No .codespaces/test-request.json exists at the latest remote source commit." >&2
      exit 1
    fi
    python3 - "$REQUEST_FILE" > "$ACTION_FILE" <<'PY'
import json
import re
import sys
from pathlib import Path

request = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
if request.get("schema_version") != 1:
    raise SystemExit("Unsupported test request schema_version")
if request.get("status") != "queued":
    print("No queued Codespaces test request.")
    raise SystemExit(20)

request_id = request.get("request_id")
if not isinstance(request_id, str) or not re.fullmatch(r"[A-Za-z0-9_-]{1,64}", request_id):
    raise SystemExit("Invalid request_id; use 1-64 letters, numbers, underscores, or hyphens")
tests = request.get("tests")
if not isinstance(tests, list) or not tests:
    raise SystemExit("A queued request must contain a non-empty tests array")

actions = []
for item in tests:
    if not isinstance(item, str):
        raise SystemExit("Every test selector must be a string")
    if item == "all":
        actions.extend(["import", "scene", "all_smoke"])
    elif item in {"import", "scene", "all_smoke", "android_export"}:
        actions.append(item)
    elif item.startswith("smoke:"):
        name = item.split(":", 1)[1]
        if not re.fullmatch(r"[A-Za-z0-9_-]{1,100}", name):
            raise SystemExit(f"Invalid smoke test name: {name!r}")
        test_path = Path(".github/workflows/tests/godot") / f"{name}.gd"
        if not test_path.is_file():
            raise SystemExit(f"Unknown smoke test: {name}")
        actions.append(f"smoke:{name}")
    else:
        raise SystemExit(f"Unsupported test selector: {item!r}")

deduplicated = list(dict.fromkeys(actions))
print(request_id)
for action in deduplicated:
    print(action)
PY
    parse_status=$?
    if [[ "$parse_status" -eq 20 ]]; then
      echo "There is no queued test request on $SOURCE_BRANCH."
      exit 0
    fi
    if [[ "$parse_status" -ne 0 ]]; then
      echo "The Codespaces test request is invalid." >&2
      exit 1
    fi
    ;;
  all)
    SOURCE_SHA="$(git rev-parse HEAD)"
    REQUEST_ID="manual-$(date -u +%Y%m%dT%H%M%SZ)-$$"
    printf '%s\n' "$REQUEST_ID" "import" "scene" "all_smoke" > "$ACTION_FILE"
    ;;
  import|scene|all_smoke)
    SOURCE_SHA="$(git rev-parse HEAD)"
    REQUEST_ID="manual-$(date -u +%Y%m%dT%H%M%SZ)-$$"
    printf '%s\n' "$REQUEST_ID" "$MODE" > "$ACTION_FILE"
    ;;
  smoke)
    if [[ "$#" -lt 2 ]]; then
      echo "Usage: bash scripts/codespaces-test-bridge.sh smoke TEST_NAME" >&2
      exit 2
    fi
    TEST_NAME="$2"
    if [[ ! "$TEST_NAME" =~ ^[A-Za-z0-9_-]{1,100}$ ]]; then
      echo "Invalid smoke test name: $TEST_NAME" >&2
      exit 2
    fi
    if [[ ! -f ".github/workflows/tests/godot/$TEST_NAME.gd" ]]; then
      echo "Unknown smoke test: $TEST_NAME" >&2
      exit 2
    fi
    SOURCE_SHA="$(git rev-parse HEAD)"
    REQUEST_ID="manual-$(date -u +%Y%m%dT%H%M%SZ)-$$"
    printf '%s\n' "$REQUEST_ID" "smoke:$TEST_NAME" > "$ACTION_FILE"
    ;;
  *)
    echo "Usage: bash scripts/codespaces-test-bridge.sh [request|all|import|scene|all_smoke|smoke TEST_NAME]" >&2
    exit 2
    ;;
esac

REQUEST_ID="$(head -n 1 "$ACTION_FILE")"
if [[ "$MODE" == "request" ]]; then
  if ! git fetch --no-tags origin "+refs/heads/$RESULTS_BRANCH:refs/remotes/origin/$RESULTS_BRANCH"; then
    echo "Cannot read the result branch $RESULTS_BRANCH. Ask the repository maintainer to create it." >&2
    exit 1
  fi
  PREVIOUS_REQUEST_ID=""
  if git cat-file -e "refs/remotes/origin/$RESULTS_BRANCH:.codespaces/results/latest/metadata.json" 2>/dev/null; then
    PREVIOUS_REQUEST_ID="$(git show "refs/remotes/origin/$RESULTS_BRANCH:.codespaces/results/latest/metadata.json" | python3 -c 'import json,sys; print(json.load(sys.stdin).get("request_id", ""))')"
  fi
  if [[ "$PREVIOUS_REQUEST_ID" == "$REQUEST_ID" ]]; then
    echo "Request $REQUEST_ID has already been processed; refusing to run it twice."
    exit 0
  fi
fi

SOURCE_WORKTREE="$TMP_DIR/source"
if ! git worktree add --detach "$SOURCE_WORKTREE" "$SOURCE_SHA"; then
  echo "Could not create an isolated worktree for source commit $SOURCE_SHA." >&2
  exit 1
fi

RUN_STARTED="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
GODOT_VERSION="$(godot --version)"
OUT_DIR="$REPO_ROOT/build/codespaces-test-results/$REQUEST_ID"
LOG_DIR="$OUT_DIR/logs"
STEP_STATUS_FILE="$OUT_DIR/steps.tsv"
mkdir -p "$LOG_DIR"
: > "$STEP_STATUS_FILE"

run_step() {
  step_name="$1"
  shift
  echo
  echo "===== $step_name ====="
  echo "Running in isolated source worktree: $SOURCE_SHA"
  (cd "$SOURCE_WORKTREE" && "$@") 2>&1 | tee "$LOG_DIR/$step_name.log"
  step_status=$?
  printf '%s\t%s\n' "$step_name" "$step_status" >> "$STEP_STATUS_FILE"
  if [[ "$step_status" -eq 0 ]]; then
    echo "PASS: $step_name"
  else
    echo "FAIL: $step_name (exit $step_status)"
  fi
}

echo "NULL_ROOM Codespaces Test Bridge"
echo "Source branch: $SOURCE_BRANCH"
echo "Source commit: $SOURCE_SHA"
echo "Request ID: $REQUEST_ID"
echo "Godot: $GODOT_VERSION"

# The generated CJK font is intentionally not committed. Rebuild it in this
# isolated worktree before importing so the project matches the existing CI path.
run_step font-build "$FONT_PYTHON" scripts/build_cjk_font.py
run_step godot-import godot --headless --path .github/workflows --editor --import

while IFS= read -r action; do
  [[ -n "$action" ]] || continue
  case "$action" in
    import)
      # Import is performed unconditionally above.
      ;;
    scene)
      run_step main-scene godot --headless --audio-driver Dummy --path .github/workflows --quit-after 2
      ;;
    all_smoke)
      while IFS= read -r test_file; do
        [[ -n "$test_file" ]] || continue
        test_name="$(basename "$test_file" .gd)"
        run_step "$test_name" godot --headless --audio-driver Dummy --path .github/workflows --script "res://tests/godot/$test_name.gd"
      done < <(find "$SOURCE_WORKTREE/.github/workflows/tests/godot" -maxdepth 1 -type f -name '*_smoke.gd' | sort)
      ;;
    smoke:*)
      test_name="$(printf '%s' "$action" | cut -d ':' -f 2-)"
      if [[ ! -f "$SOURCE_WORKTREE/.github/workflows/tests/godot/$test_name.gd" ]]; then
        run_step "invalid-$test_name" false
      else
        run_step "$test_name" godot --headless --audio-driver Dummy --path .github/workflows --script "res://tests/godot/$test_name.gd"
      fi
      ;;
    android_export)
      run_step android-export env NULL_ROOM_ANDROID_APK="$REPO_ROOT/build/android/NULL_ROOM-debug.apk" bash scripts/export-android-debug.sh
      ;;
    *)
      run_step invalid-request-selector false
      ;;
  esac
done < <(tail -n +2 "$ACTION_FILE")

RUN_FINISHED="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
export REQUEST_ID SOURCE_BRANCH SOURCE_SHA GODOT_VERSION RUN_STARTED RUN_FINISHED
python3 - "$STEP_STATUS_FILE" "$OUT_DIR" <<'PY'
import json
import os
import sys
from pathlib import Path

status_file = Path(sys.argv[1])
out_dir = Path(sys.argv[2])
steps = []
for line in status_file.read_text(encoding="utf-8").splitlines():
    if not line.strip():
        continue
    name, code = line.split("\t", 1)
    steps.append({"name": name, "exit_code": int(code), "log": f"logs/{name}.log"})

passed = bool(steps) and all(step["exit_code"] == 0 for step in steps)
metadata = {
    "schema_version": 1,
    "request_id": os.environ["REQUEST_ID"],
    "source_branch": os.environ["SOURCE_BRANCH"],
    "source_commit": os.environ["SOURCE_SHA"],
    "godot_version": os.environ["GODOT_VERSION"],
    "started_at": os.environ["RUN_STARTED"],
    "finished_at": os.environ["RUN_FINISHED"],
    "passed": passed,
    "steps": steps,
}
(out_dir / "metadata.json").write_text(
    json.dumps(metadata, ensure_ascii=False, indent=2) + "\n",
    encoding="utf-8",
)

lines = [
    "# NULL_ROOM Codespaces test report",
    "",
    f"- Result: {'PASS' if passed else 'FAIL'}",
    f"- Request ID: {metadata['request_id']}",
    f"- Source branch: {metadata['source_branch']}",
    f"- Source commit: {metadata['source_commit']}",
    f"- Godot: {metadata['godot_version']}",
    f"- Started: {metadata['started_at']}",
    f"- Finished: {metadata['finished_at']}",
    "",
    "| Step | Exit code | Log |",
    "|---|---:|---|",
]
for step in steps:
    lines.append(f"| {step['name']} | {step['exit_code']} | {step['log']} |")
lines.append("")
(out_dir / "summary.md").write_text("\n".join(lines), encoding="utf-8")
print(f"Recorded {len(steps)} steps; result={'PASS' if passed else 'FAIL'}.")
PY

FAIL_COUNT="$(python3 - "$STEP_STATUS_FILE" <<'PY'
import sys
count = 0
for line in open(sys.argv[1], encoding="utf-8"):
    if line.strip() and int(line.rstrip().split("\t", 1)[1]) != 0:
        count += 1
print(count)
PY
)"

ARCHIVE_DIR="$REPO_ROOT/build/codespaces-test-results"
ARCHIVE_PATH="$ARCHIVE_DIR/$REQUEST_ID.zip"
mkdir -p "$ARCHIVE_DIR"
python3 - "$OUT_DIR" "$ARCHIVE_PATH" <<'PY'
import sys
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile

source = Path(sys.argv[1])
target = Path(sys.argv[2])
with ZipFile(target, "w", ZIP_DEFLATED, compresslevel=6) as archive:
    for path in sorted(source.rglob("*")):
        if path.is_file():
            archive.write(path, path.relative_to(source.parent))
print(f"Local result archive: {target}")
PY

PUBLISH_STATUS=0
if git fetch --no-tags origin "+refs/heads/$RESULTS_BRANCH:refs/remotes/origin/$RESULTS_BRANCH"; then
  TEMP_BRANCH="codespaces-results-$REQUEST_ID-$$"
  RESULTS_WORKTREE="$TMP_DIR/results"
  if git worktree add -b "$TEMP_BRANCH" "$RESULTS_WORKTREE" "refs/remotes/origin/$RESULTS_BRANCH"; then
    rm -rf "$RESULTS_WORKTREE/.codespaces/results/latest"
    mkdir -p "$RESULTS_WORKTREE/.codespaces/results/latest"
    cp -a "$OUT_DIR/." "$RESULTS_WORKTREE/.codespaces/results/latest/"
    git -C "$RESULTS_WORKTREE" config user.name "NULL_ROOM Codespaces Test Bridge"
    git -C "$RESULTS_WORKTREE" config user.email "null-room-codespaces@users.noreply.github.com"
    git -C "$RESULTS_WORKTREE" add -A .codespaces/results/latest
    if git -C "$RESULTS_WORKTREE" commit -m "Record Codespaces test run $REQUEST_ID"; then
      if git -C "$RESULTS_WORKTREE" push origin "HEAD:refs/heads/$RESULTS_BRANCH"; then
        echo
        echo "Published logs to:"
        echo "https://github.com/elizuchith362-create/NULL_ROOM/tree/$RESULTS_BRANCH/.codespaces/results/latest"
      else
        echo "Could not push test results. Check repository write permission in Codespaces." >&2
        PUBLISH_STATUS=1
      fi
    else
      echo "Could not commit test results in the isolated result worktree." >&2
      PUBLISH_STATUS=1
    fi
  else
    echo "Could not create the isolated result worktree." >&2
    PUBLISH_STATUS=1
  fi
else
  echo "Could not fetch the result branch. Test logs remain in $OUT_DIR." >&2
  PUBLISH_STATUS=1
fi

echo
echo "Tests with non-zero exit codes: $FAIL_COUNT"
echo "Local report: $OUT_DIR/summary.md"
echo "Local ZIP: $ARCHIVE_PATH"

if [[ "$PUBLISH_STATUS" -ne 0 ]]; then
  exit 2
fi
if [[ "$FAIL_COUNT" -ne 0 ]]; then
  exit 1
fi
exit 0

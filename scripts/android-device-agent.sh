#!/usr/bin/env bash
# NULL_ROOM Android device agent for Termux + Shizuku.
# Executes a small allowlist of UI actions; never evaluates commands from GitHub.
set -euo pipefail

REPO="elizuchith362-create/NULL_ROOM"
BRANCH="codespaces-test-results"
COMMAND_PATH=".codespaces/device-agent/command.json"
RESULT_PATH=".codespaces/device-agent/results/latest.json"
PACKAGE="com.nullroom.game"
POLL_SECONDS="${NULLROOM_POLL_SECONDS:-15}"
ROOT="${HOME}/.nullroom-device-agent"
mkdir -p "$ROOT"
LAST_ID_FILE="$ROOT/last_request_id"
WORK="$ROOT/work"
mkdir -p "$WORK"

for bin in gh jq base64; do
  command -v "$bin" >/dev/null 2>&1 || { echo "Missing dependency: $bin"; exit 1; }
done
command -v rish >/dev/null 2>&1 || { echo "Shizuku rish not found in PATH."; exit 1; }
gh auth status >/dev/null 2>&1 || { echo "GitHub CLI is not authenticated. Run: gh auth login"; exit 1; }

api_path() {
  printf 'repos/%s/contents/%s' "$REPO" "$1"
}

fetch_command() {
  local encoded
  encoded="$(gh api "$(api_path "$COMMAND_PATH")?ref=$BRANCH" --jq '.content' 2>/dev/null)" || return 1
  printf '%s' "$encoded" | base64 -d > "$WORK/command.json"
  jq -e '.schema_version == 1 and (.request_id|type == "string") and (.actions|type == "array")' "$WORK/command.json" >/dev/null
}

publish_result() {
  local file="$1" sha=""
  local endpoint
  endpoint="$(api_path "$RESULT_PATH")"
  sha="$(gh api "$endpoint?ref=$BRANCH" --jq '.sha' 2>/dev/null || true)"
  local payload
  payload="$(base64 -w 0 "$file")"
  if [[ -n "$sha" ]]; then
    gh api --method PUT "$endpoint" -f message="Record Android device test result" -f branch="$BRANCH" -f sha="$sha" -f content="$payload" >/dev/null
  else
    gh api --method PUT "$endpoint" -f message="Record Android device test result" -f branch="$BRANCH" -f content="$payload" >/dev/null
  fi
}

run_request() {
  local request_id
  request_id="$(jq -r '.request_id' "$WORK/command.json")"
  if [[ "$request_id" == "$(cat "$LAST_ID_FILE" 2>/dev/null || true)" ]]; then
    return 0
  fi

  local started status="PASS" action_count=0
  started="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  : > "$WORK/actions.log"
  local count
  count="$(jq '.actions|length' "$WORK/command.json")"
  if (( count < 1 || count > 30 )); then
    echo "Rejected: actions must contain 1-30 entries." > "$WORK/actions.log"
    status="REJECTED"
  else
    while IFS= read -r action; do
      local type
      type="$(jq -r '.type // ""' <<< "$action")"
      case "$type" in
        launch)
          rish -c "monkey -p $PACKAGE 1" >> "$WORK/actions.log" 2>&1
          ;;
        tap)
          local x y
          x="$(jq -r '.x // -1' <<< "$action")"; y="$(jq -r '.y // -1' <<< "$action")"
          [[ "$x" =~ ^[0-9]{1,4}$ && "$y" =~ ^[0-9]{1,4}$ ]] || { echo "Invalid tap coordinates" >> "$WORK/actions.log"; status="FAIL"; break; }
          rish -c "input tap $x $y" >> "$WORK/actions.log" 2>&1
          ;;
        swipe)
          local x1 y1 x2 y2 ms
          x1="$(jq -r '.x1 // -1' <<< "$action")"; y1="$(jq -r '.y1 // -1' <<< "$action")"
          x2="$(jq -r '.x2 // -1' <<< "$action")"; y2="$(jq -r '.y2 // -1' <<< "$action")"
          ms="$(jq -r '.duration_ms // 400' <<< "$action")"
          for v in "$x1" "$y1" "$x2" "$y2"; do [[ "$v" =~ ^[0-9]{1,4}$ ]] || { echo "Invalid swipe coordinates" >> "$WORK/actions.log"; status="FAIL"; break 2; }; done
          [[ "$ms" =~ ^[0-9]{1,4}$ ]] && (( ms <= 5000 )) || { echo "Invalid swipe duration" >> "$WORK/actions.log"; status="FAIL"; break; }
          rish -c "input swipe $x1 $y1 $x2 $y2 $ms" >> "$WORK/actions.log" 2>&1
          ;;
        back)
          rish -c "input keyevent 4" >> "$WORK/actions.log" 2>&1
          ;;
        wait)
          local seconds
          seconds="$(jq -r '.seconds // 1' <<< "$action")"
          [[ "$seconds" =~ ^[0-9]{1,2}$ ]] && (( seconds <= 30 )) || { echo "Invalid wait duration" >> "$WORK/actions.log"; status="FAIL"; break; }
          sleep "$seconds"
          ;;
        screenshot)
          rish -c "screencap -p /sdcard/Download/nullroom-agent-$request_id.png" >> "$WORK/actions.log" 2>&1
          echo "Screenshot saved on phone: Download/nullroom-agent-$request_id.png" >> "$WORK/actions.log"
          ;;
        logcat)
          rish -c "logcat -d -t 500" > "$WORK/logcat.txt" 2>&1 || true
          echo "Captured latest 500 logcat lines locally in $WORK/logcat.txt" >> "$WORK/actions.log"
          ;;
        *)
          echo "Rejected unsupported action: $type" >> "$WORK/actions.log"
          status="REJECTED"
          break
          ;;
      esac
      action_count=$((action_count + 1))
    done < <(jq -c '.actions[]' "$WORK/command.json")
  fi

  local finished
  finished="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  jq -n --arg id "$request_id" --arg status "$status" --arg started "$started" --arg finished "$finished" --arg log "$(cat "$WORK/actions.log")" --arg device "$(getprop ro.product.model 2>/dev/null || echo Android)" --arg package "$PACKAGE" --argjson actions "$action_count" '{schema_version:1,request_id:$id,status:$status,started_at:$started,finished_at:$finished,device_model:$device,package:$package,actions_executed:$actions,log:$log}' > "$WORK/result.json"
  publish_result "$WORK/result.json"
  printf '%s' "$request_id" > "$LAST_ID_FILE"
  echo "Completed request $request_id: $status"
}

echo "NULL_ROOM Android device agent running."
echo "Repository: $REPO / $BRANCH"
echo "Poll interval: $POLL_SECONDS seconds"
echo "Keep Shizuku running and this Termux session open."
while true; do
  if fetch_command; then
    run_request || echo "Request processing failed; will retry on next poll."
  fi
  sleep "$POLL_SECONDS"
done

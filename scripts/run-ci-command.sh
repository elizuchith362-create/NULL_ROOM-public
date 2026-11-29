#!/usr/bin/env bash
set -uo pipefail

if [ "$#" -lt 2 ]; then
  echo "Usage: $0 <log-file> <command> [args...]" >&2
  exit 2
fi

log_file="$1"
shift
mkdir -p "$(dirname "$log_file")"

printf 'Running:'
printf ' %q' "$@"
printf '\n'

set +e
"$@" 2>&1 | tee "$log_file"
command_status=${PIPESTATUS[0]}
set -e

if [ "$command_status" -ne 0 ]; then
  echo "Command failed with exit code $command_status. Last 120 log lines:"
  tail -n 120 "$log_file" || true
  exit "$command_status"
fi

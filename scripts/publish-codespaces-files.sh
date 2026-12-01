#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO_ROOT"

RESULTS_BRANCH="codespaces-test-results"
SOURCE_DIR="$REPO_ROOT/build/share-to-chatgpt"
MAX_FILE_BYTES=$((2 * 1024 * 1024))
MAX_TOTAL_BYTES=$((10 * 1024 * 1024))
TMP_DIR="$(mktemp -d /tmp/nullroom-share.XXXXXX)"
WORKTREE="$TMP_DIR/results"
TEMP_BRANCH="nullroom-share-$(date -u +%Y%m%dT%H%M%SZ)-$$"

cleanup() {
  if [[ -d "$WORKTREE" ]]; then
    git worktree remove --force "$WORKTREE" >/dev/null 2>&1 || true
  fi
  git branch -D "$TEMP_BRANCH" >/dev/null 2>&1 || true
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "Run this command inside the NULL_ROOM repository." >&2
  exit 1
fi
if [[ ! -d "$SOURCE_DIR" ]]; then
  echo "Nothing to publish. Put selected files in: $SOURCE_DIR" >&2
  exit 1
fi
if ! git fetch --no-tags origin "+refs/heads/$RESULTS_BRANCH:refs/remotes/origin/$RESULTS_BRANCH"; then
  echo "Cannot fetch $RESULTS_BRANCH. Check Codespaces Git access." >&2
  exit 1
fi

mkdir -p "$TMP_DIR/payload"
total_bytes=0
file_count=0
while IFS= read -r -d '' file; do
  rel="${file#"$SOURCE_DIR"/}"
  base="$(basename "$rel")"
  case "$base" in
    .env*|*secret*|*credential*|*token*|*password*|*.pem|*.key|*.p12|*.pfx|*.keystore)
      echo "Blocked sensitive-looking filename: $rel" >&2
      exit 1
      ;;
  esac
  case "$rel" in
    *.log|*.txt|*.md|*.json|*.csv|*.gd|*.tscn|*.tres|*.cfg|*.ini|*.xml|*.html|*.js|*.css|*.sh|*.py|*.gdshader)
      ;;
    *)
      echo "Unsupported file type (text files only): $rel" >&2
      exit 1
      ;;
  esac
  if ! python3 - "$file" <<'PY'
import sys
from pathlib import Path
data = Path(sys.argv[1]).read_bytes()
if b"\0" in data:
    raise SystemExit("Binary content is not allowed")
try:
    data.decode("utf-8")
except UnicodeDecodeError:
    raise SystemExit("File is not valid UTF-8 text")
PY
  then
    echo "Refusing non-text file: $rel" >&2
    exit 1
  fi
  size="$(stat -c '%s' "$file")"
  if (( size > MAX_FILE_BYTES )); then
    echo "File exceeds 2 MiB limit: $rel" >&2
    exit 1
  fi
  total_bytes=$((total_bytes + size))
  if (( total_bytes > MAX_TOTAL_BYTES )); then
    echo "Transfer exceeds 10 MiB total limit." >&2
    exit 1
  fi
  mkdir -p "$TMP_DIR/payload/$(dirname "$rel")"
  cp -- "$file" "$TMP_DIR/payload/$rel"
  file_count=$((file_count + 1))
done < <(find "$SOURCE_DIR" -type f ! -type l -print0 | sort -z)

if (( file_count == 0 )); then
  echo "No supported files found in $SOURCE_DIR" >&2
  exit 1
fi

git worktree add -b "$TEMP_BRANCH" "$WORKTREE" "refs/remotes/origin/$RESULTS_BRANCH" >/dev/null
DEST="$WORKTREE/.codespaces/shared/latest"
rm -rf "$DEST"
mkdir -p "$DEST"
cp -a "$TMP_DIR/payload/." "$DEST/"

python3 - "$DEST" "$file_count" "$total_bytes" <<'PY'
import hashlib
import json
import sys
from pathlib import Path

root = Path(sys.argv[1])
files = []
for path in sorted(p for p in root.rglob("*") if p.is_file()):
    data = path.read_bytes()
    files.append({
        "path": path.relative_to(root).as_posix(),
        "size_bytes": len(data),
        "sha256": hashlib.sha256(data).hexdigest(),
    })
manifest = {
    "schema_version": 1,
    "file_count": int(sys.argv[2]),
    "total_bytes": int(sys.argv[3]),
    "files": files,
}
(root / "manifest.json").write_text(
    json.dumps(manifest, ensure_ascii=False, indent=2) + "\n",
    encoding="utf-8",
)
PY

git -C "$WORKTREE" config user.name "NULL_ROOM Codespaces File Bridge"
git -C "$WORKTREE" config user.email "null-room-codespaces@users.noreply.github.com"
git -C "$WORKTREE" add -A .codespaces/shared/latest
git -C "$WORKTREE" commit -m "Publish selected Codespaces files for ChatGPT"
git -C "$WORKTREE" push origin "HEAD:refs/heads/$RESULTS_BRANCH"

echo
echo "Published $file_count selected file(s) ($total_bytes bytes)."
echo "GitHub folder: https://github.com/elizuchith362-create/NULL_ROOM/tree/$RESULTS_BRANCH/.codespaces/shared/latest"
echo "Staging folder: $SOURCE_DIR"

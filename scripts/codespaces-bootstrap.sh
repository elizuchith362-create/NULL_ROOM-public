#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO_ROOT"

if ! command -v godot >/dev/null 2>&1; then
  echo "Godot executable is missing from this Codespace." >&2
  exit 1
fi

GODOT_VERSION="$(godot --version)"
if [[ "$GODOT_VERSION" != 4.7.2* ]]; then
  echo "Expected Godot 4.7.2, found: $GODOT_VERSION" >&2
  exit 1
fi

FONT_PYTHON="/opt/null-room-font-tools/bin/python"
if [[ ! -x "$FONT_PYTHON" ]]; then
  echo "Pinned fontTools environment is missing: $FONT_PYTHON" >&2
  exit 1
fi
"$FONT_PYTHON" -c 'import fontTools; assert fontTools.__version__ == "4.63.0", fontTools.__version__'

echo "NULL_ROOM Codespaces environment is ready."
echo "Godot: $GODOT_VERSION"
echo "fontTools: 4.63.0"
echo "Project: .github/workflows"
echo "The test bridge will build the generated UI font and import the isolated test worktree."

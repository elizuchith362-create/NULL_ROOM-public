#!/usr/bin/env python3
"""Package the validated Godot Web export as a self-contained playtest ZIP."""

from __future__ import annotations

import hashlib
import os
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile


ROOT = Path("build/godot")
OUTPUT = Path("build/null-room-web-playtest.zip")
REQUIRED = ("index.html", "index.js", "index.wasm", "index.pck")


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def package() -> None:
    if not ROOT.is_dir():
        raise FileNotFoundError(f"Web export directory is missing: {ROOT}")

    missing = [
        name for name in REQUIRED
        if not (ROOT / name).is_file() or (ROOT / name).stat().st_size == 0
    ]
    if missing:
        raise RuntimeError(f"Web export is incomplete; missing outputs: {missing}")

    files = sorted(path for path in ROOT.rglob("*") if path.is_file())
    if not files:
        raise RuntimeError("Web export directory contains no files")

    commit = os.environ.get("CIRCLE_SHA1", "unknown")
    readme = f"""NULL_ROOM - Web playtest build

Build commit: {commit}
Entry point: index.html

BROWSER PLAYTEST
- Serve this export from a web server; do not open it as file://.
- Desktop: extract this ZIP, run python3 -m http.server 8000 in the
  extracted directory, then open http://localhost:8000 in a modern browser.
- Keep index.html, index.js, index.wasm, index.pck and all sidecar files together.
- Android: open the hosted index.html artifact URL supplied with this build.
  Browser support may vary by device and WebView.

CONTROLS
- Desktop: WASD / arrow keys to move, mouse to look, E / Enter to interact.
- Touchscreen: left virtual joystick to move; drag on the right side to look;
  the contextual interaction button appears only when a target is reachable.

NOTES
- This is a Web export for playtesting, not an Android APK.
- Do not rename or separate files inside the export folder.
"""
    manifest_lines = [
        f"commit={commit}",
        f"file_count={len(files)}",
        "",
        "sha256  size  file",
    ]
    for path in files:
        manifest_lines.append(
            f"{sha256(path)}  {path.stat().st_size}  {path.relative_to(ROOT).as_posix()}"
        )
    manifest = "\n".join(manifest_lines) + "\n"

    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    with ZipFile(OUTPUT, "w", compression=ZIP_DEFLATED, compresslevel=6, allowZip64=True) as archive:
        for path in files:
            archive.write(path, path.relative_to(ROOT).as_posix())
        archive.writestr("PLAYTEST-README.txt", readme)
        archive.writestr("SHA256-MANIFEST.txt", manifest)

    with ZipFile(OUTPUT, "r") as archive:
        bad_member = archive.testzip()
        if bad_member is not None:
            raise RuntimeError(f"ZIP CRC validation failed for {bad_member}")
        names = set(archive.namelist())
        missing_members = [name for name in REQUIRED if name not in names]
        if missing_members:
            raise RuntimeError(f"ZIP is missing required runtime files: {missing_members}")
        if "PLAYTEST-README.txt" not in names or "SHA256-MANIFEST.txt" not in names:
            raise RuntimeError("ZIP is missing its playtest instructions or checksum manifest")

    size = OUTPUT.stat().st_size
    print(f"Playtest package verified: {OUTPUT} ({size:,} bytes)")
    print(f"Included {len(files)} export files plus README and SHA-256 manifest.")
    print("ZIP CRC check passed; Web entry point and required engine/PCK files are present.")


if __name__ == "__main__":
    package()

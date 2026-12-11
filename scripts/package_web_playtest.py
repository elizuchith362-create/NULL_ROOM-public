#!/usr/bin/env python3
"""Package the validated Godot Web export as a self-contained playtest ZIP."""

from __future__ import annotations

import hashlib
import os
import shutil
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile


EXPORT_ROOT = Path("build/godot")
ROOT = Path("build/site")
OUTPUT = Path("build/null-room-web-playtest.zip")
SHELL_FILES = (
    "index.html",
    "dark_ruins_v4.html",
    "dark_ruins_level7.html",
    "dark_ruins_late_levels.js",
    "bell/index.html",
    "bell/style.css",
    "bell/map.js",
    "bell/retro-map.js",
    "bell/paint.js",
    "bell/play.js",
    "title-screen-rural-pixel-horror-clean.png",
    "title-menu-click.wav",
    "bedroom_scene.png",
    "bedroom_scene_lights_off.png",
    "hallway_scene.png",
    "kitchen_scene.png",
    "kitchen_fridge_open.png",
)
REQUIRED = (
    *SHELL_FILES,
    "godot/index.html",
    "godot/index.js",
    "godot/index.wasm",
    "godot/index.pck",
    "godot/nullroom_godot_host.js",
    "godot/nullroom_text_preview.js",
    "godot/door-keys.wav",
)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def package() -> None:
    if not EXPORT_ROOT.is_dir():
        raise FileNotFoundError(f"Godot Web export directory is missing: {EXPORT_ROOT}")

    godot_required = ("index.html", "index.js", "index.wasm", "index.pck")
    missing_export = [
        name for name in godot_required
        if not (EXPORT_ROOT / name).is_file() or (EXPORT_ROOT / name).stat().st_size == 0
    ]
    if missing_export:
        raise RuntimeError(f"Godot Web export is incomplete; missing outputs: {missing_export}")

    # Assemble the same full browser entry point used by GitHub Pages:
    # title/menu shell at / and the actual Godot 3D runtime under /godot/.
    if ROOT.exists():
        shutil.rmtree(ROOT)
    ROOT.mkdir(parents=True, exist_ok=True)
    for name in SHELL_FILES:
        source = Path(name)
        if not source.is_file() or source.stat().st_size == 0:
            raise FileNotFoundError(f"Required browser shell file is missing: {source}")
        destination = ROOT / name
        destination.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(source, destination)

    godot_site = ROOT / "godot"
    shutil.copytree(EXPORT_ROOT, godot_site)
    host_bridge = Path("godot/nullroom_godot_host.js")
    if not host_bridge.is_file() or host_bridge.stat().st_size == 0:
        raise FileNotFoundError(f"Godot host bridge is missing: {host_bridge}")
    shutil.copy2(host_bridge, godot_site / "nullroom_godot_host.js")
    shutil.copy2("godot/nullroom_text_preview.js", godot_site / "nullroom_text_preview.js")
    shutil.copy2(".github/workflows/Audio/BedroomFoley/door_lock.wav", godot_site / "door-keys.wav")
    (ROOT / ".nojekyll").touch()

    missing = [
        name for name in REQUIRED
        if not (ROOT / name).is_file() or (ROOT / name).stat().st_size == 0
    ]
    if missing:
        raise RuntimeError(f"Complete browser site is incomplete; missing files: {missing}")

    files = sorted(path for path in ROOT.rglob("*") if path.is_file())
    if not files:
        raise RuntimeError("Web export directory contains no files")

    commit = os.environ.get("CIRCLE_SHA1", "unknown")
    readme = f"""NULL_ROOM - Web playtest build

Build commit: {commit}
Entry point: index.html
Godot 3D runtime: godot/index.html

BROWSER PLAYTEST
- Serve this export from a web server; do not open it as file://.
- Desktop: extract this ZIP, run python3 -m http.server 8000 in the
  extracted directory, then open http://localhost:8000 in a modern browser.
- Keep the complete folder structure intact. The root index.html loads the title screen and legacy mini-game; the godot/ folder contains the 3D runtime.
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

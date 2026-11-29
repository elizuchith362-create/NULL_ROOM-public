#!/usr/bin/env python3
"""Disable browser-level gestures on the Godot Web canvas."""

from pathlib import Path

HTML_PATH = Path("build/godot/index.html")
MARKER = "NULL_ROOM: keep multi-touch gestures inside the game canvas"
RULES = """\n\t\t/* NULL_ROOM: keep multi-touch gestures inside the game canvas */
\t\thtml, body, #canvas {
\t\t\ttouch-action: none;
\t\t\toverscroll-behavior: none;
\t\t}
\t\t#canvas {
\t\t\t-webkit-user-select: none;
\t\t\tuser-select: none;
\t\t}
"""


def harden_canvas() -> None:
    if not HTML_PATH.is_file():
        raise FileNotFoundError(f"Godot Web export is missing: {HTML_PATH}")
    html = HTML_PATH.read_text(encoding="utf-8")
    if MARKER not in html:
        if "</style>" not in html:
            raise RuntimeError("Godot Web export does not contain an inline style block")
        html = html.replace("</style>", RULES + "\t\t</style>", 1)
    if MARKER not in html or "touch-action: none" not in html or "overscroll-behavior: none" not in html:
        raise RuntimeError("Failed to apply browser gesture restrictions to the Web canvas")
    HTML_PATH.write_text(html, encoding="utf-8")
    print("Godot Web canvas hardened: touch, overscroll and text-selection gestures disabled.")


if __name__ == "__main__":
    harden_canvas()

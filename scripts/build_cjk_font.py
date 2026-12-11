#!/usr/bin/env python3
"""Build a compact embedded Simplified Chinese UI font from a pinned Noto Sans SC source."""

from __future__ import annotations

import argparse
import hashlib
import urllib.request
from pathlib import Path
import tempfile

import fontTools
from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont


PROJECT_ROOT = Path(".github/workflows")
OUTPUT = PROJECT_ROOT / "assets/fonts/null_room_cjk_ui_subset.ttf"
MANIFEST = PROJECT_ROOT / "assets/fonts/required-glyphs.txt"
SOURCE_URL = (
    "https://raw.githubusercontent.com/notofonts/noto-cjk/"
    "523d033d6cb47f4a80c58a35753646f5c3608a78/"
    "Sans/Variable/TTF/Subset/NotoSansSC-VF.ttf"
)
EXPECTED_GIT_BLOB_SHA1 = "5371a543be5fc670c7cdee9760c03554ee3e9b8e"
SCAN_SUFFIXES = {".gd", ".tscn", ".tres", ".gdshader", ".godot", ".cfg", ".json", ".txt"}


def collect_codepoints(author_preview: bool = False) -> list[int]:
    codepoints = set(range(0x20, 0x7F))
    if author_preview:
        # Include Simplified Chinese characters commonly typed on phones,
        # even if they do not appear in the current script.
        for high in range(0xB0, 0xF8):
            for low in range(0xA1, 0xFF):
                text = bytes((high, low)).decode("gb2312", errors="ignore")
                codepoints.update(map(ord, text))
    for path in PROJECT_ROOT.rglob("*"):
        if not path.is_file() or path.suffix.lower() not in SCAN_SUFFIXES:
            continue
        if ".godot" in path.parts or "addons" in path.parts:
            continue
        try:
            content = path.read_text(encoding="utf-8")
        except (OSError, UnicodeDecodeError):
            continue
        codepoints.update(ord(character) for character in content if ord(character) >= 0x80)
    return sorted(codepoints)


def download_source_font() -> bytes:
    request = urllib.request.Request(
        SOURCE_URL,
        headers={"User-Agent": "NULL_ROOM-CJK-font-builder/1.0"},
    )
    with urllib.request.urlopen(request, timeout=180) as response:
        data = response.read()
    git_blob = b"blob " + str(len(data)).encode("ascii") + b"\0" + data
    actual = hashlib.sha1(git_blob).hexdigest()
    if actual != EXPECTED_GIT_BLOB_SHA1:
        raise RuntimeError(
            f"Pinned Noto Sans SC source checksum mismatch: {actual} != {EXPECTED_GIT_BLOB_SHA1}"
        )
    return data


def build_subset(data: bytes, codepoints: list[int]) -> None:
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(suffix=".ttf") as source_file:
        source_file.write(data)
        source_file.flush()
        font = TTFont(source_file.name)
        cmap = font.getBestCmap() or {}
        missing = [point for point in codepoints if point not in cmap]
        if missing:
            preview = ", ".join(f"U+{point:04X}" for point in missing[:24])
            raise RuntimeError("Source font lacks required game glyphs: " + preview)

        if "fvar" in font:
            axes = {axis.axisTag: axis.defaultValue for axis in font["fvar"].axes}
            if "wght" in axes:
                axes["wght"] = 400
            font = instantiateVariableFont(font, axes, inplace=True)

        options = subset.Options()
        options.name_IDs = ["*"]
        options.name_legacy = True
        options.name_languages = ["*"]
        options.layout_features = ["*"]
        options.recalc_bounds = True
        options.recalc_timestamp = False
        options.notdef_glyph = True
        options.notdef_outline = True
        options.recommended_glyphs = True
        options.glyph_names = False
        subsetter = subset.Subsetter(options=options)
        subsetter.populate(unicodes=codepoints)
        subsetter.subset(font)
        font.save(OUTPUT)

    MANIFEST.write_text("".join(f"{point}\n" for point in codepoints), encoding="utf-8")
    print(f"Built Noto Sans SC UI subset: {OUTPUT.stat().st_size:,} bytes / {len(codepoints)} glyphs")
    print(f"fontTools {fontTools.__version__}; source {SOURCE_URL}")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--author-preview", action="store_true")
    codepoints = collect_codepoints(parser.parse_args().author_preview)
    if not codepoints:
        raise RuntimeError("No Unicode glyphs collected for the UI font")
    build_subset(download_source_font(), codepoints)


if __name__ == "__main__":
    main()

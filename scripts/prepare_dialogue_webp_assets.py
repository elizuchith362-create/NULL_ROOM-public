#!/usr/bin/env python3
"""Build lossless WebP variants for the dialogue UI and verify exact pixels."""

from pathlib import Path
import sys

from PIL import Image, ImageChops

PROJECT_ROOT = Path(".github/workflows")
ASSET_DIR = PROJECT_ROOT / "assets" / "ui"
DIALOGUE_SCRIPT = PROJECT_ROOT / "dialogue" / "scripts" / "DialogueUI.gd"

ASSETS = {
    "dialogue_backdrop": "BACKDROP_TEXTURE_PATH",
    "choice_strip_normal": "CHOICE_NORMAL_TEXTURE_PATH",
}


def convert_losslessly(name: str) -> None:
    source_path = ASSET_DIR / f"{name}.png"
    output_path = ASSET_DIR / f"{name}.webp"
    if not source_path.is_file():
        raise FileNotFoundError(f"Required dialogue UI source image is missing: {source_path}")

    with Image.open(source_path) as source_file:
        source = source_file.convert("RGBA")
        source_file.close()
    source.save(output_path, format="WEBP", lossless=True, quality=100, method=6)

    with Image.open(output_path) as encoded_file:
        encoded = encoded_file.convert("RGBA")
    if encoded.size != source.size:
        raise RuntimeError(f"{name}: WebP dimensions changed from {source.size} to {encoded.size}")
    if ImageChops.difference(source, encoded).getbbox() is not None:
        raise RuntimeError(f"{name}: lossless WebP did not preserve every source pixel")

    print(
        f"Dialogue UI asset {name}: "
        f"PNG={source_path.stat().st_size} bytes, "
        f"WebP={output_path.stat().st_size} bytes, "
        f"dimensions={source.size}, pixel-identical=true"
    )


def update_dialogue_resource_paths() -> None:
    if not DIALOGUE_SCRIPT.is_file():
        raise FileNotFoundError(f"Dialogue UI script is missing: {DIALOGUE_SCRIPT}")
    content = DIALOGUE_SCRIPT.read_text(encoding="utf-8")
    replacements = {
        'const BACKDROP_TEXTURE_PATH := "res://assets/ui/dialogue_backdrop.png"':
            'const BACKDROP_TEXTURE_PATH := "res://assets/ui/dialogue_backdrop.webp"',
        'const CHOICE_NORMAL_TEXTURE_PATH := "res://assets/ui/choice_strip_normal.png"':
            'const CHOICE_NORMAL_TEXTURE_PATH := "res://assets/ui/choice_strip_normal.webp"',
    }
    for old, new in replacements.items():
        if content.count(old) != 1:
            raise RuntimeError(f"DialogueUI resource path did not match expected source exactly: {old}")
        content = content.replace(old, new, 1)
    DIALOGUE_SCRIPT.write_text(content, encoding="utf-8")
    print("DialogueUI now references the lossless WebP backdrop and normal choice strip.")


def main() -> int:
    for asset_name in ASSETS:
        convert_losslessly(asset_name)
    update_dialogue_resource_paths()
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:
        print(f"Dialogue WebP preparation failed: {exc}", file=sys.stderr)
        raise

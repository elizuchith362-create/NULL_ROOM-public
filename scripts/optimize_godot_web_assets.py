#!/usr/bin/env python3
"""Downscale large loose PBR textures before the Godot Web import/export.

Only the CI checkout is modified. The original source textures in Git stay at
their authored resolution, while Web builds import a 1K variant at the same
resource path so scene/material references do not change.
"""
from __future__ import annotations

from pathlib import Path
from PIL import Image


PROJECT_ROOT = Path(".github/workflows")
MAX_EDGE = 1024
JPEG_QUALITY = 93
TEXTURES = (
    "WoodFloor050_2K-JPG_Color.jpg",
    "plastered_wall_diff_2k.jpg",
    "Wood036_2K-JPG_Color.jpg",
    "Wood036_2K-JPG_NormalGL.jpg",
    "Wood036_2K-JPG_Roughness.jpg",
)


def main() -> None:
    total_before = 0
    total_after = 0
    for filename in TEXTURES:
        path = PROJECT_ROOT / filename
        if not path.is_file():
            raise FileNotFoundError(f"Required Web texture is missing: {path}")

        before = path.stat().st_size
        with Image.open(path) as source:
            source.load()
            if source.width <= MAX_EDGE and source.height <= MAX_EDGE:
                print(f"KEEP {path}: {source.width}x{source.height} already within {MAX_EDGE}px")
                continue

            ratio = min(MAX_EDGE / source.width, MAX_EDGE / source.height)
            new_size = (
                max(1, round(source.width * ratio)),
                max(1, round(source.height * ratio)),
            )
            resized = source.resize(new_size, Image.Resampling.LANCZOS)
            if resized.mode not in ("RGB", "L"):
                resized = resized.convert("RGB")
            resized.save(
                path,
                format="JPEG",
                quality=JPEG_QUALITY,
                optimize=True,
                progressive=False,
                subsampling=0,
            )

        after = path.stat().st_size
        total_before += before
        total_after += after
        print(
            f"DOWNSCALE {path.name}: {before:,} -> {after:,} bytes "
            f"({new_size[0]}x{new_size[1]})"
        )

    saved = total_before - total_after
    print(
        "Web texture preprocessing complete: "
        f"{total_before:,} -> {total_after:,} bytes, saved {saved:,} bytes"
    )


if __name__ == "__main__":
    main()

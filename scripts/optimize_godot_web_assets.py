#!/usr/bin/env python3
"""Reduce the 3D room's Web download before Godot imports the project.

This modifies only the CI checkout. The source branch keeps its original
full-resolution GLBs and textures; the Web export receives mobile-sized
textures while preserving resource paths and material references.
"""
from __future__ import annotations

from io import BytesIO
from pathlib import Path
import json
import shutil
import struct
import subprocess
import tempfile

from PIL import Image


PROJECT_ROOT = Path(".github/workflows")
MAX_EDGE = 1024
JPEG_QUALITY = 91
LOOSE_JPEG_TEXTURES = (
    "WoodFloor050_2K-JPG_Color.jpg",
    "plastered_wall_diff_2k.jpg",
    "Wood036_2K-JPG_Color.jpg",
    "Wood036_2K-JPG_NormalGL.jpg",
    "Wood036_2K-JPG_Roughness.jpg",
)
EXR_TEXTURES = ("plastered_wall_rough_2k.exr",)


def _resized_image_bytes(data: bytes, source_mime: str) -> tuple[bytes, str, tuple[int, int], tuple[int, int]]:
    with Image.open(BytesIO(data)) as original:
        original.load()
        before = original.size
        if max(before) <= MAX_EDGE:
            return data, source_mime, before, before

        scale = MAX_EDGE / max(before)
        after = (max(1, round(before[0] * scale)), max(1, round(before[1] * scale)))
        image = original.resize(after, Image.Resampling.LANCZOS)
        has_alpha = "A" in image.getbands() or "transparency" in image.info

        output = BytesIO()
        if has_alpha:
            if image.mode not in ("RGBA", "LA"):
                image = image.convert("RGBA")
            image.save(output, format="PNG", optimize=True)
            mime = "image/png"
        elif source_mime == "image/jpeg" or original.format == "JPEG":
            if image.mode != "RGB":
                image = image.convert("RGB")
            image.save(
                output,
                format="JPEG",
                quality=JPEG_QUALITY,
                optimize=True,
                progressive=False,
                subsampling=0,
            )
            mime = "image/jpeg"
        else:
            image.save(output, format="PNG", optimize=True)
            mime = "image/png"

        return output.getvalue(), mime, before, after


def optimize_glb(path: Path) -> tuple[int, int, int]:
    raw = path.read_bytes()
    if len(raw) < 20 or raw[:4] != b"glTF":
        return len(raw), len(raw), 0

    version, total_length = struct.unpack_from("<II", raw, 4)
    if version != 2 or total_length != len(raw):
        raise RuntimeError(f"Unsupported or malformed GLB: {path}")

    offset = 12
    json_chunk = None
    bin_chunk = None
    other_chunks: list[tuple[int, bytes]] = []
    while offset < len(raw):
        if offset + 8 > len(raw):
            raise RuntimeError(f"Truncated GLB chunk header: {path}")
        chunk_length, chunk_type = struct.unpack_from("<II", raw, offset)
        offset += 8
        chunk = raw[offset : offset + chunk_length]
        if len(chunk) != chunk_length:
            raise RuntimeError(f"Truncated GLB chunk: {path}")
        offset += chunk_length
        if chunk_type == 0x4E4F534A:
            json_chunk = chunk
        elif chunk_type == 0x004E4942:
            bin_chunk = chunk
        else:
            other_chunks.append((chunk_type, chunk))

    if json_chunk is None or bin_chunk is None:
        return len(raw), len(raw), 0

    document = json.loads(json_chunk.decode("utf-8").rstrip(" \t\r\n\0"))
    buffer_views = document.get("bufferViews", [])
    images = document.get("images", [])
    replacements: dict[int, tuple[bytes, str]] = {}
    saved_bytes = 0
    changed_images = 0

    for image in images:
        view_index = image.get("bufferView")
        if view_index is None or image.get("uri") is not None:
            continue
        if not isinstance(view_index, int) or not (0 <= view_index < len(buffer_views)):
            raise RuntimeError(f"Invalid image bufferView in {path}")
        if view_index in replacements:
            continue

        view = buffer_views[view_index]
        if view.get("buffer", 0) != 0:
            continue
        start = int(view.get("byteOffset", 0))
        length = int(view["byteLength"])
        payload = bin_chunk[start : start + length]
        if len(payload) != length:
            raise RuntimeError(f"Image bufferView exceeds GLB BIN chunk: {path}")

        mime = image.get("mimeType", "image/png")
        try:
            optimized, optimized_mime, before, after = _resized_image_bytes(payload, mime)
        except Exception as error:
            raise RuntimeError(f"Could not optimize embedded texture in {path}: {error}") from error

        if optimized != payload:
            replacements[view_index] = (optimized, optimized_mime)
            saved_bytes += len(payload) - len(optimized)
            changed_images += 1

    if not replacements:
        return len(raw), len(raw), 0

    # Append the replacement texture payloads and repoint only their own
    # bufferViews. Existing vertex/index/accessor byte offsets stay untouched.
    updated_bin = bytearray(bin_chunk)
    for view_index, (payload, mime) in replacements.items():
        while len(updated_bin) % 4:
            updated_bin.append(0)
        view = buffer_views[view_index]
        view["byteOffset"] = len(updated_bin)
        view["byteLength"] = len(payload)
        updated_bin.extend(payload)
        while len(updated_bin) % 4:
            updated_bin.append(0)
        for image in images:
            if image.get("bufferView") == view_index:
                image["mimeType"] = mime

    if document.get("buffers"):
        document["buffers"][0]["byteLength"] = len(updated_bin)

    new_json = json.dumps(document, separators=(",", ":"), ensure_ascii=False).encode("utf-8")
    while len(new_json) % 4:
        new_json += b" "
    bin_bytes = bytes(updated_bin)

    chunks = [(0x4E4F534A, new_json), (0x004E4942, bin_bytes), *other_chunks]
    new_length = 12 + sum(8 + len(payload) for _, payload in chunks)
    output = bytearray(struct.pack("<4sII", b"glTF", 2, new_length))
    for chunk_type, payload in chunks:
        output.extend(struct.pack("<II", len(payload), chunk_type))
        output.extend(payload)

    path.write_bytes(output)
    return len(raw), len(output), changed_images


def downscale_loose_textures() -> None:
    for filename in LOOSE_JPEG_TEXTURES:
        path = PROJECT_ROOT / filename
        if not path.is_file():
            raise FileNotFoundError(f"Required Web texture is missing: {path}")
        before = path.stat().st_size
        with Image.open(path) as source:
            source.load()
            if max(source.size) <= MAX_EDGE:
                print(f"KEEP {filename}: {source.width}x{source.height}")
                continue
            ratio = MAX_EDGE / max(source.size)
            size = (max(1, round(source.width * ratio)), max(1, round(source.height * ratio)))
            resized = source.resize(size, Image.Resampling.LANCZOS)
            if resized.mode != "RGB":
                resized = resized.convert("RGB")
            resized.save(path, format="JPEG", quality=JPEG_QUALITY, optimize=True, progressive=False, subsampling=0)
        print(f"LOOSE {filename}: {before:,} -> {path.stat().st_size:,} bytes")


def downscale_exr_textures() -> None:
    ffmpeg = shutil.which("ffmpeg")
    if not ffmpeg:
        raise RuntimeError("ffmpeg is required to downscale the HDR roughness texture")
    for filename in EXR_TEXTURES:
        path = PROJECT_ROOT / filename
        if not path.is_file():
            raise FileNotFoundError(f"Required Web EXR texture is missing: {path}")
        # EXR stores high precision data; preserve that format, but reduce the
        # 2K/4K source to a 1K maximum edge before it becomes a large CTEX.
        with tempfile.NamedTemporaryFile(prefix="null-room-", suffix=".exr", dir=path.parent, delete=False) as tmp:
            temp_path = Path(tmp.name)
        try:
            subprocess.run(
                [
                    ffmpeg, "-hide_banner", "-loglevel", "error", "-y",
                    "-i", str(path),
                    "-vf", f"scale='min({MAX_EDGE},iw)':'min({MAX_EDGE},ih)':force_original_aspect_ratio=decrease",
                    "-frames:v", "1", "-pix_fmt", "gbrpf32le", "-compression", "3", "-format", "1",
                    str(temp_path),
                ],
                check=True,
                capture_output=True,
                text=True,
            )
            if not temp_path.is_file() or temp_path.stat().st_size == 0:
                raise RuntimeError(f"ffmpeg produced an empty optimized EXR: {filename}")
            before = path.stat().st_size
            temp_path.replace(path)
            print(f"EXR {filename}: {before:,} -> {path.stat().st_size:,} bytes")
        except subprocess.CalledProcessError as error:
            raise RuntimeError(
                f"Could not downscale {filename} with ffmpeg: {error.stderr[-1200:]}"
            ) from error
        finally:
            temp_path.unlink(missing_ok=True)


def downscale_glb_textures() -> None:
    model_root = PROJECT_ROOT / "assets"
    total_before = total_after = total_images = 0
    for path in sorted(model_root.rglob("*.glb")):
        before, after, changed = optimize_glb(path)
        total_before += before
        total_after += after
        total_images += changed
        if changed:
            print(f"GLB {path.name}: {before:,} -> {after:,} bytes; resized {changed} embedded textures")
    print(
        f"GLB texture preprocessing: {total_before:,} -> {total_after:,} bytes; "
        f"{total_images} embedded textures resized"
    )


def main() -> None:
    downscale_loose_textures()
    downscale_exr_textures()
    downscale_glb_textures()
    print("Godot Web mobile asset optimization complete.")


if __name__ == "__main__":
    main()

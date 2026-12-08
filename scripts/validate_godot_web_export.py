#!/usr/bin/env python3
"""Validate the exported NULL_ROOM Godot Web build and critical PCK resources."""

from pathlib import Path
import struct
import subprocess


ROOT = Path("build/godot")
REQUIRED_OUTPUTS = ("index.html", "index.js", "index.wasm", "index.pck")
# Only require clips that are still wired to live 3D room interactions.
# The four legacy WAVs were deliberately removed after their runtime references
# were replaced with the restored original recordings.
REQUIRED_AUDIO = (
    "freesound_community-room-tone-with-computer-noise-33598.mp3",
    "freesound_community-footsteps-on-wooden-floor-26822 (1).mp3",
    "kuzu420-opening-closing-wardrobe-v1-402296.mp3",
    "sfxmint-keys-jingling-01.mp3",
    "lamp_switch_soft.wav",
    "koiroylers-classic-clock-ticking-351986.mp3",
)

# The legacy computer and desktop-only desk/chair GLBs must stay out of mobile/Web.
# The optimized mirror is intentionally included: its 191,950 triangles fit the
# current 200,000-triangle mobile mirror budget and replace the old frame visually.
MOBILE_EXCLUDED_ASSETS = (
    "computer_set.glb",
    "desk_chair_set.glb",
)

# Documentation media for the editor-only Poibuilder plugin is not runtime content.
EXCLUDED_EXPORT_PATHS = (
    "addons/poibuilder/docs-site/",
)

REQUIRED_ROOM_AUDIO_MP3 = (
    "freesound_community-room-tone-with-computer-noise-33598.mp3",
    "freesound_community-footsteps-on-wooden-floor-26822 (1).mp3",
    "freesound_community-mirror-touchs-and-squeaks-62498.mp3",
    "koiroylers-classic-clock-ticking-351986.mp3",
    "kuzu420-opening-closing-wardrobe-v1-402296.mp3",
    "nematoki-old-wooden-door-lock-450792.mp3",
    "sfxmint-desk-drawer-slide-02.mp3",
    "sfxmint-keys-jingling-01.mp3",
)
ROOM_AUDIO_SOURCE = Path(".github/workflows/Audio/NULL_ROOM_Audio")


def validate_export() -> None:
    for filename in REQUIRED_OUTPUTS:
        output = ROOT / filename
        assert output.is_file() and output.stat().st_size > 0, (
            f"Missing or empty export file: {filename}"
        )

    html = (ROOT / "index.html").read_text(encoding="utf-8")
    assert "NULL_ROOM: route direct Godot launches through the title shell" in html, (
        "Direct Godot Web entry can bypass the title screen shell"
    )
    assert "window.top !== window.self" in html and "params.get('e2e') === '1'" in html, (
        "Title-shell entry guard must preserve embedded and explicit E2E runtime access"
    )
    assert "NULL_ROOM: keep multi-touch gestures inside the game canvas" in html, (
        "Web export is missing browser multitouch hardening"
    )
    assert "NULL_ROOM: resume Godot WebAudio on a trusted gesture" in html, (
        "Web export is missing the trusted-gesture audio unlock listener"
    )
    assert "context.resume()" in html, (
        "Web export does not resume the Godot AudioContext from a browser gesture"
    )
    assert "NULL_ROOM: expose Godot Web download progress" in html and "window.__NULLROOM_GODOT_LOAD_PROGRESS" in html, (
        "Web export does not expose PCK/WASM download progress to the parent title host"
    )
    assert "GODOT_CONFIG.fileSizes['index.pck']" in html and "GODOT_CONFIG.fileSizes['index.wasm']" in html, (
        "Godot Web progress instrumentation does not read the export file sizes safely"
    )
    engine_js = (ROOT / "index.js").read_text(encoding="utf-8")
    assert "globalThis.__NULLROOM_GODOT_AUDIO_CONTEXT=ctx;" in engine_js, (
        "Godot Web runtime does not expose its actual AudioContext to the gesture unlock listener"
    )
    assert "touch-action: none" in html and "overscroll-behavior: none" in html, (
        "Web canvas still allows browser-level touch or scroll gestures"
    )

    js_size = (ROOT / "index.js").stat().st_size
    wasm_size = (ROOT / "index.wasm").stat().st_size

    pck = (ROOT / "index.pck").read_bytes()
    assert len(pck) >= 8 and pck[:4] == b"GDPC", "PCK magic header is missing"
    version = struct.unpack_from("<I", pck, 4)[0]
    assert version in (2, 3, 4), f"Unsupported PCK format: {version}"

    directory_offset = (
        struct.unpack_from("<Q", pck, 32)[0] if version in (3, 4) else 112
    )
    assert directory_offset + 4 <= len(pck), (
        f"PCK directory offset is outside the file: {directory_offset}"
    )

    file_count = struct.unpack_from("<I", pck, directory_offset)[0]
    offset = directory_offset + 4
    paths = []
    packed_files = []

    for index in range(file_count):
        assert offset + 4 <= len(pck), f"Truncated PCK directory entry {index}"
        name_length = struct.unpack_from("<I", pck, offset)[0]
        offset += 4
        record_end = offset + name_length + 36
        assert record_end <= len(pck), f"Truncated PCK file record {index}"
        try:
            name = pck[offset : offset + name_length].decode("utf-8")
        except UnicodeDecodeError as error:
            raise AssertionError(f"Invalid UTF-8 path in PCK record {index}") from error
        metadata_offset = offset + name_length
        packed_size = struct.unpack_from("<Q", pck, metadata_offset + 8)[0]
        paths.append(name)
        packed_files.append((name, packed_size))
        offset = record_end

    assert any(
        "main_world" in name and name.endswith((".scn", ".tscn"))
        for name in paths
    ), "Main world scene is missing"
    assert any(
        "main_world.gd" in name or "main_world.gdc" in name for name in paths
    ), "Main world script is missing"
    assert any(name.endswith(".ctex") for name in paths), (
        "Imported textures are missing"
    )

    # Compare exact resource basenames. A substring check incorrectly flags
    # optimized_computer_set.glb as the retired computer_set.glb.
    included_mobile_heavy_assets = [
        asset for asset in MOBILE_EXCLUDED_ASSETS
        if any(name.replace("\\\\", "/").rsplit("/", 1)[-1] == asset for name in paths)
    ]
    assert not included_mobile_heavy_assets, (
        "Mobile/Web PCK still contains oversized furniture GLBs: "
        f"{included_mobile_heavy_assets}"
    )

    excluded_export_entries = [
        name.replace("\\\\", "/") for name in paths
        if any(prefix in name.replace("\\\\", "/") for prefix in EXCLUDED_EXPORT_PATHS)
    ]
    assert not excluded_export_entries, (
        "Mobile/Web PCK contains editor documentation that should be excluded: "
        f"{excluded_export_entries[:10]}"
    )

    missing_audio = [
        asset for asset in REQUIRED_AUDIO
        if not any(asset in name for name in paths)
    ]
    assert not missing_audio, f"Room audio missing from Web PCK: {missing_audio}"

    # Validate the original recordings themselves, not just their filenames or
    # imported PCK entries. ffmpeg is installed by the CI workflow.
    for filename in REQUIRED_ROOM_AUDIO_MP3:
        source = ROOM_AUDIO_SOURCE / filename
        assert source.is_file() and source.stat().st_size > 0, (
            f"Original room MP3 is missing or empty: {source}"
        )
        decoded = subprocess.run(
            ["ffmpeg", "-v", "error", "-i", str(source), "-f", "null", "-"],
            capture_output=True,
            text=True,
            check=False,
        )
        assert decoded.returncode == 0, (
            f"Original room MP3 failed full decode: {source}\n{decoded.stderr}"
        )

    pck_size = len(pck)
    print(
        f"Godot Web export verified: {file_count} PCK entries; "
        f"PCK {pck_size:,} bytes; JS {js_size:,} bytes; WASM {wasm_size:,} bytes"
    )
    print(
        "Main scene, script, imported textures, short gameplay WAVs, and the clock "
        "loop are present; all eight original MP3 source recordings are retained and decodable."
    )
    print("Largest packed PCK resources (path, bytes):")
    for name, size in sorted(packed_files, key=lambda item: item[1], reverse=True)[:15]:
        print(f"  {size:>12,}  {name}")


if __name__ == "__main__":
    validate_export()

#!/usr/bin/env python3
"""Validate the exported NULL_ROOM Godot Web build and critical PCK resources."""

from pathlib import Path
import json
import re
import struct
import subprocess

from harden_godot_web_touch import SAFE_SAMPLE_BUS_APPEND, UNSAFE_SAMPLE_BUS_APPEND


ROOT = Path("build/godot")
REQUIRED_OUTPUTS = ("index.html",)
# Only require clips that are still wired to live 3D room interactions.
# The four legacy WAVs were deliberately removed after their runtime references
# were replaced with the restored original recordings.
REQUIRED_AUDIO = (
    "freesound_community-footsteps-on-wooden-floor-26822 (1).mp3",
    "wood_step_real_01.wav",
    "wood_step_real_02.wav",
    "wood_step_real_03.wav",
    "wood_step_real_04.wav",
    "ambient.ogg",
    "computer_idle.ogg",
    "wardrobe.wav",
    "wardrobe_close.wav",
    "door_lock.wav",
    "lamp_switch.wav",
    "clock.ogg",
    "drawer.wav",
    "keyboard.wav",
    "keyboard_b.wav",
    "keyboard_c.wav",
    "mirror.wav",
    "chair_pull.wav",
    "chair_push.wav",
    "curtain_raise.wav",
    "curtain_lower.wav",
)

# The legacy computer and desktop-only desk/chair GLBs must stay out of mobile/Web.
# The optimized mirror is intentionally included: its 191,950 triangles fit the
# current 200,000-triangle mobile mirror budget and replace the old frame visually.
MOBILE_EXCLUDED_ASSETS = (
    "computer_set.glb",
    "desk_chair_set.glb",
)

# Models loaded dynamically by main_world.gd must remain in the mobile pack.
REQUIRED_MOBILE_MODELS = (
    "20261203170524_b269ac59.glb",
    "20261203203413_990d241e.glb",
    "Operable_Double_Door_Wardrobe.glb",
    "antique_book_stack_mobile_optimized.glb",
    "bookshelf_optimized_mobile.glb",
    "bedside_cabinet.glb",
    "bedside_lamp.glb",
    "desk_chair_set_mobile_optimized.glb",
    "full_length_mirror_optimized.glb",
    "optimized_wall_clock.glb",
    "rear_door.glb",
    "vintage_computer_set_20261206.glb",
    "Meshy_AI_Cloudgazer_Walk.glb",
)
REQUIRED_MOBILE_SCRIPTS = ("window_exterior.gd",)
MAX_WEB_PCK_BYTES = 170 * 1024 * 1024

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
    manifest_path = ROOT / "null-room-build.json"
    assert manifest_path.is_file(), "Versioned Godot Web build manifest is missing"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    asset_base = manifest.get("executable", "")
    assert re.fullmatch(r"null-room-[a-f0-9]{12}", asset_base), (
        f"Godot Web assets are not build-versioned: {asset_base!r}"
    )
    pck_name = manifest.get("main_pack", f"{asset_base}.pck")
    js_path = ROOT / manifest.get("javascript", f"{asset_base}.js")
    wasm_path = ROOT / manifest.get("webassembly", f"{asset_base}.wasm")
    pck_path = ROOT / pck_name
    assert js_path.is_file() and js_path.stat().st_size > 0, "Versioned Godot engine JS is missing"
    assert wasm_path.is_file() and wasm_path.stat().st_size > 0, "Versioned Godot WASM is missing"
    assert pck_path.is_file() and pck_path.stat().st_size > 0, "Versioned Godot PCK is missing"
    audio_worklet_path = ROOT / manifest.get("audio_worklet", f"{asset_base}.audio.worklet.js")
    audio_position_worklet_path = ROOT / manifest.get("audio_position_worklet", f"{asset_base}.audio.position.worklet.js")
    assert audio_worklet_path.is_file() and audio_worklet_path.stat().st_size > 0, (
        "Versioned Godot AudioWorklet module is missing"
    )
    assert audio_position_worklet_path.is_file() and audio_position_worklet_path.stat().st_size > 0, (
        "Versioned Godot audio position worklet module is missing"
    )
    runtime_file_sizes = manifest.get("file_sizes", {})
    runtime_paths = (
        js_path,
        wasm_path,
        pck_path,
        audio_worklet_path,
        audio_position_worklet_path,
    )
    for runtime_path in runtime_paths:
        expected_size = runtime_file_sizes.get(runtime_path.name)
        assert isinstance(expected_size, int) and expected_size > 0, (
            f"Build manifest is missing the exact size for {runtime_path.name}"
        )
        assert runtime_path.stat().st_size == expected_size, (
            f"Runtime asset size differs from the build manifest: {runtime_path.name}"
        )
    assert f'<script src="{asset_base}.js"></script>' in html, "Godot HTML does not load its versioned JS runtime"
    assert f'"{asset_base}.wasm"' in html and f'"{asset_base}.pck"' in html, "Godot config does not reference its versioned engine assets"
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
    engine_js = js_path.read_text(encoding="utf-8")
    assert engine_js.count(SAFE_SAMPLE_BUS_APPEND) == 1 and UNSAFE_SAMPLE_BUS_APPEND not in engine_js, (
        "Godot Web Sample audio can lose Master output after the room bus is added"
    )
    assert "globalThis.__NULLROOM_GODOT_AUDIO_CONTEXT=ctx;" in engine_js, (
        "Godot Web runtime does not expose its actual AudioContext to the gesture unlock listener"
    )
    assert "${loadPath}.audio.worklet.js" in engine_js, (
        "Godot Web loader no longer maps its AudioWorklet to the versioned engine path"
    )
    assert "${loadPath}.audio.position.worklet.js" in engine_js, (
        "Godot Web loader no longer maps its audio position worklet to the versioned engine path"
    )
    assert "touch-action: none" in html and "overscroll-behavior: none" in html, (
        "Web canvas still allows browser-level touch or scroll gestures"
    )

    js_size = js_path.stat().st_size
    wasm_size = wasm_path.stat().st_size

    pck = pck_path.read_bytes()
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
    pck_entries = []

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
        paths.append(name)
        record_start = offset + name_length
        resource_offset, resource_size = struct.unpack_from("<QQ", pck, record_start)
        pck_entries.append((resource_size, name))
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

    missing_models = [
        asset for asset in REQUIRED_MOBILE_MODELS
        if not any(asset in name for name in paths)
    ]
    assert not missing_models, (
        "Mobile/Web PCK is missing required bedroom models: "
        f"{missing_models}"
    )

    missing_scripts = [
        asset for asset in REQUIRED_MOBILE_SCRIPTS
        if not any(asset in name for name in paths)
    ]
    assert not missing_scripts, (
        "Mobile/Web PCK is missing required bedroom scripts: "
        f"{missing_scripts}"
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
    assert pck_size <= MAX_WEB_PCK_BYTES, (
        f"Mobile/Web PCK is too large: {pck_size / 1048576:.1f} MiB; "
        f"limit is {MAX_WEB_PCK_BYTES / 1048576:.0f} MiB"
    )
    print(
        f"Godot Web export verified: {file_count} PCK entries; "
        f"PCK {pck_size:,} bytes; JS {js_size:,} bytes; WASM {wasm_size:,} bytes; "
        f"audio worklets {audio_worklet_path.stat().st_size:,} + {audio_position_worklet_path.stat().st_size:,} bytes "
        f"(build {asset_base})"
    )
    print("Largest PCK resources:")
    for resource_size, resource_name in sorted(pck_entries, reverse=True)[:25]:
        print(f"  {resource_size:>12,} bytes  {resource_name}")
    print(
        "Main scene, script, imported textures, short gameplay WAVs, and the clock "
        "loop are present; all eight original MP3 source recordings are retained and decodable."
    )


if __name__ == "__main__":
    validate_export()

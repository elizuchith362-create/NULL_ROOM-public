#!/usr/bin/env python3
"""Harden Godot Web touch input, audio unlock, and the Sample audio mixer."""

from pathlib import Path
import hashlib
import json
import os
import re

HTML_PATH = Path("build/godot/index.html")
JS_PATH = Path("build/godot/index.js")
TOUCH_MARKER = "NULL_ROOM: keep multi-touch gestures inside the game canvas"
AUDIO_CONTEXT_MARKER = "globalThis.__NULLROOM_GODOT_AUDIO_CONTEXT=ctx;"
# Godot Web 4.7.2 Sample bus append regression: godotengine/godot#119026.
_SAMPLE_BUS_APPEND = "static addAt(index){const newBus=GodotAudio.Bus.create();"
_SAMPLE_BUS_MOVE = "{GodotAudio.Bus.move(newBus.getId(),index)}}"
UNSAFE_SAMPLE_BUS_APPEND = _SAMPLE_BUS_APPEND + "if(index!==newBus.getId())" + _SAMPLE_BUS_MOVE
SAFE_SAMPLE_BUS_APPEND = _SAMPLE_BUS_APPEND + "if(index!==-1&&index!==newBus.getId())" + _SAMPLE_BUS_MOVE
AUDIO_HTML_MARKER = "NULL_ROOM: resume Godot WebAudio on a trusted gesture"
PROGRESS_MARKER = "NULL_ROOM: expose Godot Web download progress"
ENTRY_REDIRECT_MARKER = "NULL_ROOM: route direct Godot launches through the title shell"
ENTRY_REDIRECT = """
<script>
/* NULL_ROOM: route direct Godot launches through the title shell */
(() => {
  // The root page owns the title menu and legacy mini-game. A top-level visit
  // to the raw engine export must go through that shell; embedded and E2E
  // launches stay direct so the host bridge and live tests keep working.
  if (window.top !== window.self) return;
  const params = new URLSearchParams(window.location.search);
  if (params.get('e2e') === '1') return;
  const shell = new URL('../index.html', window.location.href);
  shell.search = window.location.search;
  shell.hash = window.location.hash;
  window.location.replace(shell.href);
})();
</script>
"""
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
AUDIO_UNLOCK = """\n<script>
/* NULL_ROOM: resume Godot WebAudio on a trusted gesture */
(() => {
  let resumePending = false;
  const unlockGodotAudio = () => {
    const context = window.__NULLROOM_GODOT_AUDIO_CONTEXT;
    if (!context) return;
    window.__NULLROOM_GODOT_AUDIO_STATE = context.state;
    if (context.state === 'running' || resumePending) return;
    resumePending = true;
    let resumeResult;
    try {
      // This listener runs synchronously in the browser's trusted input event.
      // Calling resume from GDScript on the next engine frame is too late for
      // browsers that require transient user activation.
      resumeResult = context.resume();
    } catch (error) {
      window.__NULLROOM_GODOT_AUDIO_UNLOCK_ERROR = String(error);
      resumePending = false;
      return;
    }
    Promise.resolve(resumeResult).then(() => {
      window.__NULLROOM_GODOT_AUDIO_STATE = context.state;
    }).catch(error => {
      window.__NULLROOM_GODOT_AUDIO_UNLOCK_ERROR = String(error);
    }).finally(() => {
      resumePending = false;
    });
  };
  ['pointerdown', 'touchstart', 'mousedown', 'keydown'].forEach(eventName => {
    document.addEventListener(eventName, unlockGodotAudio, { capture: true, passive: true });
  });
})();
</script>
"""


def harden_canvas() -> None:
    if not HTML_PATH.is_file():
        raise FileNotFoundError(f"Godot Web export is missing: {HTML_PATH}")
    html = HTML_PATH.read_text(encoding="utf-8")
    if TOUCH_MARKER not in html:
        if "</style>" not in html:
            raise RuntimeError("Godot Web export does not contain an inline style block")
        html = html.replace("</style>", RULES + "\t\t</style>", 1)
    if TOUCH_MARKER not in html or "touch-action: none" not in html or "overscroll-behavior: none" not in html:
        raise RuntimeError("Failed to apply browser gesture restrictions to the Web canvas")
    if ENTRY_REDIRECT_MARKER not in html:
        if "</head>" not in html:
            raise RuntimeError("Godot Web export has no closing head tag for the title-shell entry guard")
        html = html.replace("</head>", ENTRY_REDIRECT + "\n</head>", 1)
    if ENTRY_REDIRECT_MARKER not in html or "window.top !== window.self" not in html or "params.get('e2e') === '1'" not in html:
        raise RuntimeError("Failed to route direct Godot launches through the title shell")
    HTML_PATH.write_text(html, encoding="utf-8")
    print("Godot Web canvas hardened and direct launches routed through the title shell.")



def expose_download_progress() -> None:
    if not HTML_PATH.is_file():
        raise FileNotFoundError(f"Godot Web export is missing: {HTML_PATH}")
    html = HTML_PATH.read_text(encoding="utf-8")
    if PROGRESS_MARKER not in html:
        needle = "'onProgress': function (current, total) {"
        if html.count(needle) != 1:
            raise RuntimeError(
                "Godot Web export progress callback changed; cannot safely instrument download progress"
            )
        injection = """\n\t\t\t\t/* NULL_ROOM: expose Godot Web download progress */
\t\t\t\twindow.__NULLROOM_GODOT_LOAD_PROGRESS = {
\t\t\t\t\tcurrent: current,
\t\t\t\t\ttotal: total,
\t\t\t\t\texpected: (GODOT_CONFIG.fileSizes[(GODOT_CONFIG.executable || 'index') + '.pck'] || 0) + (GODOT_CONFIG.fileSizes[(GODOT_CONFIG.executable || 'index') + '.wasm'] || 0),
\t\t\t\t\tupdatedAt: performance.now()
\t\t\t\t};
"""
        html = html.replace(needle, needle + injection, 1)
    if PROGRESS_MARKER not in html or "window.__NULLROOM_GODOT_LOAD_PROGRESS" not in html:
        raise RuntimeError("Failed to expose Godot Web PCK/WASM download progress")
    HTML_PATH.write_text(html, encoding="utf-8")
    print("Godot Web download progress exposed to the title host.")


def expose_godot_audio_context() -> None:
    if not JS_PATH.is_file():
        raise FileNotFoundError(f"Godot Web JavaScript runtime is missing: {JS_PATH}")
    runtime = JS_PATH.read_text(encoding="utf-8")
    if AUDIO_CONTEXT_MARKER not in runtime:
        needle = "GodotAudio.ctx=ctx;"
        if runtime.count(needle) != 1:
            raise RuntimeError(
                "Godot Web runtime audio initialisation changed; cannot safely expose its AudioContext"
            )
        runtime = runtime.replace(
            needle,
            needle + AUDIO_CONTEXT_MARKER
            + "ctx.addEventListener('statechange',()=>{globalThis.__NULLROOM_GODOT_AUDIO_STATE=ctx.state;});",
            1,
        )
    if AUDIO_CONTEXT_MARKER not in runtime:
        raise RuntimeError("Failed to expose the Godot Web AudioContext")
    JS_PATH.write_text(runtime, encoding="utf-8")

    html = HTML_PATH.read_text(encoding="utf-8")
    if AUDIO_HTML_MARKER not in html:
        if "</body>" not in html:
            raise RuntimeError("Godot Web export does not contain a closing body tag")
        html = html.replace("</body>", AUDIO_UNLOCK + "\n</body>", 1)
    if AUDIO_HTML_MARKER not in html or "context.resume()" not in html:
        raise RuntimeError("Failed to install trusted-gesture Godot audio unlock")
    HTML_PATH.write_text(html, encoding="utf-8")
    print("Godot Web audio hardened: the actual engine AudioContext resumes on trusted touch/click/key input.")




def fix_web_sample_bus_append() -> None:
    """Keep Master at index 0 when AudioServer.add_bus() appends a room bus."""
    runtime = JS_PATH.read_text(encoding="utf-8")
    broken_count = runtime.count(UNSAFE_SAMPLE_BUS_APPEND)
    fixed_count = runtime.count(SAFE_SAMPLE_BUS_APPEND)
    if broken_count == 1 and fixed_count == 0:
        # Bus.create() has already appended it. Moving it to -1 can put the
        # new bus before Master, making routing to Master disconnect output.
        runtime = runtime.replace(UNSAFE_SAMPLE_BUS_APPEND, SAFE_SAMPLE_BUS_APPEND, 1)
        JS_PATH.write_text(runtime, encoding="utf-8")
    elif broken_count != 0 or fixed_count != 1:
        raise RuntimeError(
            "Godot Web Sample bus implementation changed; recheck #119026 before exporting"
        )
    print("Godot Web Sample audio keeps Master connected when appending a room bus.")


def version_engine_assets() -> None:
    """Give every exported engine payload an immutable URL to defeat stale WebView caches."""
    build_dir = Path("build/godot")
    pck_path = build_dir / "index.pck"
    if not pck_path.is_file() or pck_path.stat().st_size == 0:
        raise FileNotFoundError(f"Godot Web PCK is missing: {pck_path}")

    build_id = os.environ.get("GITHUB_SHA", "").strip()[:12]
    if not build_id:
        build_id = hashlib.sha256(pck_path.read_bytes()).hexdigest()[:12]
    if not re.fullmatch(r"[a-fA-F0-9]{7,40}", build_id):
        raise RuntimeError(f"Invalid Godot web build id: {build_id!r}")

    asset_base = f"null-room-{build_id.lower()}"
    html = HTML_PATH.read_text(encoding="utf-8")
    config_marker = "const GODOT_CONFIG = "
    marker_start = html.find(config_marker)
    if marker_start < 0:
        raise RuntimeError("Godot Web export is missing GODOT_CONFIG")
    config_start = marker_start + len(config_marker)
    config_end = html.find(";", config_start)
    if config_end < 0:
        raise RuntimeError("Godot Web export has an unterminated GODOT_CONFIG")
    config = json.loads(html[config_start:config_end])

    sizes = config.get("fileSizes", {})
    for extension in (
        ".js",
        ".wasm",
        ".pck",
        ".audio.worklet.js",
        ".audio.position.worklet.js",
    ):
        source = build_dir / f"index{extension}"
        target = build_dir / f"{asset_base}{extension}"
        if not source.is_file() or source.stat().st_size == 0:
            raise FileNotFoundError(f"Godot Web export is missing required runtime asset {source.name}")
        if target.exists():
            target.unlink()
        source.rename(target)

    config["executable"] = asset_base
    config["mainPack"] = f"{asset_base}.pck"
    config["fileSizes"] = {
        f"{asset_base}.wasm": int(sizes.get("index.wasm", (build_dir / f"{asset_base}.wasm").stat().st_size)),
        f"{asset_base}.pck": int(sizes.get("index.pck", (build_dir / f"{asset_base}.pck").stat().st_size)),
    }

    # Replace only the script src attribute; do not depend on the exact tag formatting.
    script_src_replacements = (
        ('src="index.js"', f'src="{asset_base}.js"'),
        ("src='index.js'", f"src='{asset_base}.js'"),
    )
    for old_src, new_src in script_src_replacements:
        if old_src in html:
            html = html.replace(old_src, new_src, 1)
            break
    else:
        raise RuntimeError("Could not rewrite the Godot Web index.js script reference")

    # Recompute offsets after renaming the script: the script tag precedes
    # GODOT_CONFIG in Godot's HTML template, so the earlier replacement shifts it.
    config_start = html.find(config_marker)
    if config_start < 0:
        raise RuntimeError("Godot Web export lost GODOT_CONFIG while renaming the JS runtime")
    config_start += len(config_marker)
    config_end = html.find(";", config_start)
    if config_end < 0:
        raise RuntimeError("Godot Web export has an unterminated GODOT_CONFIG after JS renaming")
    html = html[:config_start] + json.dumps(config, separators=(",", ":")) + html[config_end:]
    build_meta = f'<meta name="nullroom-build" content="{build_id.lower()}">'
    if '<meta name="nullroom-build"' in html:
        html = re.sub(r'<meta name="nullroom-build" content="[^"]*">', build_meta, html, count=1)
    elif "</head>" in html:
        html = html.replace("</head>", build_meta + "\n</head>", 1)
    else:
        raise RuntimeError("Godot Web export has no closing head tag for build metadata")
    HTML_PATH.write_text(html, encoding="utf-8")

    runtime_assets = (
        f"{asset_base}.js",
        f"{asset_base}.wasm",
        f"{asset_base}.pck",
        f"{asset_base}.audio.worklet.js",
        f"{asset_base}.audio.position.worklet.js",
    )
    manifest = {
        "build_id": build_id.lower(),
        "executable": asset_base,
        "main_pack": f"{asset_base}.pck",
        "javascript": f"{asset_base}.js",
        "webassembly": f"{asset_base}.wasm",
        "audio_worklet": f"{asset_base}.audio.worklet.js",
        "audio_position_worklet": f"{asset_base}.audio.position.worklet.js",
        "file_sizes": {
            filename: (build_dir / filename).stat().st_size
            for filename in runtime_assets
        },
    }
    (build_dir / "null-room-build.json").write_text(
        json.dumps(manifest, indent=2) + "\n",
        encoding="utf-8",
    )

    verified_html = HTML_PATH.read_text(encoding="utf-8")
    if config_marker not in verified_html:
        raise RuntimeError("Versioned Godot Web HTML lost GODOT_CONFIG")
    if f'src="{asset_base}.js"' not in verified_html and f"src='{asset_base}.js'" not in verified_html:
        raise RuntimeError("Versioned Godot Web HTML does not reference its renamed JS runtime")
    for suffix in (".audio.worklet.js", ".audio.position.worklet.js"):
        side_asset = build_dir / f"{asset_base}{suffix}"
        if not side_asset.is_file() or side_asset.stat().st_size == 0:
            raise RuntimeError(f"Versioned Godot Web export is missing {side_asset.name}")

    # The outer room shell also receives a build marker and versioned host script URL.
    root_html_path = Path("index.html")
    if root_html_path.is_file():
        root_html = root_html_path.read_text(encoding="utf-8")
        if '<meta name="nullroom-build"' in root_html:
            root_html = re.sub(r'<meta name="nullroom-build" content="[^"]*">', build_meta, root_html, count=1)
        elif "</head>" in root_html:
            root_html = root_html.replace("</head>", build_meta + "\n</head>", 1)

        host_script = f'<script src="godot/nullroom_godot_host.js?v={build_id.lower()}"></script>'
        host_script_legacy = '<script src="godot/nullroom_godot_host.js"></script>'
        if host_script_legacy in root_html:
            root_html = root_html.replace(host_script_legacy, host_script, 1)
        elif host_script not in root_html:
            raise RuntimeError("Could not version the outer room's Godot host bridge script")
        root_html_path.write_text(root_html, encoding="utf-8")

    print(f"Godot Web assets versioned: {asset_base}.js / .wasm / .pck")


if __name__ == "__main__":
    harden_canvas()
    expose_download_progress()
    expose_godot_audio_context()
    fix_web_sample_bus_append()
    version_engine_assets()

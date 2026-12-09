#!/usr/bin/env python3
"""Harden Godot Web touch input and resume its real AudioContext on trusted gestures."""

from pathlib import Path

HTML_PATH = Path("build/godot/index.html")
JS_PATH = Path("build/godot/index.js")
TOUCH_MARKER = "NULL_ROOM: keep multi-touch gestures inside the game canvas"
AUDIO_CONTEXT_MARKER = "globalThis.__NULLROOM_GODOT_AUDIO_CONTEXT=ctx;"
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
  let latestGameplayAudioState = null;
  const gameplayAudioMarker = () => {
    const state = latestGameplayAudioState;
    if (!state) return '';
    return '-a' + (state.ambient_playing === true ? '1' : '0') +
      '-k' + (state.clock_playing === true ? '1' : '0') +
      '-u' + (state.room_audio_unlocked === true ? '1' : '0') +
      '-m' + (state.master_bus_muted === true ? '1' : '0');
  };
  const publishAudioState = (context, status) => {
    window.__NULLROOM_GODOT_AUDIO_STATE = context.state;
    const marker = '#nr-audio-' + (status || context.state) + gameplayAudioMarker();
    if (window.location.hash !== marker) {
      window.history.replaceState(
        window.history.state,
        '',
        window.location.pathname + window.location.search + marker
      );
    }
  };
  window.addEventListener('nullroom-e2e-state', event => {
    latestGameplayAudioState = event.detail || null;
    const context = window.__NULLROOM_GODOT_AUDIO_CONTEXT;
    if (context) publishAudioState(context);
  });
  const unlockGodotAudio = () => {
    const context = window.__NULLROOM_GODOT_AUDIO_CONTEXT;
    if (!context) return;
    publishAudioState(context);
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
      publishAudioState(context, 'error');
      resumePending = false;
      return;
    }
    Promise.resolve(resumeResult).then(() => {
      publishAudioState(context);
    }).catch(error => {
      window.__NULLROOM_GODOT_AUDIO_UNLOCK_ERROR = String(error);
      publishAudioState(context, 'error');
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
\t\t\t\t\texpected: (GODOT_CONFIG.fileSizes['index.pck'] || 0) + (GODOT_CONFIG.fileSizes['index.wasm'] || 0),
\t\t\t\t\tupdatedAt: performance.now()
\t\t\t\t};
"""
        html = html.replace(needle, needle + injection, 1)
    if PROGRESS_MARKER not in html or "window.__NULLROOM_GODOT_LOAD_PROGRESS" not in html:
        raise RuntimeError("Failed to expose Godot Web download progress to the parent host")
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


if __name__ == "__main__":
    harden_canvas()
    expose_download_progress()
    expose_godot_audio_context()

/* NULL ROOM: Godot Web <-> legacy room host bridge.
 * Enable only after a real Godot Web export is deployed to /godot/index.html.
 */
(() => {
  'use strict';
  const CONFIG = Object.freeze({
    enabled: false,
    exportUrl: 'godot/index.html'
  });
  const stage = document.getElementById('stage');
  const legacyGame = document.getElementById('gameFrame');
  if (!stage || !legacyGame) return;

  let worldFrame = null;
  let worldReady = false;
  let worldVisible = false;

  function ensureWorldFrame() {
    if (worldFrame) return worldFrame;
    worldFrame = document.createElement('iframe');
    worldFrame.id = 'godotWorldFrame';
    worldFrame.title = 'NULL ROOM 3D 卧室';
    worldFrame.src = CONFIG.exportUrl;
    worldFrame.allow = 'fullscreen; autoplay';
    worldFrame.setAttribute('allowfullscreen', '');
    Object.assign(worldFrame.style, {
      display: 'none', position: 'absolute', inset: '0',
      width: '100%', height: '100%', border: '0',
      background: '#050609', zIndex: '3', pointerEvents: 'auto'
    });
    worldFrame.addEventListener('load', () => {
      worldReady = true;
      worldFrame.contentWindow.postMessage({
        type: 'nullroom-host-ready', version: 1
      }, '*');
    });
    stage.appendChild(worldFrame);
    return worldFrame;
  }

  function syncLegacyGameActive(active) {
    let moveMode = 'dpad';
    try { moveMode = localStorage.getItem('nullroom_move_mode') || 'dpad'; } catch (error) {}
    const payload = { type: 'nullroom-game-active', active: !!active, moveMode };
    const send = () => {
      try {
        if (legacyGame && legacyGame.contentWindow) {
          legacyGame.contentWindow.postMessage(payload, '*');
        }
      } catch (error) {}
    };
    send();
    if (active && legacyGame) {
      legacyGame.addEventListener('load', send, { once: true });
      window.setTimeout(send, 60);
    }
  }

  function showWorld() {
    if (!CONFIG.enabled) return;
    const frame = ensureWorldFrame();
    frame.style.display = 'block';
    legacyGame.style.display = 'none';
    const exit = document.getElementById('gameExit');
    if (exit) exit.style.display = 'none';
    worldVisible = true;
    syncLegacyGameActive(false);
    if (worldReady) frame.contentWindow.postMessage({
      type: 'nullroom-show-world', version: 1
    }, '*');
  }

  function openLegacyGame() {
    if (!CONFIG.enabled) return;
    if (worldFrame) worldFrame.style.display = 'none';
    legacyGame.style.display = 'block';
    const exit = document.getElementById('gameExit');
    if (exit) exit.style.display = 'block';
    worldVisible = false;
    // The root room listener updates gameScreen, audio state and the game iframe.
    window.dispatchEvent(new CustomEvent('nullroom:godot-game-open'));
  }

  window.addEventListener('message', event => {
    const data = event.data;
    if (!data || data.type !== 'nullroom-godot' || data.version !== 1) return;
    if (worldFrame && event.source !== worldFrame.contentWindow) return;
    if (data.action === 'computer') openLegacyGame();
    if (data.action === 'world-ready') {
      worldReady = true;
      if (!worldVisible) showWorld();
    }
  });

  window.addEventListener('nullroom:room-return', () => {
    if (CONFIG.enabled) showWorld();
  });

  window.NULLROOM_GODOT_HOST = Object.freeze({
    enabled: CONFIG.enabled,
    showWorld,
    openLegacyGame,
    getWorldFrame: () => worldFrame
  });

  // Deliberately opt-in: the existing 2D room remains untouched until the
  // Web export exists and has been tested on Android browsers.
  if (CONFIG.enabled) showWorld();
})();

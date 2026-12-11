/* NULL ROOM: Godot Web <-> legacy room host bridge. */
(() => {
  'use strict';

  // Title-page browser tests exercise the menu and opening dialogue without starting WebGL.
  const TITLE_TEST_MODE = new URLSearchParams(window.location.search).get('title-test') === '1';
  const CONFIG = Object.freeze({
    enabled: !TITLE_TEST_MODE,
    exportUrl: 'godot/index.html',
    startupTimeoutMs: 240000
  });
  const E2E_MODE = new URLSearchParams(window.location.search).get('e2e') === '1';
  const stage = document.getElementById('stage');
  const legacyGame = document.getElementById('gameFrame');
  if (!stage || !legacyGame) return;

  let worldFrame = null;
  let worldFrameLoaded = false;
  let worldReady = false;
  let worldVisible = false;
  let legacyReturnPending = false;
  let worldError = '';
  let launchError = '';
  let readyTimeout = 0;
  let e2eState = null;
  let startupStage = '等待创建 3D iframe';
  let startupElapsedMs = 0;

  function readStartupDiagnostics() {
    const details = ['阶段=' + startupStage + (startupElapsedMs > 0 ? ' (' + (startupElapsedMs / 1000).toFixed(1) + 's)' : '')];
    if (!worldFrame) return details.join('；');
    try {
      const child = worldFrame.contentWindow;
      const doc = worldFrame.contentDocument;
      if (!child || !doc) return details.join('；') + '；iframe 文档不可读';
      details.push('iframe=' + doc.readyState + (worldFrameLoaded ? '/load' : '/未触发 load'));
      const notice = doc.getElementById('status-notice');
      if (notice && notice.textContent.trim()) details.push('Godot 提示=' + notice.textContent.trim().replace(/\\s+/g, ' ').slice(0, 130));
      const progress = child.__NULLROOM_GODOT_LOAD_PROGRESS;
      if (progress && Number.isFinite(Number(progress.current))) {
        const current = Math.max(0, Number(progress.current));
        const total = Math.max(0, Number(progress.total || 0));
        const expected = Math.max(0, Number(progress.expected || 0));
        const comparison = total > 0 ? total : expected;
        details.push('Web 下载=' + (current / 1048576).toFixed(1) + ' MiB' + (comparison > 0 ? '/' + (comparison / 1048576).toFixed(1) + ' MiB' : ''));
      } else details.push('Web 下载进度尚未报告');
      const resources = child.performance.getEntriesByType('resource');
      const describe = suffix => {
        const entry = resources.filter(item => item.name.endsWith(suffix)).slice(-1)[0];
        return entry ? Math.round((entry.transferSize || entry.decodedBodySize || 0) / 1048576) + ' MiB/' + (entry.duration / 1000).toFixed(1) + 's' : '暂无完成记录';
      };
      details.push('PCK=' + describe('.pck'));
      details.push('WASM=' + describe('.wasm'));
    } catch (error) { details.push('诊断读取失败=' + String(error).slice(0, 90)); }
    return details.join('；').slice(0, 460);
  }

  function publishWorldProgress() {
    const loadProgress = worldFrame && worldFrame.contentWindow ? worldFrame.contentWindow.__NULLROOM_GODOT_LOAD_PROGRESS || null : null;
    window.dispatchEvent(new CustomEvent('nullroom:godot-world-progress', {
      detail: { stage: startupStage, elapsedMs: startupElapsedMs, loadProgress }
    }));
  }

  function reportWorldFailure(message) {
    worldError = String(message || 'Godot Web could not start').slice(0, 500);
    worldReady = false;
    worldVisible = false;
    if (readyTimeout) {
      window.clearTimeout(readyTimeout);
      readyTimeout = 0;
    }
    if (worldFrame) worldFrame.style.display = 'none';
    const exit = document.getElementById('gameExit');
    if (exit) exit.style.display = 'none';
    console.error('[NULL ROOM] 3D world failed:', worldError);
    window.dispatchEvent(new CustomEvent('nullroom:godot-world-error', { detail: worldError }));
  }

  function inspectWorldStartup(frame = worldFrame) {
    if (!frame || frame !== worldFrame || worldReady || worldError) return;
    try {
      const child = worldFrame.contentWindow;
      const doc = child.document;
      const notice = doc.getElementById('status-notice');
      if (notice && notice.textContent.trim() && window.getComputedStyle(notice).display !== 'none') {
        reportWorldFailure(notice.textContent.trim() + '；' + readStartupDiagnostics());
        return;
      }
      const titleStatus = document.getElementById('titleLoading');
      const progress = child.__NULLROOM_GODOT_LOAD_PROGRESS;
      if (titleStatus && titleStatus.classList.contains('show')) {
        if (progress && Number(progress.current) > 0) {
          const current = Math.max(0, Number(progress.current));
          const reportedTotal = Math.max(0, Number(progress.total || 0));
          const expectedTotal = Math.max(0, Number(progress.expected || 0));
          const comparisonTotal = reportedTotal > 0 ? reportedTotal : expectedTotal;
          const percent = comparisonTotal > 0 ? Math.min(100, Math.round(current / comparisonTotal * 100)) : 0;
          const totalText = comparisonTotal > 0 ? ' / ' + (comparisonTotal / 1048576).toFixed(1) + ' MiB' + (reportedTotal > 0 ? '' : '（估算）') : '';
          titleStatus.textContent = '正在下载卧室资源：' + percent + '%（' + (current / 1048576).toFixed(1) + ' MiB' + totalText + '）';
        } else if (startupStage !== '等待创建 3D iframe') {
          titleStatus.textContent = '正在初始化卧室：' + startupStage;
        }
      }
      publishWorldProgress();
    } catch (error) {
      // Cross-origin access is not expected for the same-origin Pages deployment.
    }
    window.setTimeout(() => inspectWorldStartup(frame), 1000);
  }

  function syncLegacyGameActive(active) {
    let moveMode = 'dpad';
    try { moveMode = localStorage.getItem('nullroom_move_mode') || 'dpad'; } catch (error) {}
    const payload = { type: 'nullroom-game-active', active: !!active, moveMode };
    const send = () => {
      try {
        if (legacyGame && legacyGame.contentWindow) {
          legacyGame.contentWindow.postMessage(payload, window.location.origin);
        }
      } catch (error) {}
    };
    send();
    if (active && legacyGame) {
      legacyGame.addEventListener('load', send, { once: true });
      window.setTimeout(send, 60);
    }
  }

  function ensureWorldFrame() {
    if (worldFrame) return worldFrame;
    const frame = document.createElement('iframe');
    worldFrame = frame;
    frame.inert = true;
    worldFrame.id = 'godotWorldFrame';
    worldFrame.title = 'NULL ROOM 3D 卧室';
    const worldUrl = new URL(CONFIG.exportUrl, window.location.href);
    const buildMeta = document.querySelector('meta[name="nullroom-build"]');
    const buildId = buildMeta?.content || new URLSearchParams(window.location.search).get('build') || '';
    if (buildId) worldUrl.searchParams.set('build', buildId);
    if (E2E_MODE) worldUrl.searchParams.set('e2e', '1');
    worldFrame.src = worldUrl.toString();
    worldFrame.allow = 'fullscreen; autoplay; gamepad';
    worldFrame.setAttribute('allowfullscreen', '');
    Object.assign(worldFrame.style, {
      display: 'none', position: 'absolute', inset: '0',
      width: '100%', height: '100%', border: '0',
      background: '#050609', zIndex: '3', pointerEvents: 'auto'
    });
    worldFrame.addEventListener('load', () => {
      if (frame !== worldFrame || worldError) return;
      worldFrameLoaded = true;
      if (worldFrame.contentWindow) {
        if (startupStage === '等待创建 3D iframe') startupStage = 'Godot 网页已载入，等待资源下载';
        worldFrame.contentWindow.postMessage({
          type: 'nullroom-host-ready', version: 1
        }, window.location.origin);
      }
      inspectWorldStartup(frame);
      if (worldReady && worldVisible) {
        worldFrame.contentWindow.postMessage({
          type: 'nullroom-show-world', version: 1
        }, window.location.origin);
      }
    });
    worldFrame.addEventListener('error', () => {
      if (frame === worldFrame) reportWorldFailure('Unable to load ' + worldUrl.pathname);
    });
    stage.appendChild(worldFrame);
    readyTimeout = window.setTimeout(() => {
      if (frame === worldFrame && !worldReady && !worldError) {
        reportWorldFailure('3D 房间启动超时（240 秒）。' + readStartupDiagnostics());
      }
    }, CONFIG.startupTimeoutMs);
    return worldFrame;
  }

  function resetFailedWorld() {
    if (!worldError) return false;
    worldFrame?.remove();
    worldFrame = null;
    if (readyTimeout) window.clearTimeout(readyTimeout);
    readyTimeout = 0;
    worldFrameLoaded = false;
    worldReady = false;
    worldVisible = false;
    worldError = '';
    launchError = '';
    e2eState = null;
    startupStage = '等待创建 3D iframe';
    startupElapsedMs = 0;
    return true;
  }

  function setWorldGameAudio(active) {
    try {
      if (worldFrame?.contentWindow) worldFrame.contentWindow.__NULLROOM_MINIGAME_AUDIO_ACTIVE = !!active;
    } catch (error) {}
  }

  function showWorld() {
    if (!CONFIG.enabled || worldError) return false;
    const frame = ensureWorldFrame();
    frame.style.display = 'block';
    frame.style.visibility = 'visible';
    frame.style.pointerEvents = 'auto';
    frame.inert = !worldReady || !!window.DialogueBox?.isActive();
    legacyGame.style.display = 'none';
    const exit = document.getElementById('gameExit');
    if (exit) exit.style.display = 'none';
    setWorldGameAudio(false);
    worldVisible = true;
    if (legacyReturnPending) {
      legacyReturnPending = false;
      try {
        if (frame.contentWindow) {
          frame.contentWindow.__NULLROOM_HOST_RETURNED_FROM_LEGACY = true;
          frame.contentWindow.focus();
        }
      } catch (error) {}
    }
    const legacyRoom = window.NULLROOM_LEGACY_ROOM;
    if (legacyRoom && typeof legacyRoom.setHostAudioMuted === 'function') {
      legacyRoom.setHostAudioMuted(true);
    }
    syncLegacyGameActive(false);
    if (worldReady && frame.contentWindow) {
      frame.contentWindow.postMessage({
        type: 'nullroom-show-world', version: 1
      }, window.location.origin);
    }
    return true;
  }

  function setStoryInteraction(active) {
    if (!worldFrame || !worldVisible || !worldReady) return false;
    worldFrame.inert = !!active;
    if (!active) {
      try { worldFrame.contentWindow?.focus(); } catch (error) {}
    }
    return true;
  }

  function setSideRoomVisible(active) {
    if (!CONFIG.enabled || !worldReady || !worldFrame) return false;
    if (!active) return showWorld();
    worldFrame.style.visibility = 'hidden';
    worldFrame.style.pointerEvents = 'none';
    worldFrame.inert = true;
    worldVisible = false;
    setWorldGameAudio(true);
    window.NULLROOM_LEGACY_ROOM?.setHostAudioMuted(false);
    window.focus();
    return true;
  }

  function openLegacyGame() {
    if (!CONFIG.enabled || !worldReady || worldError || !worldFrame) {
      launchError = worldError || '3D world is not ready yet';
      return false;
    }
    if (legacyReturnPending) return true;
    setWorldGameAudio(true);
    const legacyRoom = window.NULLROOM_LEGACY_ROOM;
    if (legacyRoom && typeof legacyRoom.openGame === 'function') {
      let opened = false;
      try { opened = legacyRoom.openGame(); } catch (error) {}
      if (!opened) {
        setWorldGameAudio(false);
        launchError = 'Legacy game host rejected the launch request';
        return false;
      }
    } else {
      window.dispatchEvent(new CustomEvent('nullroom:godot-game-open'));
    }
    legacyReturnPending = true;
    // Keep the Godot document alive while DARK RUINS is in front. Removing it
    // from layout with display:none can suspend WebGL/rAF on mobile browsers,
    // leaving the computer desktop stale when the player returns.
    worldFrame.style.display = 'block';
    worldFrame.style.visibility = 'hidden';
    worldFrame.style.pointerEvents = 'none';
    worldFrame.inert = true;
    legacyGame.style.display = 'block';
    const exit = document.getElementById('gameExit');
    if (exit) exit.style.display = 'block';
    worldVisible = false;
    launchError = '';
    return true;
  }

  window.addEventListener('message', event => {
    if (event.origin !== window.location.origin) return;
    const data = event.data;
    if (!data || data.version !== 1 || !worldFrame || event.source !== worldFrame.contentWindow) return;

    if (data.type === 'nullroom-e2e-state' && E2E_MODE) {
      e2eState = data.detail || null;
      return;
    }
    if (data.type !== 'nullroom-godot' || worldError) return;

    if (data.action === 'startup-stage') {
      startupStage = String(data.detail || 'Godot 正在初始化').slice(0, 120);
      startupElapsedMs = Number(data.elapsed_ms || startupElapsedMs);
      publishWorldProgress();
      return;
    }
    if (data.action === 'world-ready') {
      startupStage = '3D 世界已就绪';
      startupElapsedMs = Number(data.elapsed_ms || startupElapsedMs);
      publishWorldProgress();
      worldReady = true;
      worldFrame.inert = false;
      worldError = '';
      if (readyTimeout) {
        window.clearTimeout(readyTimeout);
        readyTimeout = 0;
      }
      if (worldFrameLoaded && worldFrame.contentWindow) {
        worldFrame.contentWindow.postMessage({
          type: 'nullroom-show-world', version: 1
        }, window.location.origin);
      }
      if (!worldVisible) showWorld();
      window.dispatchEvent(new CustomEvent('nullroom:godot-world-ready'));
    } else if (data.action === 'world-error') {
      reportWorldFailure(data.detail || 'Godot Web reported a startup error');
    } else if (data.action === 'computer') {
      openLegacyGame();
    }
  });

  window.addEventListener('nullroom:room-return', () => {
    if (CONFIG.enabled) showWorld();
  });

  window.NULLROOM_GODOT_HOST = Object.freeze({
    get enabled() { return CONFIG.enabled; },
    get ready() { return worldReady && !worldError; },
    showWorld,
    resetFailedWorld,
    setStoryInteraction,
    setSideRoomVisible,
    openLegacyGame,
    getWorldFrame: () => worldFrame,
    getStatus: () => ({
      enabled: CONFIG.enabled,
      frameLoaded: worldFrameLoaded,
      ready: worldReady && !worldError,
      visible: worldVisible,
      worldError,
      launchError,
      startupStage,
      startupElapsedMs,
      startupDiagnostics: readStartupDiagnostics(),
      loadProgress: worldFrame && worldFrame.contentWindow ? worldFrame.contentWindow.__NULLROOM_GODOT_LOAD_PROGRESS || null : null,
      e2eState
    })
  });

  // The title shell starts the 3D iframe after Continue / New Game is selected.
})();

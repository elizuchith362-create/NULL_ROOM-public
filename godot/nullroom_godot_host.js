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

  function publishHostUrlState() {
    if (!E2E_MODE) return;
    const state = e2eState;
    const hostMarker = '-h' + (worldReady && !worldError ? '1' : '0') +
      '-v' + (worldVisible ? '1' : '0') +
      '-e' + (state && state.e2e_enabled === true ? '1' : '0');
    let marker = '#nr-host' + hostMarker;
    if (
      state &&
      typeof state.computer_panel_visible === 'boolean' &&
      typeof state.player_seated === 'boolean' &&
      typeof state.computer_transition_active === 'boolean' &&
      typeof state.chair_stowed === 'boolean'
    ) {
      const targetMarker = state.look_target === 'WindowInteraction' ? '-w1' :
        state.look_target === 'WardrobeInteraction' ? '-r1' :
        state.look_target ? '-x1' : '-x0';
      marker = '#nr-e2e-p' + (state.computer_panel_visible ? '1' : '0') +
        '-s' + (state.player_seated ? '1' : '0') +
        '-t' + (state.computer_transition_active ? '1' : '0') +
        '-c' + (state.chair_stowed ? '1' : '0') + targetMarker + hostMarker;
    }
    if (window.location.hash !== marker) {
      window.history.replaceState(
        window.history.state,
        '',
        window.location.pathname + window.location.search + marker
      );
    }
  }

  function readStartupDiagnostics() {
    const details = [];
    details.push('阶段=' + startupStage + (startupElapsedMs > 0 ? ' (' + (startupElapsedMs / 1000).toFixed(1) + 's)' : ''));
    if (!worldFrame) return details.join('；');
    try {
      const child = worldFrame.contentWindow;
      const doc = worldFrame.contentDocument;
      if (!child || !doc) return details.join('；') + '；iframe 文档不可读';
      details.push('iframe=' + doc.readyState + (worldFrameLoaded ? '/load' : '/未触发 load'));
      const progress = doc.getElementById('status-progress');
      const notice = doc.getElementById('status-notice');
      const overlay = doc.getElementById('status');
      if (progress) {
        const max = Number(progress.max || 0);
        const value = Number(progress.value || 0);
        details.push('Godot 进度=' + (max > 0 ? value + '/' + max + ' (' + Math.round(value / max * 100) + '%)' : '初始化中/未提供数值'));
      }
      if (notice && notice.textContent.trim()) {
        details.push('Godot 提示=' + notice.textContent.trim().replace(/\s+/g, ' ').slice(0, 180));
      } else if (overlay) {
        details.push('Godot 状态层=' + child.getComputedStyle(overlay).visibility + '/' + child.getComputedStyle(overlay).display);
      }
      const loadProgress = child.__NULLROOM_GODOT_LOAD_PROGRESS;
      if (loadProgress && Number.isFinite(Number(loadProgress.current))) {
        const receivedMiB = Math.max(0, Number(loadProgress.current)) / 1048576;
        const reportedTotal = Math.max(0, Number(loadProgress.total || 0));
        const expectedTotal = Math.max(0, Number(loadProgress.expected || 0));
        const comparisonTotal = reportedTotal > 0 ? reportedTotal : expectedTotal;
        const progressAge = Math.max(0, (child.performance.now() - Number(loadProgress.updatedAt || 0)) / 1000);
        const totalText = comparisonTotal > 0
          ? ' / ' + (comparisonTotal / 1048576).toFixed(1) + ' MiB' + (reportedTotal > 0 ? '' : '（估算）')
          : '';
        details.push('Web 下载进度=' + receivedMiB.toFixed(1) + ' MiB' + totalText + '；最近更新 ' + progressAge.toFixed(1) + 's 前');
      } else {
        details.push('Web 下载进度=Godot 尚未开始报告');
      }
      const pck = child.performance.getEntriesByType('resource')
        .filter(entry => entry.name.includes('/godot/index.pck') || entry.name.endsWith('/index.pck'))
        .slice(-1)[0];
      const wasm = child.performance.getEntriesByType('resource')
        .filter(entry => entry.name.endsWith('/index.wasm'))
        .slice(-1)[0];
      const describe = entry => entry
        ? Math.round((entry.transferSize || entry.decodedBodySize || 0) / 1048576) + ' MiB/' + (entry.duration / 1000).toFixed(1) + 's'
        : '暂无完成记录';
      details.push('PCK=' + describe(pck));
      details.push('WASM=' + describe(wasm));
    } catch (error) {
      details.push('诊断读取失败=' + String(error).slice(0, 120));
    }
    return details.join('；');
  }

  function reportWorldFailure(message) {
    worldError = String(message || 'Godot Web could not start').slice(0, 500);
    worldReady = false;
    worldVisible = false;
    publishHostUrlState();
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

  function inspectWorldStartup() {
    if (!worldFrame || worldReady || worldError) return;
    try {
      const child = worldFrame.contentWindow;
      const progress = child && child.__NULLROOM_GODOT_LOAD_PROGRESS;
      const loadingNotice = document.getElementById('titleLoading');
      if (progress && loadingNotice && loadingNotice.classList.contains('show')) {
        const current = Math.max(0, Number(progress.current || 0));
        const reportedTotal = Math.max(0, Number(progress.total || 0));
        const expectedTotal = Math.max(0, Number(progress.expected || 0));
        const total = reportedTotal > 0 ? reportedTotal : expectedTotal;
        const currentMiB = (current / 1048576).toFixed(1);
        const totalMiB = total > 0 ? (total / 1048576).toFixed(1) : '';
        const percent = reportedTotal > 0 ? '（' + Math.min(100, Math.round(current / reportedTotal * 100)) + '%）' : '（估算）';
        loadingNotice.textContent = total > 0
          ? '正在加载 3D 卧室：' + currentMiB + ' / ' + totalMiB + ' MiB ' + percent
          : '正在加载 3D 卧室：已下载 ' + currentMiB + ' MiB';
      }
      const notice = child.document.getElementById('status-notice');
      if (notice && notice.textContent.trim() && window.getComputedStyle(notice).display !== 'none') {
        reportWorldFailure(notice.textContent.trim());
        return;
      }
    } catch (error) {
      // Cross-origin access is not expected for the same-origin Pages deployment.
    }
    window.setTimeout(inspectWorldStartup, 1000);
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
    worldFrame = document.createElement('iframe');
    worldFrame.id = 'godotWorldFrame';
    worldFrame.title = 'NULL ROOM 3D 卧室';
    const worldUrl = new URL(CONFIG.exportUrl, window.location.href);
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
      worldFrameLoaded = true;
      if (startupStage === '等待创建 3D iframe') startupStage = 'Godot HTML 已载入，等待 WebAssembly/PCK';
      if (worldFrame.contentWindow) {
        // Pass E2E mode as an explicit same-origin handshake as well as a URL
        // query parameter. This avoids losing the test flag across embedded
        // Web exports and keeps the production default strictly disabled.
        if (E2E_MODE) worldFrame.contentWindow.__NULLROOM_E2E_HOST_ENABLED = true;
        worldFrame.contentWindow.postMessage({
          type: 'nullroom-host-ready', version: 1, e2e: E2E_MODE
        }, window.location.origin);
      }
      inspectWorldStartup();
      if (worldReady && worldVisible) {
        worldFrame.contentWindow.postMessage({
          type: 'nullroom-show-world', version: 1
        }, window.location.origin);
      }
    });
    worldFrame.addEventListener('error', () => {
      reportWorldFailure('Unable to load ' + worldUrl.pathname);
    });
    stage.appendChild(worldFrame);
    readyTimeout = window.setTimeout(() => {
      if (!worldReady && !worldError) {
        reportWorldFailure('3D 房间启动超时（240 秒）。' + readStartupDiagnostics());
      }
    }, CONFIG.startupTimeoutMs);
    return worldFrame;
  }

  function showWorld() {
    if (!CONFIG.enabled || worldError) return false;
    const frame = ensureWorldFrame();
    frame.style.display = 'block';
    frame.style.visibility = 'visible';
    frame.style.pointerEvents = 'auto';
    legacyGame.style.display = 'none';
    const exit = document.getElementById('gameExit');
    if (exit) exit.style.display = 'none';
    worldVisible = true;
    publishHostUrlState();
    if (legacyReturnPending) {
      legacyReturnPending = false;
      try {
        if (frame.contentWindow) {
          frame.contentWindow.postMessage({
            type: 'nullroom-host-return', version: 1
          }, window.location.origin);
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

  function openLegacyGame() {
    if (!CONFIG.enabled || !worldReady || worldError || !worldFrame) {
      launchError = worldError || '3D world is not ready yet';
      return false;
    }
    const legacyRoom = window.NULLROOM_LEGACY_ROOM;
    if (legacyRoom && typeof legacyRoom.openGame === 'function') {
      if (!legacyRoom.openGame()) {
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
    legacyGame.style.display = 'block';
    const exit = document.getElementById('gameExit');
    if (exit) exit.style.display = 'block';
    worldVisible = false;
    launchError = '';
    publishHostUrlState();
    return true;
  }

  window.addEventListener('message', event => {
    if (event.origin !== window.location.origin) return;
    const data = event.data;
    if (!data || data.version !== 1 || !worldFrame || event.source !== worldFrame.contentWindow) return;

    if (data.type === 'nullroom-e2e-state' && E2E_MODE) {
      e2eState = data.detail || null;
      // Forward the iframe telemetry to page-level browser regression listeners.
      window.dispatchEvent(new CustomEvent('nullroom-e2e-state', { detail: e2eState }));
      publishHostUrlState();
      return;
    }
    if (data.type !== 'nullroom-godot') return;

    if (data.action === 'startup-stage') {
      startupStage = String(data.detail || 'Godot 正在初始化');
      startupElapsedMs = Number(data.elapsed_ms || 0);
      return;
    }
    if (data.action === 'world-ready') {
      startupStage = '3D 世界已就绪';
      startupElapsedMs = Number(data.elapsed_ms || startupElapsedMs);
      worldReady = true;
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
      publishHostUrlState();
      window.dispatchEvent(new CustomEvent('nullroom:godot-world-ready'));
    } else if (data.action === 'world-error') {
      reportWorldFailure(data.detail || 'Godot Web reported a startup error');
    } else if (data.action === 'computer') {
      openLegacyGame();
    }
  });

  window.addEventListener('nullroom:room-return', () => {
    // The player is returning from DARK RUINS to the already loaded 3D room.
    // Re-show the existing WebGL iframe and notify Godot to restore the seated
    // computer session. Do not create a room if this event fires on the title.
    if (worldFrame && worldReady && !worldError) showWorld();
  });

  let e2eCommandSequence = 0;

  function sendE2ECommand(command) {
    if (!E2E_MODE || !worldFrame || typeof command !== 'string') return '';
    const token = 'nullroom-e2e-' + (++e2eCommandSequence);
    try {
      // Never read or mutate globals on the WebGL iframe from the parent.
      // Chromium can block those cross-frame accesses after the iframe returns
      // from the legacy game. postMessage is asynchronous and origin-checked.
      worldFrame.contentWindow.postMessage({
        type: 'nullroom-e2e-command',
        version: 1,
        command,
        token
      }, window.location.origin);
      return token;
    } catch (error) {
      console.error('[NULL ROOM] Failed to send E2E command:', error);
      return '';
    }
  }

  window.NULLROOM_GODOT_HOST = Object.freeze({
    get enabled() { return CONFIG.enabled; },
    get ready() { return worldReady && !worldError; },
    showWorld,
    openLegacyGame,
    sendE2ECommand,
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
      loadProgress: worldFrame?.contentWindow?.__NULLROOM_GODOT_LOAD_PROGRESS || null,
      e2eState
    })
  });

  // Do not create the 3D iframe behind an idle title screen. The title
  // shell calls showWorld() only after Continue or New Game is selected.
})();

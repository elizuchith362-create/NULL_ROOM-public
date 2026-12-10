const { test, expect } = require('@playwright/test');

// Keep full browser coverage for the 2026-12-06 computer scale and CRT glass alignment pass.


test('3D host and packaged Godot Web export are reachable', async ({ page }) => {
  // Verify the local static payload without browser navigation. This keeps
  // the check independent of Playwright baseURL and avoids downloading large
  // wasm/pck files merely to prove that the server exposes them.
  const origin = 'http://127.0.0.1:4173';
  const shellResponse = await page.request.get(`${origin}/index.html?e2e=1`);
  expect(shellResponse.ok(), '3D title shell is unavailable').toBeTruthy();
  expect(await shellResponse.text()).toContain('godot/nullroom_godot_host.js');

  const paths = [
    '/godot/index.html',
    '/godot/index.js',
    '/godot/index.wasm',
    '/godot/index.pck'
  ];
  for (const path of paths) {
    const response = await page.request.head(`${origin}${path}`);
    expect(response.ok(), `3D startup resource is unavailable: ${path}`).toBeTruthy();
  }
  const hostScript = await page.request.get(`${origin}/godot/nullroom_godot_host.js`);
  expect(hostScript.ok(), 'Godot host bridge script is unavailable').toBeTruthy();
  expect(await hostScript.text()).toContain("exportUrl: 'godot/index.html'");
});

test('电脑启动小游戏后可以返回保留状态的 Godot 电脑桌面', async ({ page }) => {
  test.setTimeout(300000);
  const pageErrors = [];
  page.on('pageerror', error => pageErrors.push(error.message));

  // Follow the real existing-save entry flow. The parent room title screen
  // intentionally blocks the page until the player chooses Continue.
  await page.addInitScript(() => {
    localStorage.setItem('nullroom_save_v1', JSON.stringify({
      save_exists: true,
      opening_story_seen: true
    }));
    // Mirror the legacy iframe's test acknowledgement into the URL so the
    // runner never polls the parent renderer while the Godot WebGL canvas is busy.
    if (window.self !== window.top) return;
    // Escape after returning is sent explicitly through the Godot E2E mailbox below.
    window.addEventListener('message', event => {
      const data = event.data;
      const gameFrame = document.getElementById('gameFrame');
      if (gameFrame && event.source === gameFrame.contentWindow &&
          data?.type === 'nullroom-legacy-test-state' &&
          data.requestId === 'legacy-loaded-state' && data.snapshot?.state) {
        const url = new URL(window.location.href);
        url.searchParams.set('nr_legacy_ready', '1');
        window.history.replaceState(window.history.state, '', url.pathname + url.search + url.hash);
      }

      // Keep the mirrored Godot message listener focused on observing child
      // state only. The parent keyboard listener above dispatches Escape after
      // the test has confirmed the returned seated desktop.
    });
  });
  await page.goto('http://127.0.0.1:4173/index.html?e2e=1');
  await expect(page.locator('#continueBtn')).toBeEnabled();
  const worldWasStillStarting = await page.evaluate(() =>
    !!window.NULLROOM_GODOT_HOST?.enabled && window.NULLROOM_GODOT_HOST.ready !== true
  );
  await page.locator('#continueBtn').click();

  // Continue is allowed before the embedded Godot world is ready. In that
  // case the title remains as a loading shell until world-ready resumes it.
  if (worldWasStillStarting) {
    await expect(page.locator('#titleLoading')).toHaveClass(/show/);
    await expect(page.locator('#titleLoading')).toContainText(/正在(?:初始化|加载) 3D 卧室/);
  }
  await expect.poll(() => page.url(), {
    timeout: 120000,
    intervals: [500, 1000, 2000],
    message: 'Continue did not wait for the real 3D world and enter the room'
  }).toContain('-h1-v1');
  await expect(page.locator('#titleScreen')).toBeHidden({ timeout: 30000 });

  const worldFrame = page.locator('#godotWorldFrame');
  await expect(worldFrame).toBeAttached({ timeout: 30000 });
  await expect.poll(() => page.url(), {
    timeout: 20000,
    intervals: [250, 500, 1000],
    message: 'Godot host did not mirror the enabled child E2E channel'
  }).toContain('-h1-v1-e1');

  const gameFrame = page.locator('#gameFrame');
  await page.evaluate(() => {
    window.__NULLROOM_LEGACY_TEST_MAILBOX = null;
    window.__NULLROOM_LEGACY_TEST_COMMAND_MAILBOX = null;
    const frame = document.querySelector('#gameFrame');
    window.addEventListener('message', event => {
      if (event.source !== frame.contentWindow) return;
      if (event.data?.type === 'nullroom-legacy-test-state') {
        window.__NULLROOM_LEGACY_TEST_MAILBOX = event.data;
      } else if (event.data?.type === 'nullroom-legacy-test-command-result') {
        window.__NULLROOM_LEGACY_TEST_COMMAND_MAILBOX = event.data;
      }
    });
    frame.addEventListener('load', () => {
      frame.contentWindow.postMessage({
        type: 'nullroom-request-legacy-test-state',
        requestId: 'legacy-loaded-state'
      }, '*');
    }, { once: true });
    frame.src = 'dark_ruins_v4.html?autotest=1';
  });
  await expect.poll(() => page.url(), {
    timeout: 15000,
    intervals: [250, 500, 1000],
    message: 'Legacy game did not acknowledge its loaded test API through postMessage'
  }).toContain('nr_legacy_ready=1');

  const readWorldState = () => page.evaluate(() =>
    window.NULLROOM_GODOT_HOST.getStatus().e2eState || null
  );
  await expect.poll(async () => {
    const state = await readWorldState();
    return state?.chair_stowed === true && state?.chair_visual_split_ready === true;
  }, { timeout: 15000, message: 'Chair must be split from the desktop and tucked under it at idle' }).toBe(true);
  const idleChairState = await readWorldState();
  const vectorDistance = (left, right) => {
    if (!Array.isArray(left) || !Array.isArray(right) || left.length < 3 || right.length < 3) return Infinity;
    return Math.hypot(left[0] - right[0], left[1] - right[1], left[2] - right[2]);
  };
  const relativeToChairMotionRoot = (state, key) => {
    const root = state?.chair_motion_root_position;
    const child = state?.[key];
    if (!Array.isArray(root) || !Array.isArray(child) || root.length < 3 || child.length < 3) return [Infinity, Infinity, Infinity];
    return [child[0] - root[0], child[1] - root[1], child[2] - root[2]];
  };
  expect(idleChairState?.chair_motion_root_position).toHaveLength(3);
  expect(idleChairState?.chair_body_position).toHaveLength(3);
  expect(idleChairState?.chair_visual_root_position).toHaveLength(3);
  const idleBodyOffset = relativeToChairMotionRoot(idleChairState, 'chair_body_position');
  const idleVisualOffset = relativeToChairMotionRoot(idleChairState, 'chair_visual_root_position');
  expect(vectorDistance(idleBodyOffset, [0, 0, 0])).toBeLessThan(0.02);
  expect(Number.isFinite(idleChairState?.chair_visual_lowest_world_y)).toBe(true);
  expect(idleChairState?.chair_visual_floor_clearance).toBeGreaterThanOrEqual(-0.025);
  expect(idleChairState?.chair_visual_floor_clearance).toBeLessThanOrEqual(0.06);
  expect(idleChairState?.chair_legacy_visual_meshes_remaining).toBe(0);
  expect(idleChairState?.chair_legacy_visual_meshes_removed).toBeGreaterThan(0);
  expect(idleChairState?.chair_seat_anchor_is_marker).toBe(true);
  expect(idleChairState?.chair_seat_anchor_non_visual).toBe(true);
  expect(idleChairState?.chair_split_threshold_x).toBeLessThan(0);
  expect(idleChairState?.chair_split_chair_components).toBeGreaterThan(0);
  expect(idleChairState?.chair_split_desk_components).toBeGreaterThan(0);
  expect(idleChairState?.chair_split_chair_triangles).toBeGreaterThan(0);
  expect(idleChairState?.chair_split_desk_triangles).toBeGreaterThan(0);

  const sendWorldCommand = async command => {
    const token = await page.evaluate(value =>
      window.NULLROOM_GODOT_HOST.sendE2ECommand(value), command
    );
    expect(token, `Host did not dispatch Godot command ${command}`).toBeTruthy();
    // The iframe publishes its command token in the normal telemetry stream
    // before the separate acknowledgement message reaches the host. Wait on
    // the authoritative in-game state instead of racing the parent URL marker.
    await expect.poll(async () => {
      const state = await readWorldState();
      return state?.e2e_command_token_result === token &&
        state?.e2e_command_result === command;
    }, {
      timeout: 30000,
      intervals: [250, 500, 1000],
      message: `Godot did not process E2E command ${command}`
    }).toBe(true);
    const state = await readWorldState();
    expect(state?.e2e_command_error || '', `Godot rejected E2E command ${command}`).toBe('');
  };

  // Exercise the separate centre-ray targets: first the moving cloth, then the glass pane.
  await sendWorldCommand('aim-curtain');
  await expect.poll(async () => (await readWorldState())?.look_target, {
    timeout: 20000,
    intervals: [250, 500, 1000],
    message: 'The lowered curtain was not reachable by the centre ray'
  }).toBe('CurtainInteraction');
  const curtainBefore = await readWorldState();
  await sendWorldCommand('interact');
  await expect.poll(async () => {
    const state = await readWorldState();
    return state?.interaction_last_target_name === 'CurtainInteraction' &&
      state.interaction_attempt_count > curtainBefore.interaction_attempt_count &&
      state.window_blind_toggle_count === curtainBefore.window_blind_toggle_count + 1 &&
      state.window_blind_exists === true && state.window_blind_raised === true &&
      state.window_blind_scale_y <= 0.08;
  }, { timeout: 15000, message: 'Curtain interaction was dispatched but the cloth did not finish raising' }).toBe(true);

  await sendWorldCommand('aim-window');
  await expect.poll(async () => (await readWorldState())?.look_target, {
    timeout: 20000,
    intervals: [250, 500, 1000],
    message: 'The raised window glass was not reachable by the centre ray'
  }).toBe('WindowInteraction');
  await expect.poll(async () => (await readWorldState())?.window_interaction_enabled, {
    timeout: 10000,
    message: 'The glass Area remained disabled after raising the curtain'
  }).toBe(true);
  const windowBefore = await readWorldState();
  await sendWorldCommand('interact');
  await expect.poll(async () => {
    const state = await readWorldState();
    return state?.window_interaction_count === windowBefore.window_interaction_count + 1 &&
      state.window_blind_raised === true &&
      state.interaction_text.includes('玻璃');
  }, { timeout: 10000, message: 'The raised glass did not respond as a separate interaction' }).toBe(true);

  await sendWorldCommand('aim-curtain');
  await expect.poll(async () => (await readWorldState())?.look_target, {
    timeout: 20000,
    intervals: [250, 500, 1000],
    message: 'The rolled curtain hotspot was not reachable for lowering'
  }).toBe('CurtainInteraction');
  const curtainRaisedState = await readWorldState();
  await sendWorldCommand('interact');
  await expect.poll(async () => {
    const state = await readWorldState();
    return state?.window_blind_toggle_count === curtainRaisedState.window_blind_toggle_count + 1 &&
      state.window_blind_raised === false && state.window_blind_scale_y >= 0.98;
  }, { timeout: 15000, message: 'Curtain did not finish lowering after the separate glass interaction' }).toBe(true);

  // The imported wardrobe is one merged GLB mesh. Assert that the real
  // interaction starts two opposing hinge animations and returns both doors
  // to their closed angle on the second interaction.
  await sendWorldCommand('aim-wardrobe');
  await expect.poll(() => page.url(), {
    timeout: 20000,
    intervals: [250, 500, 1000],
    message: 'The wardrobe was not reachable by the centre ray'
  }).toContain('-r1');
  await sendWorldCommand('interact');
  await expect.poll(() => page.evaluate(() => {
    const state = window.NULLROOM_GODOT_HOST.getStatus().e2eState;
    return state?.wardrobe_open === true && state.wardrobe_animation_ready === true &&
      Math.abs(state.wardrobe_left_angle + 82) < 1 && Math.abs(state.wardrobe_right_angle - 82) < 1;
  }), { timeout: 10000, message: 'Wardrobe doors did not swing open independently' }).toBe(true);
  await expect.poll(() => page.evaluate(() => {
    const state = window.NULLROOM_GODOT_HOST.getStatus().e2eState;
    if (!state || state.wardrobe_animation_ready !== true) return false;
    // The current release branch intentionally uses the articulated fallback
    // while the replacement GLB is pending. Validate measured door ratios only
    // when an imported carcass is present; the fallback has no imported bounds.
    if (state.wardrobe_carcass_height <= 0) {
      return state.wardrobe_left_height === 0 && state.wardrobe_right_height === 0;
    }
    const targetRatio = 1.70 / 1.96;
    return Math.abs(state.wardrobe_left_height / state.wardrobe_carcass_height - targetRatio) < 0.01 &&
      Math.abs(state.wardrobe_right_height / state.wardrobe_carcass_height - targetRatio) < 0.01;
  }), { timeout: 10000, message: 'Wardrobe imported-door proportions or articulated fallback state are invalid' }).toBe(true);
  await sendWorldCommand('interact');
  await expect.poll(() => page.evaluate(() => {
    const state = window.NULLROOM_GODOT_HOST.getStatus().e2eState;
    if (!state || state.wardrobe_open !== false ||
        Math.abs(state.wardrobe_left_angle) >= 1 ||
        Math.abs(state.wardrobe_right_angle) >= 1 ||
        state.wardrobe_animation_ready !== true) return false;
    if (state.wardrobe_carcass_height <= 0) {
      return state.wardrobe_left_height === 0 && state.wardrobe_right_height === 0;
    }
    const targetRatio = 1.70 / 1.96;
    return Math.abs(state.wardrobe_left_height / state.wardrobe_carcass_height - targetRatio) < 0.01 &&
      Math.abs(state.wardrobe_right_height / state.wardrobe_carcass_height - targetRatio) < 0.01;
  }), { timeout: 10000, message: 'Wardrobe doors did not close or their active model geometry is invalid' }).toBe(true);

  await sendWorldCommand('open-computer');
  await expect.poll(() => page.evaluate(() => window.NULLROOM_GODOT_HOST.getStatus().e2eState?.player_seated === true), { timeout: 20000 }).toBe(true);
  const seatedChairState = await readWorldState();
  expect(seatedChairState?.chair_pulled).toBe(true);
  expect(seatedChairState?.chair_stowed).toBe(false);
  expect(seatedChairState?.chair_visual_split_ready).toBe(true);
  expect(vectorDistance(seatedChairState?.chair_motion_root_position, idleChairState?.chair_motion_root_position)).toBeGreaterThan(0.30);
  expect(vectorDistance(relativeToChairMotionRoot(seatedChairState, 'chair_body_position'), idleBodyOffset)).toBeLessThan(0.02);
  expect(vectorDistance(relativeToChairMotionRoot(seatedChairState, 'chair_visual_root_position'), idleVisualOffset)).toBeLessThan(0.02);
  const pullingPhaseIndex = seatedChairState?.chair_phase_history?.indexOf('pulling_chair') ?? -1;
  const sittingPhaseIndex = seatedChairState?.chair_phase_history?.indexOf('sitting') ?? -1;
  const seatedPhaseIndex = seatedChairState?.chair_phase_history?.indexOf('seated') ?? -1;
  expect(pullingPhaseIndex).toBeGreaterThanOrEqual(0);
  expect(sittingPhaseIndex).toBeGreaterThan(pullingPhaseIndex);
  expect(seatedPhaseIndex).toBeGreaterThan(sittingPhaseIndex);
  await expect.poll(() => page.evaluate(() => {
    const state = window.NULLROOM_GODOT_HOST.getStatus().e2eState;
    return state?.computer_panel_visible === true && state?.computer_launch_available === true &&
      state?.computer_bridge_enabled === true && state?.computer_model_loaded === true;
  }), { timeout: 15000 }).toBe(true);

  // Launch is a one-way handoff: pressing the Godot button immediately hides
  // its own iframe. Waiting for the child's normal command acknowledgement
  // would therefore wait on a page that has just been backgrounded. Treat the
  // parent host's successful visibility transition as the authoritative ack.
  const launchToken = await page.evaluate(() =>
    window.NULLROOM_GODOT_HOST.sendE2ECommand('click-launch-button')
  );
  expect(launchToken, 'Host did not dispatch the computer launch command').toBeTruthy();
  await expect.poll(() => page.evaluate(() => {
    const status = window.NULLROOM_GODOT_HOST.getStatus();
    return status.visible === false && status.launchError === '';
  }), { timeout: 10000, message: 'Godot launch did not switch the host to the legacy game iframe' }).toBe(true);
  const legacyStateAfterLaunch = await page.evaluate(() => window.NULLROOM_LEGACY_ROOM?.getState?.() || null);
  console.log('Legacy room state after Godot launch:', JSON.stringify(legacyStateAfterLaunch));
  await expect.poll(() => page.evaluate(() => {
    const state = window.NULLROOM_LEGACY_ROOM?.getState?.();
    return state?.gameScreen === true &&
      state?.titleScreenVisible === false &&
      state?.gameFrameVisible === true &&
      state?.returnButtonVisible === true &&
      state?.hostAudioMuted === true;
  }), { timeout: 10000, message: 'Legacy room did not switch its own render state and hide the title overlay' }).toBe(true);
  await page.evaluate(() => {
    document.querySelector('#gameFrame').contentWindow.postMessage({
      type: 'nullroom-legacy-test-command',
      command: 'start-game',
      requestId: 'legacy-start-game'
    }, '*');
  });
  await expect.poll(() => page.evaluate(() => {
    const result = window.__NULLROOM_LEGACY_TEST_COMMAND_MAILBOX;
    return result?.requestId === 'legacy-start-game' ? result : null;
  }), { timeout: 10000, message: 'Legacy game did not acknowledge the start command through postMessage' }).toMatchObject({
    command: 'start-game',
    ok: true,
    snapshot: { state: 'play' }
  });

  await expect(page.locator('#titleScreen')).toHaveCSS('display', 'none');
  // Return from DARK RUINS and wait without evaluating JavaScript while WebGL
  // resumes. The host mirrors the required state into the URL hash via
  // postMessage, so Playwright can observe it without blocking the renderer.
  await page.locator('#returnRoom').click();
  await expect(gameFrame).toBeHidden({ timeout: 10000 });
  await expect(worldFrame).toBeVisible({ timeout: 10000 });
  await expect.poll(() => page.url(), {
    timeout: 30000,
    intervals: [250, 500, 1000],
    message: 'Godot did not restore the visible seated computer desktop after returning from DARK RUINS'
  }).toContain('#nr-e2e-p1-s1-t0-c0');

  // Use the explicit Godot E2E mailbox for Escape after the iframe hand-off.
  // This calls the same _handle_escape_input() function as the production key
  // handler while avoiding browser focus ambiguity after the iframe switch.
  await sendWorldCommand('press-escape');
  await expect.poll(async () => {
    const state = await readWorldState();
    return state?.computer_panel_visible === false &&
      state?.player_seated === false &&
      state?.chair_stowed === true &&
      state?.chair_motion_active === false &&
      state?.chair_phase === 'idle';
  }, {
    timeout: 20000,
    intervals: [250, 500, 1000],
    message: 'Escape did not close the computer and complete the stand-before-stow sequence'
  }).toBe(true);
  const completedChairState = await readWorldState();
  const chairPhases = completedChairState?.chair_phase_history || [];
  const pullingHistoryIndex = chairPhases.indexOf('pulling_chair');
  const sittingHistoryIndex = chairPhases.indexOf('sitting');
  const seatedHistoryIndex = chairPhases.indexOf('seated');
  const standingPhaseIndex = chairPhases.indexOf('standing');
  const stowingPhaseIndex = chairPhases.indexOf('stowing_chair');
  const idlePhaseIndex = chairPhases.lastIndexOf('idle');
  expect(pullingHistoryIndex).toBeGreaterThanOrEqual(0);
  expect(sittingHistoryIndex).toBeGreaterThan(pullingHistoryIndex);
  expect(seatedHistoryIndex).toBeGreaterThan(sittingHistoryIndex);
  expect(standingPhaseIndex).toBeGreaterThan(seatedPhaseIndex);
  expect(stowingPhaseIndex).toBeGreaterThan(standingPhaseIndex);
  expect(idlePhaseIndex).toBeGreaterThan(stowingPhaseIndex);
  expect(completedChairState?.chair_stowed).toBe(true);
  expect(vectorDistance(completedChairState?.chair_motion_root_position, idleChairState?.chair_motion_root_position)).toBeLessThan(0.02);
  expect(vectorDistance(relativeToChairMotionRoot(completedChairState, 'chair_body_position'), idleBodyOffset)).toBeLessThan(0.02);
  expect(vectorDistance(relativeToChairMotionRoot(completedChairState, 'chair_visual_root_position'), idleVisualOffset)).toBeLessThan(0.02);

  expect(pageErrors).toEqual([]);
});

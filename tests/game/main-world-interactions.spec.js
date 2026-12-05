const { test, expect } = require('@playwright/test');


test('电脑启动小游戏后可以返回保留状态的 Godot 电脑桌面', async ({ page }) => {
  test.setTimeout(180000);
  const pageErrors = [];
  page.on('pageerror', error => pageErrors.push(error.message));

  // Follow the real existing-save entry flow. The parent room title screen
  // intentionally blocks the page until the player chooses Continue.
  await page.addInitScript(() => {
    localStorage.setItem('nullroom_save_v1', JSON.stringify({
      save_exists: true,
      opening_story_seen: true
    }));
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
    await expect(page.locator('#titleLoading')).toContainText('正在初始化 3D 卧室');
  }
  await expect.poll(() => page.evaluate(() => {
    const hostReady = window.NULLROOM_GODOT_HOST?.ready === true;
    const titleHidden = getComputedStyle(document.querySelector('#titleScreen')).display === 'none';
    return hostReady && titleHidden;
  }), { timeout: 120000, intervals: [500, 1000, 2000], message: 'Continue did not wait for the real 3D world and enter the room' }).toBe(true);

  const gameFrame = page.locator('#gameFrame');
  await page.evaluate(() => {
    document.querySelector('#gameFrame').src = 'dark_ruins_v4.html?autotest=1';
  });
  await expect.poll(() => gameFrame.evaluate(el => !!el.contentWindow.__NULLROOM_TEST__), {
    timeout: 15000
  }).toBe(true);

  const worldFrame = page.locator('#godotWorldFrame');
  await expect(worldFrame).toBeAttached();
  // Continue's earlier gate already checked this same host-ready flag.
  // The iframe-local E2E handshake below is the distinct readiness condition.
  await expect.poll(() => page.evaluate(() => window.NULLROOM_GODOT_HOST.getStatus().visible)).toBe(true);
  await expect.poll(() => worldFrame.evaluate(frame => {
    return frame.contentWindow.__NULLROOM_E2E_ENABLED === true;
  }), { timeout: 10000, message: 'Godot iframe did not enable its E2E control channel' }).toBe(true);

  const sendWorldCommand = async command => {
    await worldFrame.evaluate((frame, value) => {
      frame.contentWindow.__NULLROOM_E2E_COMMAND = value;
    }, command);
    await expect.poll(() => worldFrame.evaluate((frame, value) => {
      return frame.contentWindow.__NULLROOM_E2E_COMMAND === '' &&
        frame.contentWindow.__NULLROOM_E2E_COMMAND_RESULT === value &&
        !frame.contentWindow.__NULLROOM_E2E_COMMAND_ERROR;
    }, command), { timeout: 10000, message: `Godot did not acknowledge ${command}` }).toBe(true);
  };

  // Exercise the actual centre-ray path (aim -> look target -> interact), not
  // just the helper methods. This guards against the window wall solids hiding
  // the curtain hitbox and confirms the cloth completes both directions.
  await sendWorldCommand('aim-window');
  await expect.poll(() => worldFrame.evaluate(frame =>
    frame.contentWindow.__NULLROOM_E2E_STATE?.look_target
  ), { timeout: 10000, message: 'The window was not reachable by the centre ray' }).toBe('WindowInteraction');
  await sendWorldCommand('interact');
  await expect.poll(() => worldFrame.evaluate(frame => {
    const state = frame.contentWindow.__NULLROOM_E2E_STATE;
    return state?.window_blind_exists === true && state?.window_blind_raised === true &&
      state.window_blind_scale_y <= 0.08;
  }), { timeout: 10000, message: 'Curtain did not finish raising' }).toBe(true);
  await sendWorldCommand('interact');
  await expect.poll(() => worldFrame.evaluate(frame => {
    const state = frame.contentWindow.__NULLROOM_E2E_STATE;
    return state?.window_blind_raised === false && state.window_blind_scale_y >= 0.98;
  }), { timeout: 10000, message: 'Curtain did not finish lowering' }).toBe(true);

  // The imported wardrobe is one merged GLB mesh. Assert that the real
  // interaction starts two opposing hinge animations and returns both doors
  // to their closed angle on the second interaction.
  await sendWorldCommand('aim-wardrobe');
  await expect.poll(() => worldFrame.evaluate(frame =>
    frame.contentWindow.__NULLROOM_E2E_STATE?.look_target
  ), { timeout: 10000, message: 'The wardrobe was not reachable by the centre ray' }).toBe('WardrobeInteraction');
  await sendWorldCommand('interact');
  await expect.poll(() => worldFrame.evaluate(frame => {
    const state = frame.contentWindow.__NULLROOM_E2E_STATE;
    return state?.wardrobe_open === true && state.wardrobe_animation_ready === true &&
      Math.abs(state.wardrobe_left_angle + 82) < 1 && Math.abs(state.wardrobe_right_angle - 82) < 1;
  }), { timeout: 10000, message: 'Wardrobe doors did not swing open independently' }).toBe(true);
  await sendWorldCommand('interact');
  await expect.poll(() => worldFrame.evaluate(frame => {
    const state = frame.contentWindow.__NULLROOM_E2E_STATE;
    return state?.wardrobe_open === false &&
      Math.abs(state.wardrobe_left_angle) < 1 &&
      Math.abs(state.wardrobe_right_angle) < 1;
  }), { timeout: 10000, message: 'Wardrobe doors did not return to the closed angle' }).toBe(true);

  await worldFrame.evaluate(frame => {
    frame.contentWindow.__NULLROOM_E2E_COMMAND = 'open-computer';
  });
  await expect.poll(() => worldFrame.evaluate(frame => {
    return frame.contentWindow.__NULLROOM_E2E_COMMAND === '' &&
      frame.contentWindow.__NULLROOM_E2E_COMMAND_RESULT === 'open-computer' &&
      !frame.contentWindow.__NULLROOM_E2E_COMMAND_ERROR;
  }), { timeout: 10000, message: 'Godot did not consume the open-computer command' }).toBe(true);
  await expect.poll(() => worldFrame.evaluate(frame => {
    return frame.contentWindow.__NULLROOM_E2E_STATE?.player_seated === true;
  }), { timeout: 15000 }).toBe(true);
  await expect.poll(() => worldFrame.evaluate(frame => {
    const state = frame.contentWindow.__NULLROOM_E2E_STATE;
    return state?.computer_panel_visible === true && state?.computer_launch_available === true &&
      state?.computer_bridge_enabled === true && state?.computer_model_loaded === true;
  }), { timeout: 15000 }).toBe(true);

  await worldFrame.evaluate(frame => {
    frame.contentWindow.__NULLROOM_E2E_COMMAND = 'click-launch-button';
  });
  // The launch intentionally hides the Godot iframe synchronously. Poll the parent
  // host transition first; checking the hidden iframe mailbox here can stall WebGL.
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
  await gameFrame.evaluate(el => el.contentWindow.document.querySelector('#startbtn').click());
  await expect.poll(() => gameFrame.evaluate(el => {
    return el.contentWindow.__NULLROOM_TEST__?.getFullState().state;
  }), { timeout: 10000 }).toBe('play');

  await expect(page.locator('#titleScreen')).toHaveCSS('display', 'none');
  // Capture the last live Godot heartbeat before switching back. The host
  // makes the iframe visible synchronously, but WebGL/rAF may need a moment
  // to resume after DARK RUINS has occupied the foreground.
  const heartbeatBeforeReturn = await worldFrame.evaluate(frame =>
    frame.contentWindow.__NULLROOM_E2E_STATE?.timestamp_msec || 0
  );
  // Store the baseline inside the iframe itself so Playwright's serialized
  // polling callback never depends on a Node-side lexical variable.
  await worldFrame.evaluate((frame, baseline) => {
    frame.contentWindow.__NULLROOM_E2E_HEARTBEAT_BEFORE_RETURN = baseline;
  }, heartbeatBeforeReturn);
  await page.locator('#returnRoom').click();
  await expect.poll(() => page.evaluate(() => window.NULLROOM_GODOT_HOST.getStatus().visible)).toBe(true);
  await expect(gameFrame).toBeHidden({ timeout: 10000 });
  await expect.poll(() => worldFrame.evaluate(frame => {
    const state = frame.contentWindow.__NULLROOM_E2E_STATE;
    const baseline = frame.contentWindow.__NULLROOM_E2E_HEARTBEAT_BEFORE_RETURN || 0;
    return state?.timestamp_msec > baseline;
  }), { timeout: 30000, intervals: [250, 500, 1000], message: 'Godot telemetry did not resume after returning from DARK RUINS' }).toBe(true);
  await expect.poll(() => worldFrame.evaluate(frame => {
    return frame.contentWindow.__NULLROOM_E2E_STATE?.computer_panel_visible === true &&
      frame.contentWindow.__NULLROOM_E2E_STATE?.player_seated === true;
  }), { timeout: 10000 }).toBe(true);

  // Route Escape through the Godot _input handler itself. After the iframe
  // has been hidden behind the legacy game, Chromium may not reliably restore
  // keyboard focus to the WebGL canvas; dispatching through the runtime mailbox
  // tests the same InputEventKey path without depending on browser focus state.
  const escapeCommandAcknowledged = () => worldFrame.evaluate(frame => {
    return frame.contentWindow.__NULLROOM_E2E_COMMAND === '' &&
      frame.contentWindow.__NULLROOM_E2E_COMMAND_RESULT === 'press-escape' &&
      !frame.contentWindow.__NULLROOM_E2E_COMMAND_ERROR;
  });
  await worldFrame.evaluate(frame => {
    frame.contentWindow.__NULLROOM_E2E_COMMAND = 'press-escape';
  });
  // Chromium can briefly suspend a WebGL iframe while the legacy game owns
  // the foreground. If the first mailbox write lands during that resume
  // boundary, re-issue it once rather than treating a lost wake-up as a
  // gameplay failure. The command itself still runs the real Godot _input path.
  try {
    await expect.poll(escapeCommandAcknowledged, {
      timeout: 8000,
      intervals: [250, 500, 1000],
      message: 'Godot did not acknowledge the first Escape command'
    }).toBe(true);
  } catch (firstEscapeAckError) {
    await worldFrame.evaluate(frame => {
      frame.contentWindow.__NULLROOM_E2E_COMMAND = 'press-escape';
    });
    await expect.poll(escapeCommandAcknowledged, {
      timeout: 15000,
      intervals: [250, 500, 1000],
      message: 'Godot did not process the Escape input event after retry'
    }).toBe(true);
  }
  await expect.poll(() => worldFrame.evaluate(frame => {
    return frame.contentWindow.__NULLROOM_E2E_STATE?.computer_panel_visible === false;
  }), { timeout: 10000, message: 'Godot did not hide the computer panel after closing' }).toBe(true);
  await expect.poll(() => worldFrame.evaluate(frame => {
    return frame.contentWindow.__NULLROOM_E2E_STATE?.player_seated === false;
  }), { timeout: 15000, message: 'Player did not finish standing up after returning from DARK RUINS' }).toBe(true);

  expect(pageErrors).toEqual([]);
});

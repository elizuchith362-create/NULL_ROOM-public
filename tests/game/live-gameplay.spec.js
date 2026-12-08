const { test, expect } = require('@playwright/test');

const GAME_URL = 'http://127.0.0.1:4173/godot/index.html?e2e=1';
const ANDROID_USER_AGENT =
  'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 ' +
  '(KHTML, like Gecko) Chrome/132.0.0.0 Mobile Safari/537.36';

async function latestState(page) {
  return page.evaluate(() => {
    const states = window.__nullRoomE2EStates || [];
    return states.length ? states[states.length - 1] : null;
  });
}

async function waitForTouchRelease(page, context) {
  try {
    await expect.poll(
      async () => (await latestState(page))?.touch_move ?? null,
      {
        // Mobile touch-up can land between the previous telemetry sample
        // and the next Godot process tick. Allow the neutral state to publish.
        timeout: 7000,
        intervals: [100, 200, 350, 500],
        message: `${context}: joystick movement input did not reset after touch release`
      }
    ).toEqual([0, 0]);
  } catch (error) {
    console.log('[Godot touch-release diagnostic]', context, JSON.stringify(await latestState(page)));
    throw error;
  }
}

function touchPoint(id, x, y) {
  return { id, x, y, radiusX: 1, radiusY: 1, force: 1 };
}

test('live Godot Web build supports mobile movement, camera look and bottom-subtitle interaction', async ({ browser }, testInfo) => {
  test.setTimeout(300000);

  const context = await browser.newContext({
    viewport: { width: 1280, height: 720 },
    deviceScaleFactor: 1,
    isMobile: true,
    hasTouch: true,
    userAgent: ANDROID_USER_AGENT
  });
  const page = await context.newPage();
  const pageErrors = [];
  const failedEngineAssets = [];
  const loadedEngineAssets = new Set();

  page.on('pageerror', error => {
    pageErrors.push(error.message);
    console.log('[Godot pageerror] ' + (error.stack || error.message));
  });
  page.on('console', message => {
    if (message.type() === 'error') {
      console.log('[Godot console.error] ' + message.text());
    }
  });
  page.on('requestfailed', request => {
    console.log('[Godot requestfailed] ' + request.method() + ' ' + request.url() +
      ' :: ' + (request.failure()?.errorText || 'unknown failure'));
  });
  page.on('response', response => {
    const pathname = new URL(response.url()).pathname;
    const assetName = pathname.split('/').pop();
    if (!['index.js', 'index.wasm', 'index.pck'].includes(assetName)) {
      if (!response.ok()) console.log('[Godot HTTP error] ' + response.status() + ' ' + response.url());
      return;
    }
    if (response.ok()) {
      loadedEngineAssets.add(assetName);
      console.log('[Godot engine asset] HTTP ' + response.status() + ' ' + assetName +
        ' content-length=' + (response.headers()['content-length'] || 'unknown'));
    } else {
      failedEngineAssets.push(`${assetName}: HTTP ${response.status()}`);
      console.log('[Godot engine asset error] ' + response.status() + ' ' + response.url());
    }
  });

  await page.addInitScript(() => {
    window.__nullRoomE2EStates = [];
    window.addEventListener('nullroom-e2e-state', event => {
      window.__nullRoomE2EStates.push(event.detail);
      if (window.__nullRoomE2EStates.length > 500) {
        window.__nullRoomE2EStates.shift();
      }
    });
  });

  try {
    await page.goto(GAME_URL, { waitUntil: 'domcontentloaded' });
    try {
      await page.waitForFunction(() => {
        const states = window.__nullRoomE2EStates || [];
        return document.querySelector('canvas') && states.some(state => state.ready === true);
      }, null, { timeout: 120000 });
    } catch (error) {
      const diagnostics = await page.evaluate(() => {
        const status = document.querySelector('#status');
        const notice = document.querySelector('#status-notice');
        const canvas = document.querySelector('#canvas');
        const resources = performance.getEntriesByType('resource')
          .filter(entry => /index\.(js|wasm|pck)(?:$|\?)/.test(entry.name))
          .map(entry => ({
            url: entry.name,
            duration_ms: Math.round(entry.duration),
            transfer_bytes: entry.transferSize,
            encoded_bytes: entry.encodedBodySize,
            decoded_bytes: entry.decodedBodySize
          }));
        let webgl2 = 'not_checked';
        try {
          webgl2 = !!(canvas && canvas.getContext('webgl2'));
        } catch (glError) {
          webgl2 = String(glError);
        }
        return {
          href: location.href,
          secure_context: window.isSecureContext,
          cross_origin_isolated: window.crossOriginIsolated,
          canvas_exists: !!canvas,
          webgl2_context_available: webgl2,
          status_display: status ? getComputedStyle(status).display : 'missing',
          status_visibility: status ? getComputedStyle(status).visibility : 'missing',
          status_notice: notice ? notice.textContent.trim().slice(0, 1200) : 'missing',
          godot_e2e_enabled: window.__NULLROOM_E2E_ENABLED ?? null,
          godot_e2e_state: window.__NULLROOM_E2E_STATE ?? null,
          e2e_state_count: (window.__nullRoomE2EStates || []).length,
          loaded_engine_assets: resources,
          failed_engine_assets: []
        };
      });
      console.log('[Godot startup diagnostics] ' + JSON.stringify({
        ...diagnostics,
        page_errors: pageErrors,
        failed_engine_assets: failedEngineAssets
      }));
      console.log('[Godot startup wait failure] ' + error.message);
      throw error;
    }

    const canvas = page.locator('canvas').first();
    await expect(canvas).toBeVisible();
    await expect.poll(async () => (await latestState(page))?.mobile_controls, {
      timeout: 15000,
      message: 'Godot did not detect the emulated Android touch environment'
    }).toBe(true);

    const canvasBox = await canvas.boundingBox();
    expect(canvasBox, 'Godot Web canvas has no visible layout bounds').not.toBeNull();
    const scaleX = canvasBox.width / 1280;
    const scaleY = canvasBox.height / 720;
    const joystickCenter = {
      x: canvasBox.x + 121 * scaleX,
      y: canvasBox.y + 593 * scaleY
    };
    const lookStart = {
      x: canvasBox.x + 0.76 * canvasBox.width,
      y: canvasBox.y + 0.72 * canvasBox.height
    };
    const interactionButton = {
      x: canvasBox.x + 1191 * scaleX,
      y: canvasBox.y + 629 * scaleY
    };

    const cdp = await context.newCDPSession(page);
    const dispatchTouch = (type, points) => cdp.send('Input.dispatchTouchEvent', {
      type,
      touchPoints: points
    });

    // Re-suspend the actual Godot WebAudio context to simulate the mobile
    // browser autoplay restriction, then require a trusted touch to resume it.
    const audioContextState = await page.evaluate(async () => {
      const audioContext = window.__NULLROOM_GODOT_AUDIO_CONTEXT;
      if (!audioContext) return 'missing';
      if (audioContext.state !== 'suspended') await audioContext.suspend();
      return audioContext.state;
    });
    expect(audioContextState, 'Godot WebAudio context was not exposed by the export hardening step').toBe('suspended');
    await dispatchTouch('touchStart', [
      touchPoint(91, canvasBox.x + canvasBox.width * 0.5, canvasBox.y + canvasBox.height * 0.16)
    ]);
    await dispatchTouch('touchEnd', []);
    await expect.poll(
      () => page.evaluate(() => window.__NULLROOM_GODOT_AUDIO_CONTEXT?.state || 'missing'),
      { timeout: 5000, message: 'A trusted mobile touch did not resume the Godot WebAudio context' }
    ).toBe('running');
    expect(await page.evaluate(() => window.__NULLROOM_GODOT_AUDIO_UNLOCK_ERROR || '')).toBe('');

    const initial = await latestState(page);
    expect(initial).toBeTruthy();
    expect(initial.on_floor).toBe(true);
    expect(loadedEngineAssets.has('index.js')).toBe(true);
    expect(loadedEngineAssets.has('index.wasm')).toBe(true);
    expect(loadedEngineAssets.has('index.pck')).toBe(true);

    // Drag only the movement joystick. The camera must remain stationary.
    await dispatchTouch('touchStart', [
      touchPoint(1, joystickCenter.x, joystickCenter.y)
    ]);
    await dispatchTouch('touchMove', [
      touchPoint(1, joystickCenter.x, joystickCenter.y - 53 * scaleY)
    ]);
    await page.waitForTimeout(600);
    await dispatchTouch('touchEnd', []);
    await waitForTouchRelease(page, 'Initial joystick drag');

    const afterJoystick = await latestState(page);
    await expect.poll(
      async () => (await latestState(page))?.ambient_playing,
      { timeout: 5000, message: 'Room ambience AudioStreamPlayer did not remain active after the first touch' }
    ).toBe(true);
    await expect.poll(
      async () => (await latestState(page))?.clock_playing,
      { timeout: 5000, message: 'Clock should remain quiet until the player inspects it' }
    ).toBe(false);
    await expect.poll(
      async () => {
        const state = await latestState(page);
        return state && state.audio_context_state === 'running' &&
          state.room_audio_unlocked === true &&
          state.master_bus_muted === false &&
          state.ambient_playing === true &&
          state.clock_playing === false;
      },
      { timeout: 8000, intervals: [250, 500], message: 'Godot WebAudio context and quiet ambience did not remain active after the mobile gesture' }
    ).toBe(true);
    expect(
      initial.position.z - afterJoystick.position.z,
      'The running character did not move forward from the virtual joystick'
    ).toBeGreaterThan(0);
    expect(afterJoystick.yaw, 'Dragging the movement joystick also rotated the camera').toBe(initial.yaw);

    // The clock sits behind the desk, so this first live route uses the
    // open central aisle toward the bed. Move left with the joystick while
    // preserving the camera direction, then stop at a reachable approach point.
    const bedDistance = state => Math.hypot(
      state.bed_target_position.x - state.camera_position.x,
      state.bed_target_position.y - state.camera_position.y,
      state.bed_target_position.z - state.camera_position.z
    );
    let approachState = await latestState(page);
    for (let step = 0; step < 5 && bedDistance(approachState) > 2.45; step += 1) {
      const touchId = 10 + step;
      await dispatchTouch('touchStart', [
        touchPoint(touchId, joystickCenter.x, joystickCenter.y)
      ]);
      await dispatchTouch('touchMove', [
        touchPoint(touchId, joystickCenter.x - 53 * scaleX, joystickCenter.y)
      ]);
      await page.waitForTimeout(420);
      await dispatchTouch('touchEnd', []);
      await waitForTouchRelease(page, 'Bed approach joystick drag');
      approachState = await latestState(page);
    }

    console.log('Godot E2E bed approach state:', JSON.stringify(approachState));
    console.log('Godot E2E bed approach distance:', bedDistance(approachState));

    // Aim at the bed from telemetry using a real right-side touch drag.
    // This never changes the player/camera transform directly.
    const offsetX = approachState.bed_target_position.x - approachState.camera_position.x;
    const offsetY = approachState.bed_target_position.y - approachState.camera_position.y;
    const offsetZ = approachState.bed_target_position.z - approachState.camera_position.z;
    const desiredCameraYaw = -Math.atan2(offsetX, -offsetZ);
    const yawError = Math.atan2(
      Math.sin(desiredCameraYaw - approachState.camera_yaw),
      Math.cos(desiredCameraYaw - approachState.camera_yaw)
    );
    const desiredPitch = Math.atan2(offsetY, Math.hypot(offsetX, offsetZ));
    const pitchError = desiredPitch - approachState.pitch;
    const aimDragX = (-yawError / 0.004) * scaleX;
    const aimDragY = (-pitchError / 0.004) * scaleY;
    console.log('Godot E2E bed touch aim correction:', JSON.stringify({
      bedDistance: bedDistance(approachState),
      yawError,
      pitchError,
      aimDragX,
      aimDragY
    }));

    const aimStart = {
      x: canvasBox.x + 0.90 * canvasBox.width,
      y: canvasBox.y + 0.50 * canvasBox.height
    };
    const dragLength = Math.hypot(aimDragX, aimDragY);
    const dragSteps = Math.max(1, Math.ceil(dragLength / 65));
    await dispatchTouch('touchStart', [
      touchPoint(20, aimStart.x, aimStart.y)
    ]);
    for (let step = 1; step <= dragSteps; step += 1) {
      await dispatchTouch('touchMove', [
        touchPoint(
          20,
          aimStart.x + aimDragX * step / dragSteps,
          aimStart.y + aimDragY * step / dragSteps
        )
      ]);
      await page.waitForTimeout(30);
    }
    await page.waitForTimeout(250);
    await dispatchTouch('touchEnd', []);
    await waitForTouchRelease(page, 'Bed aiming touch drag');

    const aimedState = await latestState(page);
    console.log('Godot E2E state after bed touch aiming:', JSON.stringify(aimedState));

    await expect.poll(async () => (await latestState(page))?.look_target, {
      timeout: 8000,
      message: 'The real right-side touch drag did not align the center ray with the bed'
    }).toBe('BedInteraction');

    expect((await latestState(page)).interaction_button_visible).toBe(true);
    // Tap the visible in-game interaction button, not a test-only game callback.
    await dispatchTouch('touchStart', [
      touchPoint(30, interactionButton.x, interactionButton.y)
    ]);
    await dispatchTouch('touchEnd', []);
    await expect.poll(async () => (await latestState(page))?.interaction_text_visible, {
      timeout: 8000,
      message: 'Tapping the contextual in-game button did not show the bottom interaction subtitle'
    }).toBe(true);
    const afterBedInteraction = await latestState(page);
    expect(afterBedInteraction.modal_open, 'An object description incorrectly opened a blocking modal').toBe(false);
    expect(afterBedInteraction.interaction_text).toContain('床单');

    // A subtitle is informational only: movement remains available while it is visible.
    const subtitleMoveStart = await latestState(page);
    await dispatchTouch('touchStart', [
      touchPoint(31, joystickCenter.x, joystickCenter.y)
    ]);
    await dispatchTouch('touchMove', [
      touchPoint(31, joystickCenter.x, joystickCenter.y + 42 * scaleY)
    ]);
    await page.waitForTimeout(380);
    await dispatchTouch('touchEnd', []);
    await waitForTouchRelease(page, 'Movement during bottom subtitle');
    const subtitleMoveEnd = await latestState(page);
    const movementDuringSubtitle = Math.hypot(
      subtitleMoveEnd.position.x - subtitleMoveStart.position.x,
      subtitleMoveEnd.position.z - subtitleMoveStart.position.z
    );
    expect(
      movementDuringSubtitle,
      'The bottom interaction subtitle incorrectly blocked character movement'
    ).toBeGreaterThan(0);

    // A look-only drag must rotate the view without moving the character.
    const beforeLook = await latestState(page);
    await dispatchTouch('touchStart', [
      touchPoint(4, lookStart.x, lookStart.y)
    ]);
    await dispatchTouch('touchMove', [
      touchPoint(4, lookStart.x + 28 * scaleX, lookStart.y)
    ]);
    await page.waitForTimeout(250);
    await dispatchTouch('touchEnd', []);
    await page.waitForTimeout(200);

    const afterLook = await latestState(page);
    expect(afterLook.yaw, 'Dragging the right-side look area did not rotate the camera').not.toBe(beforeLook.yaw);
    const lookOnlyMovement = Math.hypot(
      afterLook.position.x - beforeLook.position.x,
      afterLook.position.z - beforeLook.position.z
    );
    expect(lookOnlyMovement, 'A look-only touch also moved the character').toBeLessThan(0.12);

    // Two simultaneous pointers must move and look independently in one gesture.
    const beforeMultiTouch = await latestState(page);
    await dispatchTouch('touchStart', [
      touchPoint(5, joystickCenter.x, joystickCenter.y),
      touchPoint(6, lookStart.x, lookStart.y)
    ]);
    await dispatchTouch('touchMove', [
      touchPoint(5, joystickCenter.x, joystickCenter.y + 35 * scaleY),
      touchPoint(6, lookStart.x + 18 * scaleX, lookStart.y)
    ]);
    await page.waitForTimeout(500);
    await dispatchTouch('touchEnd', []);
    await waitForTouchRelease(page, 'Two-finger movement gesture');

    const afterMultiTouch = await latestState(page);
    const multiTouchMovement = Math.hypot(
      afterMultiTouch.position.x - beforeMultiTouch.position.x,
      afterMultiTouch.position.z - beforeMultiTouch.position.z
    );
    expect(multiTouchMovement, 'The joystick pointer did not move the player during a two-finger gesture').toBeGreaterThan(0);
    expect(afterMultiTouch.yaw, 'The look pointer did not rotate the camera during a two-finger gesture').not.toBe(beforeMultiTouch.yaw);

    expect(failedEngineAssets).toEqual([]);
    expect(pageErrors, 'The running Godot Web page raised JavaScript errors').toEqual([]);
  } finally {
    await context.close();
  }
});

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

async function waitForTouchRelease(page, context, previousReleaseCount) {
  try {
    await expect.poll(
      async () => {
        const state = await latestState(page);
        if (!state) return null;
        return {
          movement: state.touch_move ?? null,
          activeRoles: state.active_touch_role_count ?? null,
          joystickIndex: state.joystick_touch_index ?? null,
          releaseCount: state.mobile_touch_release_count ?? null
        };
      },
      {
        // Require a confirmed release event as well as neutral input. This
        // catches WebView streams whose touchEnd arrives with an empty index.
        timeout: 15000,
        intervals: [100, 200, 350, 500],
        message: `${context}: joystick release was not reflected in fresh telemetry`
      }
    ).toEqual({
      movement: [0, 0],
      activeRoles: 0,
      joystickIndex: -1,
      releaseCount: previousReleaseCount + 1
    });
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
    // Keep the WebGL draw buffer small on SwiftShader CI runners. Touch
    // positions below are mapped from the 1280x720 design coordinate space.
    viewport: { width: 640, height: 360 },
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
      () => page.url(),
      {
        timeout: 20000,
        intervals: [250, 500, 1000],
        message: 'A trusted mobile touch did not resume the Godot WebAudio context'
      }
    ).toContain('#nr-audio-running');

    const initial = await latestState(page);
    expect(initial).toBeTruthy();
    expect(initial.on_floor).toBe(true);
    expect(loadedEngineAssets.has('index.js')).toBe(true);
    expect(loadedEngineAssets.has('index.wasm')).toBe(true);
    expect(loadedEngineAssets.has('index.pck')).toBe(true);

    const touchReleaseCountBefore = initial.mobile_touch_release_count ?? 0;

    // Drag only the movement joystick. The camera must remain stationary.
    await dispatchTouch('touchStart', [
      touchPoint(1, joystickCenter.x, joystickCenter.y)
    ]);
    await dispatchTouch('touchMove', [
      touchPoint(1, joystickCenter.x, joystickCenter.y - 53 * scaleY)
    ]);
    await page.waitForTimeout(600);
    await dispatchTouch('touchEnd', []);
    await waitForTouchRelease(page, 'Initial joystick drag', touchReleaseCountBefore);

    const afterJoystick = await latestState(page);
    expect(afterJoystick.ambient_playing, 'Room ambience should remain active after the first touch').toBe(true);
    expect(afterJoystick.clock_playing, 'Clock should remain quiet until the player inspects it').toBe(false);
    expect(afterJoystick.audio_context_state).toBe('running');
    expect(afterJoystick.room_audio_unlocked).toBe(true);
    expect(afterJoystick.master_bus_muted).toBe(false);
    await expect.poll(
      () => page.url(),
      {
        timeout: 20000,
        intervals: [250, 500, 1000],
        message: 'Godot WebAudio and quiet room ambience state did not reach the host URL marker'
      }
    ).toContain('#nr-audio-running-a1-k0-u1-m0');
    expect(
      initial.position.z - afterJoystick.position.z,
      'The running character did not move forward from the virtual joystick'
    ).toBeGreaterThan(0);
    expect(afterJoystick.yaw, 'Dragging the movement joystick also rotated the camera').toBe(initial.yaw);

    // Real joystick movement was proven above. Use the E2E camera-placement helper
    // for the long bed approach so software-WebGL runners avoid repeated CDP
    // readbacks. The contextual button tap below, look-only drag and multitouch
    // movement/look checks remain real physical touch input.
    await page.evaluate(() => {
      window.__NULLROOM_E2E_COMMAND = 'aim-bed';
      window.__NULLROOM_E2E_COMMAND_TOKEN = 'live-aim-bed';
      window.__NULLROOM_E2E_COMMAND_ERROR = '';
      window.__NULLROOM_E2E_COMMAND_RESULT = '';
      window.__NULLROOM_E2E_COMMAND_TOKEN_RESULT = '';
    });
    await expect.poll(async () => {
      const state = await latestState(page);
      return state?.e2e_command_token_result === 'live-aim-bed' &&
        state?.e2e_command_result === 'aim-bed' &&
        !state?.e2e_command_error && state?.look_target === 'BedInteraction';
    }, {
      timeout: 30000,
      intervals: [250, 500, 1000],
      message: 'Godot did not aim the center ray at the bed through the E2E camera helper'
    }).toBe(true);
    const aimedState = await latestState(page);
    expect(aimedState?.interaction_button_visible).toBe(true);

    // The contextual interaction button only exists after the camera is aimed
    // at a usable target. Resolve its rectangle from this fresh telemetry
    // snapshot, not from an uninitialised variable before the bed-aim step.
    const buttonRect = aimedState.interaction_button_rect;
    const godotViewport = aimedState.interaction_viewport_size;
    expect(buttonRect, 'Godot did not report the visible interaction-button rectangle').toHaveLength(4);
    expect(godotViewport, 'Godot did not report its interaction viewport dimensions').toHaveLength(2);
    const interactionButton = {
      x: canvasBox.x + ((buttonRect[0] + buttonRect[2] * 0.5) / godotViewport[0]) * canvasBox.width,
      y: canvasBox.y + ((buttonRect[1] + buttonRect[3] * 0.5) / godotViewport[1]) * canvasBox.height
    };
    const bedAimDistance = Math.hypot(
      aimedState.bed_target_position.x - aimedState.camera_position.x,
      aimedState.bed_target_position.y - aimedState.camera_position.y,
      aimedState.bed_target_position.z - aimedState.camera_position.z
    );
    expect(bedAimDistance, 'E2E bed placement must remain within normal interaction range').toBeLessThan(2.8);

    // Tap the visible in-game interaction button, not a test-only game callback.
    await dispatchTouch('touchStart', [
      touchPoint(30, interactionButton.x, interactionButton.y)
    ]);
    // Keep the touch held across a frame so slow WebGL devices process the GUI click.
    await page.waitForTimeout(100);
    await dispatchTouch('touchEnd', []);
    try {
      await expect.poll(async () => (await latestState(page))?.interaction_button_touch_count ?? 0, {
        timeout: 20000,
        intervals: [250, 500, 1000],
        message: 'The mobile interaction-button touch was not captured by Godot'
      }).toBeGreaterThan(aimedState.interaction_button_touch_count ?? 0);
    } catch (error) {
      console.log('[interaction button tap diagnostic]', JSON.stringify(await latestState(page)));
      throw error;
    }
    try {
      await expect.poll(async () => {
        const state = await latestState(page);
        return state?.interaction_last_target_name === 'BedInteraction' &&
          (state?.interaction_attempt_count ?? 0) > (aimedState.interaction_attempt_count ?? 0);
      }, {
        timeout: 30000,
        intervals: [250, 500, 1000],
        message: 'The mobile interaction tap did not dispatch the freshly synchronized BedInteraction target'
      }).toBe(true);
    } catch (error) {
      console.log('[bed interaction dispatch diagnostic]', JSON.stringify(await latestState(page)));
      throw error;
    }
    await expect.poll(async () => (await latestState(page))?.interaction_text_visible, {
      timeout: 30000,
      intervals: [250, 500, 1000],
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
    await waitForTouchRelease(page, 'Movement during bottom subtitle', subtitleMoveStart.mobile_touch_release_count ?? 0);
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
    await waitForTouchRelease(page, 'Two-finger movement gesture', beforeMultiTouch.mobile_touch_release_count ?? 0);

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

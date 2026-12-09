const { test, expect } = require('@playwright/test');

test.use({
  viewport: { width: 1280, height: 720 },
  hasTouch: true,
  isMobile: true
});

test('手机触控按钮可以直接拉起并放下窗帘', async ({ page }) => {
  test.setTimeout(180000);
  const pageErrors = [];
  page.on('pageerror', error => pageErrors.push(error.message));

  await page.addInitScript(() => {
    localStorage.setItem('nullroom_save_v1', JSON.stringify({
      save_exists: true,
      opening_story_seen: true
    }));
  });
  await page.goto('http://127.0.0.1:4173/index.html?e2e=1');
  await expect(page.locator('#continueBtn')).toBeEnabled();
  // The integrated host intentionally creates the Godot iframe only after
  // a user chooses Continue/New Game. Trigger that real startup gesture first.
  await page.locator('#continueBtn').click();
  await expect.poll(() => page.evaluate(() =>
    window.NULLROOM_GODOT_HOST?.ready === true
  ), {
    timeout: 120000,
    intervals: [500, 1000, 2000],
    message: 'Godot world did not finish loading after Continue for the touch regression'
  }).toBe(true);
  await expect.poll(() => page.evaluate(() =>
    getComputedStyle(document.querySelector('#titleScreen')).display === 'none'
  ), { timeout: 15000 }).toBe(true);

  const worldFrame = page.locator('#godotWorldFrame');
  await expect(worldFrame).toBeAttached();
  await expect.poll(() => worldFrame.evaluate(frame =>
    frame.contentWindow.__NULLROOM_E2E_ENABLED === true
  ), { timeout: 15000, message: 'Godot touch test mailbox did not initialize' }).toBe(true);

  const sendWorldCommand = async command => {
    await worldFrame.evaluate((frame, value) => {
      frame.contentWindow.__NULLROOM_E2E_COMMAND = value;
    }, command);
    await expect.poll(() => worldFrame.evaluate((frame, value) =>
      frame.contentWindow.__NULLROOM_E2E_COMMAND === '' &&
      frame.contentWindow.__NULLROOM_E2E_COMMAND_RESULT === value &&
      !frame.contentWindow.__NULLROOM_E2E_COMMAND_ERROR
    , command), {
      timeout: 10000,
      message: `Godot did not acknowledge ${command}`
    }).toBe(true);
  };

  const readState = () => worldFrame.evaluate(frame =>
    frame.contentWindow.__NULLROOM_E2E_STATE
  );
  const tapWorldTarget = async screenPositionKey => {
    const state = await readState();
    const point = state?.[screenPositionKey];
    expect(Array.isArray(point) && point.length === 2, `Godot did not project ${screenPositionKey} into the viewport`).toBe(true);
    const iframeBox = await worldFrame.boundingBox();
    expect(iframeBox, 'Godot iframe has no visible bounds').not.toBeNull();
    const [viewportWidth, viewportHeight] = state.interaction_viewport_size;
    await page.touchscreen.tap(
      iframeBox.x + point[0] * iframeBox.width / viewportWidth,
      iframeBox.y + point[1] * iframeBox.height / viewportHeight
    );
  };

  const tapInteractionButton = async () => {
    const state = await readState();
    expect(state?.interaction_button_visible, 'The contextual interaction button is not visible').toBe(true);
    expect(state?.interaction_button_rect?.length, 'Interaction button screen bounds were not reported').toBe(4);
    expect(state?.interaction_viewport_size?.length, 'Godot viewport size was not reported').toBe(2);
    const iframeBox = await worldFrame.boundingBox();
    expect(iframeBox, 'Godot iframe has no visible bounds').not.toBeNull();
    const [x, y, width, height] = state.interaction_button_rect;
    const [viewportWidth, viewportHeight] = state.interaction_viewport_size;
    const screenX = iframeBox.x + (x + width * 0.5) * iframeBox.width / viewportWidth;
    const screenY = iframeBox.y + (y + height * 0.5) * iframeBox.height / viewportHeight;
    await page.touchscreen.tap(screenX, screenY);
  };

  await sendWorldCommand('aim-curtain');
  await expect.poll(async () => (await readState())?.look_target, {
    timeout: 10000,
    message: 'The lowered curtain interaction target is not under the centre reticle'
  }).toBe('CurtainInteraction');
  await expect.poll(async () => (await readState())?.curtain_interaction_ready, {
    timeout: 10000
  }).toBe(true);

  const beforeRaise = await readState();
  await tapWorldTarget('curtain_interaction_screen_position');
  await expect.poll(async () => {
    const state = await readState();
    return state?.window_blind_raised === true &&
      state.window_blind_scale_y <= 0.08 &&
      state.mobile_world_tap_count === beforeRaise.mobile_world_tap_count + 1 &&
      state.mobile_world_tap_attempt_count === beforeRaise.mobile_world_tap_attempt_count + 1 &&
      state.window_blind_toggle_count === beforeRaise.window_blind_toggle_count + 1 &&
      state.mobile_world_tap_last_target === 'CurtainInteraction' &&
      state.interaction_last_target_name === 'CurtainInteraction' &&
      Math.abs(state.curtain_interaction_world_height - 0.30) < 0.02;
  }, {
    timeout: 15000,
    intervals: [100, 250, 500],
    message: 'A real touchscreen tap on the curtain did not raise it exactly once'
  }).toBe(true);

  await sendWorldCommand('aim-window');
  await expect.poll(async () => (await readState())?.look_target, {
    timeout: 10000,
    message: 'The raised glass did not become the centre-ray interaction target'
  }).toBe('WindowInteraction');
  await expect.poll(async () => (await readState())?.window_interaction_enabled, {
    timeout: 10000,
    message: 'The glass interaction Area was not enabled after raising the curtain'
  }).toBe(true);

  const beforeGlassUse = await readState();
  await tapWorldTarget('window_interaction_screen_position');
  await expect.poll(async () => {
    const state = await readState();
    return state?.window_interaction_count === beforeGlassUse.window_interaction_count + 1 &&
      state.window_blind_raised === true &&
      state.window_blind_toggle_count === beforeGlassUse.window_blind_toggle_count &&
      state.interaction_last_target_name === 'WindowInteraction' &&
      state.interaction_text.includes('玻璃');
  }, {
    timeout: 15000,
    intervals: [100, 250, 500],
    message: 'Touching the raised glass did not invoke its separate window interaction'
  }).toBe(true);

  // Keep the camera aimed at the glass and tap the roller at its projected
  // screen location. This reproduces the real interaction instead of first
  // moving the centre reticle directly onto the top edge of the blind.
  const beforeLower = await readState();
  expect(beforeLower?.look_target, 'Camera should still be aimed at the glass before tapping the raised roller').toBe('WindowInteraction');
  expect(
    Array.isArray(beforeLower?.curtain_interaction_screen_position) &&
      beforeLower.curtain_interaction_screen_position.length === 2,
    'The raised roller must expose a projected touchscreen target'
  ).toBe(true);
  const [rollerX, rollerY] = beforeLower.curtain_interaction_screen_position;
  const [viewportWidth, viewportHeight] = beforeLower.interaction_viewport_size;
  expect(rollerX, 'Raised roller touch point must remain inside the game viewport').toBeGreaterThan(0);
  expect(rollerX).toBeLessThan(viewportWidth);
  expect(rollerY).toBeGreaterThan(0);
  expect(rollerY).toBeLessThan(viewportHeight);
  await tapWorldTarget('curtain_interaction_screen_position');
  await expect.poll(async () => {
    const state = await readState();
    return state?.window_blind_raised === false &&
      state.window_blind_scale_y >= 0.98 &&
      state.mobile_world_tap_count === beforeLower.mobile_world_tap_count + 1 &&
      state.window_blind_toggle_count === beforeLower.window_blind_toggle_count + 1 &&
      state.mobile_world_tap_last_target === 'CurtainInteraction';
  }, {
    timeout: 15000,
    intervals: [100, 250, 500],
    message: 'Touching the rolled-up curtain did not lower it exactly once'
  }).toBe(true);

  expect(pageErrors).toEqual([]);
});

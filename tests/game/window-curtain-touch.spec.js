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
  await expect.poll(() => page.evaluate(() =>
    window.NULLROOM_GODOT_HOST?.ready === true
  ), {
    timeout: 120000,
    intervals: [500, 1000, 2000],
    message: 'Godot world did not finish loading for the touch regression'
  }).toBe(true);
  await page.locator('#continueBtn').click();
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

  await sendWorldCommand('aim-window');
  await expect.poll(async () => (await readState())?.look_target, {
    timeout: 10000,
    message: 'The window interaction target is not under the centre reticle'
  }).toBe('WindowInteraction');
  await expect.poll(async () => (await readState())?.interaction_button_visible, {
    timeout: 10000
  }).toBe(true);

  const beforeRaise = await readState();
  await tapInteractionButton();
  await expect.poll(async () => {
    const state = await readState();
    return state?.window_blind_raised === true &&
      state.window_blind_scale_y <= 0.08 &&
      state.interaction_button_touch_count === beforeRaise.interaction_button_touch_count + 1 &&
      state.window_blind_toggle_count === beforeRaise.window_blind_toggle_count + 1 &&
      state.interaction_last_target_name === 'WindowInteraction';
  }, {
    timeout: 15000,
    intervals: [100, 250, 500],
    message: 'A real touchscreen tap did not raise the curtain exactly once'
  }).toBe(true);

  const beforeLower = await readState();
  await tapInteractionButton();
  await expect.poll(async () => {
    const state = await readState();
    return state?.window_blind_raised === false &&
      state.window_blind_scale_y >= 0.98 &&
      state.interaction_button_touch_count === beforeLower.interaction_button_touch_count + 1 &&
      state.window_blind_toggle_count === beforeLower.window_blind_toggle_count + 1;
  }, {
    timeout: 15000,
    intervals: [100, 250, 500],
    message: 'A second real touchscreen tap did not lower the curtain exactly once'
  }).toBe(true);

  expect(pageErrors).toEqual([]);
});

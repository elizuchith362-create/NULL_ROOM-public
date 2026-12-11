const { test, expect } = require('@playwright/test');

test('电脑启动后小游戏 iframe 可见、获得焦点并能实际响应移动输入', async ({ page }) => {
  await page.goto('http://127.0.0.1:4173/index.html?title-test=1&classic=1');

  const frame = page.locator('#gameFrame');
  await expect(frame).not.toHaveAttribute('src', /.+/);
  await page.locator('#gameFrame').evaluate(el => {
    el.setAttribute('data-src', 'dark_ruins_v4.html?autotest=1');
  });

  const opened = await page.evaluate(() => window.NULLROOM_LEGACY_ROOM.openGame());
  await expect(frame).toHaveAttribute('src', 'dark_ruins_v4.html?autotest=1');
  await expect.poll(() => frame.evaluate(el => !!el.contentWindow.__NULLROOM_TEST__)).toBe(true);
  expect(opened).toBe(true);
  await expect(frame).toBeVisible();
  await expect(page.locator('#gameExit')).toBeVisible();
  await expect.poll(() => page.evaluate(() =>
    document.activeElement && document.activeElement.id === 'gameFrame'
  ), { timeout: 3000, message: 'Opening DARK RUINS did not transfer keyboard focus into its iframe' }).toBe(true);

  await frame.evaluate(el => el.contentWindow.document.querySelector('#startbtn').click());
  await expect.poll(() => frame.evaluate(el =>
    el.contentWindow.__NULLROOM_TEST__.getFullState().state
  )).toBe('play');

  const before = await frame.evaluate(el =>
    el.contentWindow.__NULLROOM_TEST__.getFullState().player.x
  );
  await page.keyboard.down('ArrowRight');
  await expect.poll(() => frame.evaluate(el =>
    el.contentWindow.__NULLROOM_TEST__.getFullState().input.right
  )).toBe(true);
  await frame.evaluate(el => el.contentWindow.__NULLROOM_TEST__.autoStep(60));
  const after = await frame.evaluate(el =>
    el.contentWindow.__NULLROOM_TEST__.getFullState().player.x
  );
  expect(after).toBeGreaterThan(before);

  await page.keyboard.up('ArrowRight');
  await expect.poll(() => frame.evaluate(el =>
    el.contentWindow.__NULLROOM_TEST__.getFullState().input.right
  )).toBe(false);
});

test('the game iframe owns audio while open and returning releases the Godot mute', async ({ page }) => {
  await page.addInitScript(() => {
    if (location.pathname.endsWith('/index.html')) {
      localStorage.setItem('nullroom_save_v1', JSON.stringify({ save_exists: true, opening_story_seen: true }));
    }
  });
  await page.route('**/godot/index.html*', route =>
    route.fulfill({ contentType: 'text/html', body: '<!doctype html><title>Godot audio bridge fixture</title>' })
  );
  await page.goto('http://127.0.0.1:4173/index.html');
  await page.locator('#continueBtn').click();
  await page.frameLocator('#godotWorldFrame').locator('body').evaluate(() => {
    parent.postMessage({ type: 'nullroom-godot', version: 1, action: 'world-ready' }, location.origin);
  });
  await expect(page.locator('#titleScreen')).toBeHidden();
  expect(await page.evaluate(() => window.NULLROOM_GODOT_HOST.openLegacyGame())).toBe(true);
  const godot = page.locator('#godotWorldFrame');
  const game = page.locator('#gameFrame');
  await expect(game).toBeVisible();
  await expect(godot).toHaveJSProperty('inert', true);
  expect(await godot.evaluate(el => el.contentWindow.__NULLROOM_MINIGAME_AUDIO_ACTIVE)).toBe(true);
  expect(await game.evaluate(el => el.inert)).toBe(false);

  await page.evaluate(() => window.dispatchEvent(new PopStateEvent('popstate')));
  await expect(game).toBeHidden();
  await expect(godot).toBeVisible();
  await expect(godot).toHaveJSProperty('inert', false);
  expect(await godot.evaluate(el => el.contentWindow.__NULLROOM_MINIGAME_AUDIO_ACTIVE)).toBe(false);
  expect(await godot.evaluate(el => el.contentWindow.__NULLROOM_HOST_RETURNED_FROM_LEGACY)).toBe(true);
});

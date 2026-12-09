const { test, expect } = require('@playwright/test');

test('电脑启动后小游戏 iframe 可见、获得焦点并能实际响应移动输入', async ({ page }) => {
  await page.goto('http://127.0.0.1:4173/index.html?title-test=1');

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

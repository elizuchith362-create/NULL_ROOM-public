const { test, expect } = require('@playwright/test');

const BASE = 'http://127.0.0.1:4173';

test('手动快捷进第六关启用实时帧循环、全屏布局和可操作的触屏按钮', async ({ page }) => {
  const pageErrors = [];
  page.on('pageerror', error => pageErrors.push(error.message));
  await page.addInitScript(() => {
    // Exercise the fixed-position fallback used by embedded browsers that reject fullscreen.
    HTMLElement.prototype.requestFullscreen = function () {
      return Promise.reject(new Error('fullscreen unavailable in test'));
    };
  });

  await page.goto(BASE + '/NULL_ROOM_AUTO_TEST_3_2_2.html');
  await page.locator('#quickLevel').selectOption('6');
  await page.locator('#quickStart').click();

  const frame = page.locator('#gameFrame');
  await expect(frame).toHaveAttribute('src', /DARK_RUINS_LEVEL6_V10_PLAYABLE_TEST\.html\?autotest=1&realtime=1/);
  await expect(page.locator('#gameStage')).toHaveClass(/fullscreen-stage/);
  await expect(page.locator('#gameFullscreenToggle')).toHaveText('退出全屏');

  await expect.poll(() => frame.evaluate(el => {
    const api = el.contentWindow.__NULLROOM_TEST__;
    return api ? api.getFullState().level : null;
  }), { timeout: 20000 }).toBe(6);

  const beforeKeyboard = await frame.evaluate(el => el.contentWindow.__NULLROOM_TEST__.getFullState().player.x);
  await page.evaluate(() => {
    document.body.tabIndex = 0;
    document.body.focus();
  });
  await page.keyboard.down('ArrowRight');
  await expect.poll(() => frame.evaluate(el => el.contentWindow.__NULLROOM_TEST__.getFullState().player.x), {
    timeout: 6000,
    message: '控制台转发的键盘输入没有推动 V10 玩家'
  }).toBeGreaterThan(beforeKeyboard + 5);
  await page.keyboard.up('ArrowRight');

  const beforeTouch = await frame.evaluate(el => el.contentWindow.__NULLROOM_TEST__.getFullState().player.x);
  const rightButton = page.frameLocator('#gameFrame').locator('#move [data-key="right"]');
  await rightButton.dispatchEvent('pointerdown', {
    pointerId: 51, pointerType: 'touch', isPrimary: true,
    button: 0, buttons: 1, clientX: 80, clientY: 80
  });
  await expect.poll(() => frame.evaluate(el => el.contentWindow.__NULLROOM_TEST__.getFullState().player.x), {
    timeout: 6000,
    message: 'V10 页面内的触屏右移按钮没有推动玩家'
  }).toBeGreaterThan(beforeTouch + 5);
  await rightButton.dispatchEvent('pointerup', {
    pointerId: 51, pointerType: 'touch', isPrimary: true,
    button: 0, buttons: 0, clientX: 80, clientY: 80
  });

  await page.locator('#gameFullscreenToggle').click();
  await expect(page.locator('#gameStage')).not.toHaveClass(/fullscreen-stage/);
  expect(pageErrors).toEqual([]);
});

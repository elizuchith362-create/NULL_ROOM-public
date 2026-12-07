const { test, expect } = require('@playwright/test');

const BASE = 'http://127.0.0.1:4173';

test('V10 第六关支持二段跳，并在落地后恢复两次跳跃', async ({ page }) => {
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  await page.goto(BASE + '/DARK_RUINS_LEVEL6_V10_PLAYABLE_TEST.html?autotest=1');
  await page.evaluate(() => window.__NULLROOM_TEST__.startV10Level6());

  const firstAndSecond = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.placePlayerOnPlatform(47, 700);

    api.autoInput({ jump: true });
    api.autoStep(1);
    api.autoInput({ jump: false });
    api.autoStep(8);
    const afterFirst = api.getFullState();

    api.autoInput({ jump: true });
    api.autoStep(1);
    const afterSecond = api.getFullState();
    api.autoInput({ jump: false });

    // A third press in the same airborne sequence must not grant another jump.
    api.autoInput({ jump: true });
    api.autoStep(1);
    api.autoInput({ jump: false });
    const afterThirdAttempt = api.getFullState();

    return { afterFirst, afterSecond, afterThirdAttempt };
  });

  expect(firstAndSecond.afterFirst.player.on).toBe(false);
  expect(firstAndSecond.afterFirst.player.jumpsRemaining).toBe(1);
  expect(firstAndSecond.afterSecond.player.jumpsRemaining).toBe(0);
  expect(firstAndSecond.afterSecond.player.vy).toBeLessThan(-3.5);
  expect(firstAndSecond.afterThirdAttempt.player.jumpsRemaining).toBe(0);

  const landed = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setPlayer({
      x: 700, y: -2280, vx: 0, vy: 3,
      on: false, standingPlatform: null, ignorePlatform: null,
      jumpsRemaining: 0
    });
    api.autoStep(1);
    return api.getFullState().player;
  });
  expect(landed.on).toBe(true);
  expect(landed.jumpsRemaining).toBe(2);
  expect(errors).toEqual([]);
});


const { test, expect } = require('@playwright/test');

test('玩家自動控制接口正常', async ({ page }) => {
  await page.goto(
    'http://127.0.0.1:4173/DARK_RUINS_IRON_OATH_BOSS_TEST_V8-1.html?autotest=1'
  );

  const initial = await page.evaluate(() => {
    return window.__NULLROOM_TEST__?.getFullState();
  });

  expect(initial).toBeTruthy();
  expect(initial.player).toBeTruthy();

  await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.autoInput({ right: true });
    api.autoStep(20);
    api.autoRelease();
  });

  const after = await page.evaluate(() => {
    return window.__NULLROOM_TEST__.getFullState();
  });

  expect(after.player).toBeTruthy();
  expect(Number.isFinite(after.player.x)).toBeTruthy();
  expect(Number.isFinite(after.player.y)).toBeTruthy();
});

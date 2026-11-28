
const { test, expect } = require('@playwright/test');

test('DARK RUINS 遊戲可以正常啟動', async ({ page }) => {
  const errors = [];

  page.on('pageerror', error => {
    errors.push(error.message);
  });

  await page.goto(
    'http://127.0.0.1:4173/DARK_RUINS_IRON_OATH_BOSS_TEST_V8-1.html?autotest=1'
  );

  await expect(page.locator('canvas')).toBeVisible();

  await page.waitForTimeout(1000);

  expect(errors).toEqual([]);
});

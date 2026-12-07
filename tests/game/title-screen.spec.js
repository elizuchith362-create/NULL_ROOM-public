const { test, expect } = require('@playwright/test');

test('标题界面以郊区道路为主视觉，并成功加载像素恐怖背景', async ({ page, request }) => {
  await page.goto('http://127.0.0.1:4173/index.html');
  const title = page.locator('#titleScreen');
  await expect(title).toBeVisible();

  const background = await title.evaluate(element => getComputedStyle(element).backgroundImage);
  expect(background).toContain('title-screen-rural-pixel-horror-clean.jpg');

  const response = await request.get('http://127.0.0.1:4173/title-screen-rural-pixel-horror-clean.jpg');
  expect(response.ok()).toBeTruthy();
  expect(response.headers()['content-type']).toContain('image/jpeg');
  expect((await response.body()).length).toBeGreaterThan(1000);

  await expect(page.locator('#newGameBtn')).toBeVisible();
  await expect(page.locator('#continueBtn')).toBeVisible();
  await expect(page.locator('#settingsBtn')).toBeVisible();
});

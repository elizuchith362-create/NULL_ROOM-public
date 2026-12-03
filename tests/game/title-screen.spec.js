const { test, expect } = require('@playwright/test');

test('NULL ROOM 标题界面保留存档入口并可打开设置面板', async ({ page }) => {
  await page.goto('http://127.0.0.1:4173/index.html');
  const title = page.locator('#titleScreen');
  await expect(title).toBeVisible();
  await expect(page.locator('#titleEyebrow')).toHaveText('A ROOM THAT REMEMBERS');
  await expect(page.locator('#gameTitle')).toHaveText('你思故我在');
  await expect(page.locator('#newGameBtn')).toBeVisible();
  await expect(page.locator('#continueBtn')).toBeVisible();
  await expect(page.locator('#settingsBtn')).toBeVisible();

  await page.locator('#settingsBtn').click();
  await expect(page.locator('#settingsPanel')).toBeVisible();
  await page.locator('#settingsClose').click();
  await expect(page.locator('#settingsPanel')).toBeHidden();
  await expect(title).toBeVisible();
});


test('标题背景使用干净版郊区道路像素图，且图片资源可正常加载', async ({ page, request }) => {
  await page.goto('http://127.0.0.1:4173/index.html');
  const background = await page.locator('#titleScreen').evaluate(element =>
    getComputedStyle(element).backgroundImage
  );
  expect(background).toContain('title-screen-rural-pixel-horror-clean.jpg');

  const response = await request.get(
    'http://127.0.0.1:4173/title-screen-rural-pixel-horror-clean.jpg'
  );
  expect(response.ok()).toBeTruthy();
  expect(response.headers()['content-type']).toContain('image/jpeg');
  expect((await response.body()).length).toBeGreaterThan(1000);
});

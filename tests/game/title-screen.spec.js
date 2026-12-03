const { test, expect } = require('@playwright/test');

test('NULL ROOM title artwork loads and its four menu hotspots are wired', async ({ page, request }) => {
  await page.goto('http://127.0.0.1:4173/index.html');

  const title = page.locator('#titleScreen');
  await expect(title).toBeVisible();
  await expect(page.locator('#titleArtwork')).toBeVisible();

  const background = await page.locator('#titleArtwork').evaluate(element =>
    getComputedStyle(element).backgroundImage
  );
  expect(background).toContain('title-screen-rural-pixel-horror-clean.png');

  const asset = await request.get('http://127.0.0.1:4173/title-screen-rural-pixel-horror-clean.png');
  expect(asset.ok()).toBeTruthy();
  expect(asset.headers()['content-type']).toContain('image/png');
  expect((await asset.body()).length).toBeGreaterThan(100000);

  await expect(page.locator('#continueBtn')).toBeDisabled();
  await page.locator('#titleAudioBtn').click();
  await page.locator('#settingsBtn').click();
  await expect(page.locator('#settingsAudio')).toHaveText('关闭');
  await page.locator('#settingsClose').click();
  await page.locator('#settingsBtn').click();
  await expect(page.locator('#settingsPanel')).toBeVisible();
  await page.locator('#settingsClose').click();
  await expect(page.locator('#settingsPanel')).toBeHidden();

  await page.locator('#quitBtn').click();
  await expect(page.locator('#exitPanel')).toBeVisible();
  await page.locator('#exitReturnBtn').click();
  await expect(page.locator('#exitPanel')).toBeHidden();
  await expect(title).toBeVisible();
});

test('new-game hotspot leaves the title screen and enters the opening flow', async ({ page }) => {
  await page.goto('http://127.0.0.1:4173/index.html');
  await page.locator('#newGameBtn').click();
  await expect(page.locator('#titleScreen')).toBeHidden();
});

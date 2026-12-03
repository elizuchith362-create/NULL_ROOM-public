const { test, expect } = require('@playwright/test');

test('NULL ROOM title artwork loads and its four menu hotspots are wired', async ({ page, request }) => {
  await page.goto('http://127.0.0.1:4173/index.html?title-test=1');

  const title = page.locator('#titleScreen');
  await expect(title).toBeVisible();
  expect(await page.evaluate(() => window.NULLROOM_GODOT_HOST.enabled)).toBe(false);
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
  await page.goto('http://127.0.0.1:4173/index.html?title-test=1');
  await page.locator('#newGameBtn').click();
  await expect(page.locator('#titleScreen')).toBeHidden();
  await expect(page.locator('#dialogueOverlay')).toBeVisible();
  await expect(page.locator('#dialogueText')).toContainText('你通过你的电脑下了不少游戏');
});

test('continue hotspot is enabled by an existing save and enters the room', async ({ page }) => {
  await page.addInitScript(() => {
    localStorage.setItem('nullroom_save_v1', JSON.stringify({
      save_exists: true,
      opening_story_seen: true
    }));
  });
  await page.goto('http://127.0.0.1:4173/index.html?title-test=1');
  await expect(page.locator('#continueBtn')).toBeEnabled();
  await page.locator('#continueBtn').click();
  await expect(page.locator('#titleScreen')).toBeHidden();
});


test('direct Godot export URL routes players through the real title shell', async ({ page }) => {
  await page.goto('http://127.0.0.1:4173/godot/index.html?entry-test=1', {
    waitUntil: 'domcontentloaded'
  });

  await expect(page).toHaveURL('http://127.0.0.1:4173/index.html?entry-test=1');
  await expect(page.locator('#titleScreen')).toBeVisible();
  await expect(page.locator('#godotWorldFrame')).toHaveCount(1);
  expect(await page.evaluate(() => window.NULLROOM_GODOT_HOST.enabled)).toBe(true);
});

test('new game reveals the actual 3D world behind the opening sequence', async ({ page }) => {
  test.setTimeout(120000);
  await page.goto('http://127.0.0.1:4173/index.html?e2e=1', {
    waitUntil: 'domcontentloaded'
  });

  await expect(page.locator('#titleScreen')).toBeVisible();
  await expect(page.locator('#newGameBtn')).toBeEnabled();
  await expect(page.locator('#godotWorldFrame')).toHaveCSS('display', 'block');
  await expect.poll(
    () => page.evaluate(() => window.NULLROOM_GODOT_HOST?.ready === true),
    { timeout: 90000, message: 'The embedded 3D world did not finish its real Godot startup' }
  ).toBe(true);

  await page.locator('#newGameBtn').click();
  await expect(page.locator('#titleScreen')).toBeHidden();
  await expect(page.locator('#dialogueOverlay')).toBeVisible();
  await expect(page.locator('#godotWorldFrame')).toBeVisible();
  await expect.poll(
    () => page.evaluate(() => window.NULLROOM_GODOT_HOST?.getStatus().visible === true)
  ).toBe(true);
});

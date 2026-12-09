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
  expect(background).toContain('title-background.webp');

  const asset = await request.get('http://127.0.0.1:4173/title-background.webp');
  expect(asset.ok()).toBeTruthy();
  expect(asset.headers()['content-type']).toContain('image/webp');
  expect((await asset.body()).length).toBeGreaterThan(0);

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


test('title yellow marker is hidden at rest and follows the current pointer only', async ({ page }) => {
  await page.goto('http://127.0.0.1:4173/index.html?title-test=1');
  const newGame = page.locator('#newGameBtn');
  const settings = page.locator('#settingsBtn');
  const dotOpacity = locator => locator.evaluate(el => getComputedStyle(el, '::before').opacity);

  await expect.poll(() => dotOpacity(newGame)).toBe('0');
  await expect.poll(() => dotOpacity(settings)).toBe('0');

  await newGame.hover();
  await expect.poll(() => dotOpacity(newGame)).toBe('1');
  await expect.poll(() => dotOpacity(settings)).toBe('0');

  await settings.hover();
  await expect.poll(() => dotOpacity(settings)).toBe('1');
  await expect.poll(() => dotOpacity(newGame)).toBe('0');

  await page.locator('#titleBrand').hover();
  await expect.poll(() => dotOpacity(settings)).toBe('0');
  await expect.poll(() => dotOpacity(newGame)).toBe('0');

  await newGame.dispatchEvent('pointerdown', { pointerType: 'touch', pointerId: 7 });
  await expect.poll(() => dotOpacity(newGame)).toBe('1');
  await newGame.dispatchEvent('pointerup', { pointerType: 'touch', pointerId: 7 });
  await expect.poll(() => dotOpacity(newGame)).toBe('0');
});

test('keyboard Enter activates a focused title button exactly once', async ({ page }) => {
  await page.goto('http://127.0.0.1:4173/index.html?title-test=1');
  await page.evaluate(() => {
    window.__settingsActivationCount = 0;
    document.querySelector('#settingsBtn').addEventListener('click', () => {
      window.__settingsActivationCount += 1;
    });
  });

  // Continue is disabled without a save, so keyboard navigation must skip it.
  await page.keyboard.press('ArrowRight');
  await expect(page.locator('#newGameBtn')).toBeFocused();
  await page.keyboard.press('ArrowRight');
  await expect(page.locator('#settingsBtn')).toBeFocused();
  await page.keyboard.press('Enter');
  await expect(page.locator('#settingsPanel')).toBeVisible();
  expect(await page.evaluate(() => window.__settingsActivationCount)).toBe(1);
});

test('direct Godot export URL routes players through the real title shell', async ({ page }) => {
  await page.goto('http://127.0.0.1:4173/godot/index.html?entry-test=1', {
    waitUntil: 'domcontentloaded'
  });

  await expect(page).toHaveURL('http://127.0.0.1:4173/index.html?entry-test=1');
  await expect(page.locator('#titleScreen')).toBeVisible();
  expect(await page.evaluate(() => window.NULLROOM_GODOT_HOST.enabled)).toBe(true);
  // A direct visit to the engine export routes to the title shell without
  // eagerly downloading the 3D world before the player starts a room session.
  await expect(page.locator('#godotWorldFrame')).toHaveCount(0);
});

test('new game lazily starts and reveals the actual 3D world behind the opening sequence', async ({ page }) => {
  test.setTimeout(300000);
  await page.goto('http://127.0.0.1:4173/index.html?e2e=1', {
    waitUntil: 'domcontentloaded'
  });

  await expect(page.locator('#titleScreen')).toBeVisible();
  await expect(page.locator('#newGameBtn')).toBeEnabled();
  await expect(page.locator('#godotWorldFrame')).toHaveCount(0);

  // Choosing New Game creates the Godot iframe and starts its bounded loading
  // window; the title remains in front until the real world-ready handshake.
  await page.locator('#newGameBtn').click();
  await expect(page.locator('#titleLoading')).toHaveClass(/show/);
  await expect.poll(
    () => page.evaluate(() => window.NULLROOM_GODOT_HOST?.ready === true),
    { timeout: 240000, intervals: [500, 1000, 2000], message: 'The embedded 3D world did not finish its real Godot startup' }
  ).toBe(true);
  await expect(page.locator('#titleScreen')).toBeHidden();
  await expect(page.locator('#dialogueOverlay')).toBeVisible();
  await expect(page.locator('#dialogueText')).toContainText('你通过你的电脑下了不少游戏', { timeout: 25000 });
  await expect(page.locator('#godotWorldFrame')).toBeVisible();
  await expect.poll(
    () => page.evaluate(() => window.NULLROOM_GODOT_HOST?.getStatus().visible === true)
  ).toBe(true);
});


test('3D room startup survives Android-style mobile landscape emulation', async ({ browser }) => {
  test.setTimeout(300000);
  const context = await browser.newContext({
    viewport: { width: 915, height: 412 },
    deviceScaleFactor: 3,
    isMobile: true,
    hasTouch: true,
    userAgent: 'Mozilla/5.0 (Linux; Android 15; Mobile) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36'
  });
  const page = await context.newPage();
  const runtimeErrors = [];
  page.on('pageerror', error => runtimeErrors.push(error.message));
  page.on('console', message => {
    if (message.type() === 'error') runtimeErrors.push(message.text());
  });

  try {
    await page.goto('http://127.0.0.1:4173/index.html?e2e=1', {
      waitUntil: 'domcontentloaded'
    });
    await expect(page.locator('#newGameBtn')).toBeEnabled();
    await page.locator('#newGameBtn').click();
    await expect(page.locator('#titleLoading')).toHaveClass(/show/);

    await expect.poll(() => page.evaluate(() => {
      const status = window.NULLROOM_GODOT_HOST?.getStatus?.();
      return status?.ready === true || !!status?.worldError;
    }), {
      timeout: 240000,
      intervals: [500, 1000, 2000],
      message: 'Android-style browser did not complete Godot Web startup'
    }).toBe(true);

    const status = await page.evaluate(() => window.NULLROOM_GODOT_HOST.getStatus());
    expect(status.ready, `Android-style Godot startup failed: ${status.worldError || 'no world-ready handshake'}`).toBe(true);
    expect(status.startupStage).toBe('3D 世界已就绪');
    expect(status.startupElapsedMs).toBeGreaterThan(0);
    expect(status.loadProgress?.current).toBeGreaterThan(0);
    expect(status.loadProgress?.expected).toBeGreaterThan(0);
    expect(status.e2eState?.mobile_controls).toBe(true);
    await expect(page.locator('#godotWorldFrame')).toBeVisible();
    await expect(page.locator('#titleScreen')).toBeHidden();
    expect(runtimeErrors).toEqual([]);
  } finally {
    await context.close();
  }
});

const { test, expect } = require('@playwright/test');

test('NULL ROOM title artwork loads and its four menu hotspots are wired', async ({ page, request }) => {
  await page.goto('http://127.0.0.1:4173/index.html?title-test=1');

  const title = page.locator('#titleScreen');
  await expect(title).toBeVisible();
  expect(await page.evaluate(() => window.NULLROOM_GODOT_HOST.enabled)).toBe(false);
  await expect(page.locator('#titleArtwork')).toBeVisible();

  // The title shell must not download the large room panoramas or boot the
  // hidden legacy minigame iframe before the player enters the game.
  const frame = page.locator('#gameFrame');
  await expect(frame).not.toHaveAttribute('src', /.+/);
  await expect(frame).toHaveAttribute('data-src', 'dark_ruins_v4.html');
  const initialResources = await page.evaluate(() =>
    performance.getEntriesByType('resource').map(entry => new URL(entry.name).pathname)
  );
  expect(initialResources).not.toContain('/dark_ruins_v4.html');
  expect(initialResources.filter(path => /\/(bedroom_scene|bedroom_scene_lights_off|hallway_scene|kitchen_scene|kitchen_fridge_open)\.png$/.test(path))).toEqual([]);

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



test('title screen remains visible when the optional Google Fonts CDN is unavailable', async ({ page }) => {
  await page.route('https://fonts.googleapis.com/**', route => route.abort());
  await page.route('https://fonts.gstatic.com/**', route => route.abort());
  await page.goto('http://127.0.0.1:4173/index.html?title-font-fallback-test=1', {
    waitUntil: 'domcontentloaded'
  });
  await expect(page.locator('#titleScreen')).toBeVisible();
  await expect(page.locator('#titleBrand')).toBeVisible();
  await expect(page.locator('#newGameBtn')).toBeVisible();
});


test('portrait mobile can see and operate the title menu without a blocking rotate overlay', async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 844 });
  await page.goto('http://127.0.0.1:4173/index.html?title-portrait-test=1');

  await expect(page.locator('#titleScreen')).toBeVisible();
  await expect(page.locator('#titleArtwork')).toBeVisible();
  await expect(page.locator('#titleBrand')).toBeVisible();
  await expect(page.locator('#newGameBtn')).toBeVisible();
  const menuBounds = await page.locator('#titleMenu').boundingBox();
  expect(menuBounds).not.toBeNull();
  expect(menuBounds.y).toBeGreaterThan(0);
  expect(menuBounds.y + menuBounds.height).toBeLessThan(844);
  await expect(page.locator('#rotate')).toBeVisible();
  await expect(page.locator('#rotate')).toHaveCSS('pointer-events', 'none');

  const columns = await page.locator('#titleMenu').evaluate(element =>
    getComputedStyle(element).gridTemplateColumns
  );
  expect(columns.trim().split(/\s+/)).toHaveLength(2);

  await page.locator('#settingsBtn').click();
  await expect(page.locator('#settingsPanel')).toBeVisible();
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

test('direct Godot export URL routes players through the real title shell and starts on demand', async ({ page }) => {
  await page.addInitScript(() => {
    localStorage.setItem('nullroom_save_v1', JSON.stringify({
      save_exists: true,
      opening_story_seen: true
    }));
  });

  await page.goto('http://127.0.0.1:4173/godot/index.html?entry-test=1', {
    waitUntil: 'domcontentloaded'
  });

  await expect(page).toHaveURL('http://127.0.0.1:4173/index.html?entry-test=1');
  await expect(page.locator('#titleScreen')).toBeVisible();
  expect(await page.evaluate(() => window.NULLROOM_GODOT_HOST.enabled)).toBe(true);
  // Godot intentionally starts only after a title-menu action, not behind
  // the idle title screen.
  await expect(page.locator('#godotWorldFrame')).toHaveCount(0);

  await page.locator('#continueBtn').click();
  const worldFrame = page.locator('#godotWorldFrame');
  await expect(worldFrame).toBeAttached();
  await expect(worldFrame).toHaveCSS('display', 'block');
  await expect.poll(
    () => page.evaluate(() => window.NULLROOM_GODOT_HOST?.ready === true),
    { timeout: 90000, message: 'Direct Godot URL did not start the embedded 3D bedroom after Continue' }
  ).toBe(true);
  await expect(page.locator('#titleScreen')).toBeHidden();
});

test('new game starts the 3D world on demand behind the opening sequence', async ({ page }) => {
  test.setTimeout(120000);
  await page.goto('http://127.0.0.1:4173/index.html?e2e=1', {
    waitUntil: 'domcontentloaded'
  });

  await expect(page.locator('#titleScreen')).toBeVisible();
  await expect(page.locator('#newGameBtn')).toBeEnabled();
  await expect(page.locator('#godotWorldFrame')).toHaveCount(0);

  await page.locator('#newGameBtn').click();
  const worldFrame = page.locator('#godotWorldFrame');
  await expect(worldFrame).toBeAttached();
  await expect(worldFrame).toHaveCSS('display', 'block');
  await expect.poll(
    () => page.evaluate(() => window.NULLROOM_GODOT_HOST?.ready === true),
    { timeout: 90000, message: 'The embedded 3D world did not finish its real Godot startup after New Game' }
  ).toBe(true);

  const startupStatus = await page.evaluate(() => window.NULLROOM_GODOT_HOST?.getStatus());
  expect(startupStatus?.startupStage).toBe('3D 世界已就绪');
  expect(Number(startupStatus?.startupElapsedMs || 0)).toBeGreaterThan(0);
  expect(Number(startupStatus?.loadProgress?.current || 0)).toBeGreaterThan(0);
  expect(Number(startupStatus?.loadProgress?.expected || 0)).toBeGreaterThan(0);

  await expect(page.locator('#titleScreen')).toBeHidden();
  await expect(page.locator('#dialogueOverlay')).toBeVisible();
  await expect(page.locator('#dialogueText')).toContainText('你通过你的电脑下了不少游戏');
  await expect(worldFrame).toBeVisible();
  await expect.poll(
    () => page.evaluate(() => window.NULLROOM_GODOT_HOST?.getStatus().visible === true)
  ).toBe(true);
});

test('title buttons play one decoded click, obey mute, and ignore disabled Continue', async ({ browser }) => {
  const context = await browser.newContext({ hasTouch: true, viewport: { width: 915, height: 412 } });
  const page = await context.newPage();
  await page.addInitScript(() => {
    window.titleClickSounds = 0;
    document.addEventListener('playing', (event) => {
      if (event.target.id === 'titleMenuClick') window.titleClickSounds++;
    }, true);
  });
  await page.goto('http://127.0.0.1:4173/');
  await expect(page.locator('#continueBtn')).toBeDisabled();
  await page.locator('#continueBtn').evaluate((button) => button.click());
  expect(await page.evaluate(() => window.titleClickSounds)).toBe(0);
  await page.locator('#settingsBtn').tap();
  await expect.poll(() => page.evaluate(() => window.titleClickSounds)).toBe(1);
  await page.waitForFunction(() => document.querySelector('#titleMenuClick').ended);
  await page.locator('#settingsClose').tap();
  await expect.poll(() => page.evaluate(() => window.titleClickSounds)).toBe(2);
  await page.waitForFunction(() => document.querySelector('#titleMenuClick').ended);
  await page.locator('#titleAudioBtn').tap();
  await expect(page.locator('#titleAudioBtn')).toHaveAttribute('aria-pressed','false');
  await page.locator('#quitBtn').tap();
  await expect(page.locator('#exitPanel')).toBeVisible();
  expect(await page.evaluate(() => window.titleClickSounds)).toBe(2);
  await context.close();
});

test('settings and exit block background title controls until closed', async ({ page }) => {
  await page.goto('http://127.0.0.1:4173/index.html?title-test=1');
  await page.locator('#settingsBtn').click();
  await expect(page.locator('#settingsPanel')).toBeVisible();
  for (const name of ['continueBtn', 'newGameBtn', 'settingsBtn', 'quitBtn', 'titleAudioBtn']) {
    await expect(page.locator('#' + name)).toBeDisabled();
  }
  await page.locator('#newGameBtn').dispatchEvent('click');
  await page.locator('#quitBtn').dispatchEvent('click');
  await page.keyboard.press('ArrowRight');
  await expect(page.locator('#exitPanel')).toBeHidden();
  await expect(page.locator('#settingsPanel')).toBeVisible();
  await expect(page.locator('#settingsClose')).toBeFocused();
  await page.keyboard.press('Escape');
  await expect(page.locator('#settingsPanel')).toBeHidden();
  await expect(page.locator('#settingsBtn')).toBeFocused();
  await expect(page.locator('#newGameBtn')).toBeEnabled();
  await expect(page.locator('#continueBtn')).toBeDisabled();
  await page.locator('#quitBtn').click();
  await expect(page.locator('#exitPanel')).toBeVisible();
  await expect(page.locator('#newGameBtn')).toBeDisabled();
  await page.locator('#exitReturnBtn').click();
  await expect(page.locator('#exitPanel')).toBeHidden();
  await expect(page.locator('#newGameBtn')).toBeEnabled();
});

test('3D startup blocks double actions, preserves saves on failure, and can retry', async ({ browser }) => {
  const context = await browser.newContext({ hasTouch: true, viewport: { width: 915, height: 412 } });
  const page = await context.newPage();
  let frameLoads = 0;
  await page.addInitScript(() => {
    const original = { save_exists: true, opening_story_seen: true, launch_test_marker: 451 };
    if (!localStorage.getItem('nullroom_save_v1')) localStorage.setItem('nullroom_save_v1', JSON.stringify(original));
  });
  await page.route('**/godot/index.html*', async route => {
    frameLoads++;
    await route.fulfill({ contentType: 'text/html', body: '<!doctype html><title>Test Godot frame</title>' });
  });
  await page.goto('http://127.0.0.1:4173/index.html');
  const frame = page.frameLocator('#godotWorldFrame');
  const sendFromWorld = (action, detail) => frame.locator('body').evaluate((_, x) => {
    parent.postMessage({ type: 'nullroom-godot', version: 1, ...x }, location.origin);
  }, { action, detail });
  await page.locator('#newGameBtn').tap();
  await expect.poll(() => frameLoads).toBe(1);
  await expect(page.locator('#titleLoading')).toContainText('卧室');
  for (const name of ['continueBtn', 'newGameBtn', 'settingsBtn', 'quitBtn', 'titleAudioBtn']) {
    await expect(page.locator('#' + name)).toBeDisabled();
    await page.locator('#' + name).dispatchEvent('click');
  }
  await page.keyboard.press('Enter');
  await expect(page.locator('#settingsPanel')).toBeHidden();
  await expect(page.locator('#exitPanel')).toBeHidden();
  await expect(page.locator('#titleAudioBtn')).toHaveAttribute('aria-pressed', 'true');
  expect(frameLoads).toBe(1);
  await sendFromWorld('world-error', 'deliberate test failure');
  await expect(page.locator('#titleLoading')).toContainText('失败');
  await expect(page.locator('#newGameBtn')).toBeEnabled();
  await expect(page.locator('#continueBtn')).toBeEnabled();
  expect(await page.evaluate(() => JSON.parse(localStorage.getItem('nullroom_save_v1')).launch_test_marker)).toBe(451);
  await page.locator('#continueBtn').tap();
  await expect.poll(() => frameLoads).toBe(2);
  await expect(page.locator('#newGameBtn')).toBeDisabled();
  await sendFromWorld('world-ready', 'retry ready');
  await expect(page.locator('#titleScreen')).toBeHidden();
  await expect(page.locator('#godotWorldFrame')).toHaveJSProperty('inert', false);
  await expect(page.locator('#dialogueOverlay')).toBeHidden();
  expect(await page.evaluate(() => JSON.parse(localStorage.getItem('nullroom_save_v1')).launch_test_marker)).toBe(451);
  await context.close();
});

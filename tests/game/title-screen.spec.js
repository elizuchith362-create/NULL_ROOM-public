const { test, expect } = require('@playwright/test');

test('NULL ROOM title artwork remains untouched; only the hidden selection dot appears on hover', async ({ page, request }) => {
  await page.goto('http://127.0.0.1:4173/index.html?title-test=1');

  const title = page.locator('#titleScreen');
  const artwork = page.locator('#titleArtwork');
  await expect(title).toBeVisible();
  expect(await page.evaluate(() => window.NULLROOM_GODOT_HOST.enabled)).toBe(false);
  await expect(artwork).toBeVisible();

  // The artwork already contains the title, menu labels and sound icon.
  // The page must not draw a second text-based title/menu over it.
  await expect(page.locator('#titleHeading')).toHaveCount(0);
  const menuButtons = page.locator('#titleMenu > button');
  await expect(menuButtons).toHaveCount(4);
  await expect(menuButtons.nth(0)).toHaveAttribute('aria-label', '继续游戏');
  await expect(menuButtons.nth(1)).toHaveAttribute('aria-label', '新游戏');
  await expect(menuButtons.nth(2)).toHaveAttribute('aria-label', '设置');
  await expect(menuButtons.nth(3)).toHaveAttribute('aria-label', '离开');

  const artworkStyle = await artwork.evaluate(element => {
    const style = getComputedStyle(element);
    const mask = getComputedStyle(element, '::before');
    return {
      backgroundImage: style.backgroundImage,
      backgroundSize: style.backgroundSize,
      maskImage: mask.backgroundImage
    };
  });
  expect(artworkStyle.backgroundImage).toContain('title-screen-rural-pixel-horror-clean.png');
  expect(artworkStyle.backgroundSize).toBe('100% 100%');
  expect(artworkStyle.maskImage).toContain('radial-gradient');

  const asset = await request.get('http://127.0.0.1:4173/title-screen-rural-pixel-horror-clean.png');
  expect(asset.ok()).toBeTruthy();
  expect(asset.headers()['content-type']).toContain('image/png');
  expect((await asset.body()).length).toBeGreaterThan(0);

  // Selection marker is hidden at rest and appears only over the pointed option.
  const newGameButton = menuButtons.nth(1);
  const dotVisibility = () => newGameButton.evaluate(element =>
    getComputedStyle(element, '::after').visibility
  );
  expect(await dotVisibility()).toBe('hidden');
  await newGameButton.hover();
  await expect.poll(() => newGameButton.evaluate(element =>
    element.classList.contains('is-pointed')
  )).toBe(true);
  await expect.poll(dotVisibility).toBe('visible');
  await page.mouse.move(12, 12);
  await expect.poll(() => newGameButton.evaluate(element =>
    element.classList.contains('is-pointed')
  )).toBe(false);
  await expect.poll(dotVisibility).toBe('hidden');

  // Audio control is an invisible hotspot over the speaker icon baked into the artwork.
  await expect(page.locator('#titleAudioBtn')).toHaveCSS('font-size', '0px');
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


test('title selection dot is temporary on touch devices', async ({ browser }) => {
  const context = await browser.newContext({
    viewport: { width: 390, height: 844 },
    deviceScaleFactor: 3,
    isMobile: true,
    hasTouch: true
  });
  const page = await context.newPage();
  try {
    await page.goto('http://127.0.0.1:4173/index.html?title-touch-test=1');

    expect(await page.evaluate(() =>
      window.matchMedia('(hover: hover) and (pointer: fine)').matches
    )).toBe(false);

    const settingsButton = page.locator('#titleMenu > button').nth(2);
    const dotVisibility = () => settingsButton.evaluate(element =>
      getComputedStyle(element, '::after').visibility
    );
    expect(await dotVisibility()).toBe('hidden');

    await page.evaluate(() => {
      const button = document.querySelectorAll('#titleMenu > button')[2];
      window.__titleTouchDotEvents = [];
      button.addEventListener('pointerdown', event => {
        window.__titleTouchDotEvents.push({
          pointerType: event.pointerType,
          visibility: getComputedStyle(button, '::after').visibility
        });
      });
    });

    await settingsButton.tap();
    await expect(page.locator('#settingsPanel')).toBeVisible();
    const touchDown = await page.evaluate(() => window.__titleTouchDotEvents[0]);
    expect(touchDown).toEqual({ pointerType: 'touch', visibility: 'visible' });

    await expect.poll(dotVisibility).toBe('hidden');
    await expect(settingsButton).not.toHaveClass(/is-pointed/);
  } finally {
    await context.close();
  }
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
  await expect(page.locator('#dialogueText')).toContainText('你通过你的电脑下了不少游戏');
  await expect(page.locator('#godotWorldFrame')).toBeVisible();
  await expect.poll(
    () => page.evaluate(() => window.NULLROOM_GODOT_HOST?.getStatus().visible === true)
  ).toBe(true);
});

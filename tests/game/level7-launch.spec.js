const { test, expect } = require('@playwright/test');

test('the room launches original Level 6, saves its win and opens Sky Prison on re-entry', async ({ page }) => {
  await page.addInitScript(() => {
    if (location.pathname.endsWith('/index.html') && !localStorage.getItem('nullroom_save_v1')) {
      localStorage.setItem('nullroom_save_v1', JSON.stringify({
        save_exists: true, dark_ruins_level6_unlocked: true, dark_ruins_level: 6, previousRoomFlag: true,
      }));
    }
  });
  await page.goto('http://127.0.0.1:4173/index.html?title-test=1&classic=1');
  const frame = page.locator('#gameFrame');
  const start = page.frameLocator('#gameFrame').locator('#startbtn');
  const save = () => page.evaluate(() => JSON.parse(localStorage.getItem('nullroom_save_v1')));

  await expect(frame).not.toHaveAttribute('src', /.+/);
  expect(await page.evaluate(() => window.NULLROOM_LEGACY_ROOM.openGame())).toBe(true);
  await expect(frame).toHaveAttribute('src', 'dark_ruins_v4.html');
  await expect(start).toContainText('第六关');

  await page.frameLocator('#gameFrame').locator('body').evaluate(() => {
    parent.postMessage({ type: 'dark-ruins-result', result: 'won', level: 6 }, location.origin);
  });
  await expect.poll(save).toMatchObject({
    previousRoomFlag: true, dark_ruins_level6_complete: true, dark_ruins_level7_unlocked: true, dark_ruins_level: 7,
  });
  await page.locator('#returnRoom').evaluate(button => button.click());

  expect(await page.evaluate(() => window.NULLROOM_LEGACY_ROOM.openGame())).toBe(true);
  await expect(frame).toHaveAttribute('src', 'dark_ruins_level7.html');
  await expect(start).toContainText('天空牢狱');
  await expect(frame).toBeFocused();

  await page.frameLocator('#gameFrame').locator('body').evaluate(() => {
    parent.postMessage({ type: 'dark-ruins-result', result: 'won', level: 7 }, location.origin);
  });
  await expect.poll(save).toMatchObject({
    previousRoomFlag: true, dark_ruins_level6_complete: true, dark_ruins_level7_unlocked: true,
    dark_ruins_level7_complete: true, dark_ruins_level8_unlocked: true, dark_ruins_level: 8,
  });
});

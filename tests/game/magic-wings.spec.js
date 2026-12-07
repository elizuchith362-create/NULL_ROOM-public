const { test, expect } = require('@playwright/test');

const BASE = 'http://127.0.0.1:4173';

test('魔法翅膀可持续飞行、八方向控制并在松开方向键时悬停', async ({ page }) => {
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  await page.goto(BASE + '/DARK_RUINS_LEVEL6_V10_PLAYABLE_TEST.html?autotest=1');
  await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.startV10Level6();
    api.selectParkour('wings');
    api.setPlayer({
      x: 500, y: 40, vx: 0, vy: 0, launchVx: 0,
      on: false, standingPlatform: null, ignorePlatform: null
    });
  });

  const activated = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.autoInput({ parkour: true });
    api.autoStep(1);
    api.autoInput({ parkour: false });
    return api.getFullState();
  });
  expect(activated.parkourSkill).toBe('wings');
  expect(activated.magicType).toBe('fireball');
  expect(activated.wingsActive).toBe(true);
  expect(await page.locator('#parkourStatus').textContent()).toContain('飞行');

  const beforeUp = activated.player.y;
  const afterUp = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.autoInput({ up: true });
    api.autoStep(12);
    api.autoInput({ up: false });
    return api.getFullState();
  });
  expect(afterUp.player.y).toBeLessThan(beforeUp - 20);

  const hoverStartY = afterUp.player.y;
  const hover = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.autoStep(30);
    return api.getFullState();
  });
  expect(hover.wingsActive).toBe(true);
  expect(Math.abs(hover.player.y - hoverStartY)).toBeLessThan(0.01);
  expect(hover.player.vy).toBe(0);

  const beforeDiagonal = hover.player;
  const diagonal = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.autoInput({ up: true, right: true });
    api.autoStep(10);
    api.autoInput({ up: false, right: false });
    return api.getFullState();
  });
  expect(diagonal.player.x).toBeGreaterThan(beforeDiagonal.x + 14);
  expect(diagonal.player.y).toBeLessThan(beforeDiagonal.y - 14);
  expect(Math.abs(Math.abs(diagonal.player.x - beforeDiagonal.x) - Math.abs(diagonal.player.y - beforeDiagonal.y))).toBeLessThan(0.1);

  const beforeLeft = diagonal.player.x;
  const left = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.autoInput({ left: true });
    api.autoStep(10);
    api.autoInput({ left: false });
    return api.getFullState();
  });
  expect(left.player.x).toBeLessThan(beforeLeft - 20);

  const beforeDown = left.player.y;
  const down = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.autoInput({ down: true });
    api.autoStep(10);
    api.autoInput({ down: false });
    return api.getFullState();
  });
  expect(down.player.y).toBeGreaterThan(beforeDown + 20);

  const disabled = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.autoInput({ parkour: true });
    api.autoStep(1);
    api.autoInput({ parkour: false });
    return api.getFullState();
  });
  expect(disabled.wingsActive).toBe(false);
  const yAfterDisable = disabled.player.y;
  const gravityResumed = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.autoStep(1);
    return api.getFullState();
  });
  expect(gravityResumed.player.y).toBeGreaterThan(yAfterDisable);
  expect(errors).toEqual([]);
});


test('魔法翅膀飞行 5 秒后自动结束并进入 10 秒冷却', async ({ page }) => {
  await page.goto(BASE + '/DARK_RUINS_LEVEL6_V10_PLAYABLE_TEST.html?autotest=1');
  await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.startV10Level6();
    api.selectParkour('wings');
    api.setPlayer({ x: 500, y: 40, vx: 0, vy: 0, launchVx: 0, on: false, standingPlatform: null });
    api.autoInput({ parkour: true });
    api.autoStep(1);
    api.autoInput({ parkour: false });
  });

  const initial = await page.evaluate(() => window.__NULLROOM_TEST__.getFullState());
  expect(initial.wingsActive).toBe(true);
  expect(initial.wingsFlightTimer).toBe(299);

  const almostDone = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.autoStep(298);
    return api.getFullState();
  });
  expect(almostDone.wingsActive).toBe(true);
  expect(almostDone.wingsFlightTimer).toBe(1);
  expect(await page.locator('#parkourStatus').textContent()).toContain('飞行');

  const expired = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.autoStep(1);
    return api.getFullState();
  });
  expect(expired.wingsActive).toBe(false);
  expect(expired.wingsCooldown).toBe(600);
  await page.evaluate(() => window.__NULLROOM_TEST__.autoStep(6));
  expect(await page.locator('#parkourStatus').textContent()).toContain('冷却');

  const blocked = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.autoInput({ parkour: true });
    api.autoStep(1);
    api.autoInput({ parkour: false });
    return api.getFullState();
  });
  expect(blocked.wingsActive).toBe(false);
  expect(blocked.wingsCooldown).toBe(593); // six UI-refresh frames plus the blocked activation frame have elapsed

  const ready = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.autoStep(593);
    return api.getFullState();
  });
  expect(ready.wingsCooldown).toBe(0);
  const reactivated = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.autoInput({ parkour: true });
    api.autoStep(1);
    api.autoInput({ parkour: false });
    return api.getFullState();
  });
  expect(reactivated.wingsActive).toBe(true);
});

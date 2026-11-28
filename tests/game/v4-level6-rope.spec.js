const { test, expect } = require('@playwright/test');

const BASE = 'http://127.0.0.1:4173';

async function bootRopeLevel(page) {
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  await page.goto(BASE + '/dark_ruins_v4.html?autotest=1');
  await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setLevel(6);
    if (!api.grantSkill('rope')) throw new Error('绳索技能未能装备');
  });
  return errors;
}

test('绳索只抓取上方真实稳固平台，长按收紧后落到平台顶面并扣除一次使用次数', async ({ page }) => {
  const errors = await bootRopeLevel(page);

  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setPlayer({
      x: 745, y: -100, vx: 0, vy: 0, launchVx: 0,
      on: false, standingPlatform: null
    });
    const before = api.getFullState();
    api.autoInput({ skill: true });
    api.autoStep(1);
    const launched = api.getFullState();
    api.autoStep(500);
    const reeled = api.getFullState();
    return { before, launched, reeled };
  });

  expect(result.launched.ropeActive).toBe(true);
  expect(result.launched.ropeTargetPlatform).toBeTruthy();
  expect(result.launched.ropeTargetPlatform.y).toBeLessThan(-100);
  expect(result.launched.magicUses).toBe(result.before.magicUses - 1);
  expect(result.reeled.ropeActive).toBe(false);
  expect(result.reeled.player.on).toBe(true);
  expect(result.reeled.player.standingPlatformIndex).toBeGreaterThanOrEqual(0);
  expect(result.reeled.player.y + result.reeled.player.h)
    .toBe(result.launched.ropeTargetPlatform.y);
  expect(errors).toEqual([]);
});

test('上方没有可登顶平台时，绳索退回旧版自由荡绳且不自动收紧', async ({ page }) => {
  const errors = await bootRopeLevel(page);

  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setPlayer({
      x: 20, y: 130, vx: 0, vy: 0, launchVx: 0,
      on: false, standingPlatform: null
    });
    const before = api.getFullState();
    api.autoInput({ skill: true });
    api.autoStep(1);
    const launched = api.getFullState();
    api.autoStep(300);
    const swinging = api.getFullState();
    return { before, launched, swinging };
  });

  expect(result.launched.ropeActive).toBe(true);
  expect(result.launched.ropeTargetPlatform).toBe(null);
  expect(result.launched.magicUses).toBe(result.before.magicUses - 1);
  expect(result.swinging.ropeActive).toBe(true);
  expect(result.swinging.ropeTargetPlatform).toBe(null);
  expect(result.swinging.ropeLength).toBe(result.launched.ropeLength);
  expect(errors).toEqual([]);
});

const { test, expect } = require('@playwright/test');

test('铁誓在玩家尚未到达额头广场时应留守原位，不跨越地图追踪玩家', async ({ page }) => {
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  await page.goto('http://127.0.0.1:4173/DARK_RUINS_LEVEL6_V10_PLAYABLE_TEST.html?autotest=1');
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    const initial = api.startV10Level6();
    const before = initial.enemies.find(e => e.type === 'ironOath');
    api.autoStep(300);
    const after = api.getFullState();
    const boss = after.enemies.find(e => e.type === 'ironOath');
    return {
      player: after.player,
      before: { x: before.x, y: before.y },
      after: { x: boss.x, y: boss.y, state: boss.state },
      arena: { minX: 628, maxX: 894 }
    };
  });
  expect(errors).toEqual([]);
  expect(result.player.y).toBeGreaterThan(-500);
  expect(result.after.y).toBe(result.before.y);
  expect(result.after.x, JSON.stringify(result)).toBeGreaterThanOrEqual(result.arena.minX);
  expect(result.after.x, JSON.stringify(result)).toBeLessThanOrEqual(result.arena.maxX);
  expect(Math.abs(result.after.x - result.before.x), JSON.stringify(result)).toBeLessThan(2);
});

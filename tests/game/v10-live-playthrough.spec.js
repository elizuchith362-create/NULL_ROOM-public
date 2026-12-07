const { test, expect } = require('@playwright/test');



test('V10 Iron Oath hammer slam hits on the elevated arena floor, but shield bash misses an airborne player', async ({ page }) => {
  await page.goto('http://127.0.0.1:4173/DARK_RUINS_LEVEL6_V10_PLAYABLE_TEST.html?autotest=1');
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.startV10Level6();
    api.placePlayerOnPlatform(47, 820);
    const beforeHammer = api.getFullState().player.hp;
    api.setBossState({
      x: 761, y: -2300, dir: -1, hp: 36, phase: 1,
      state: 'hammer_slam', stateTimer: 8, attackHit: false,
      cooldown: 0, dashCooldown: 999, bloodRageTimer: 0,
      bloodRageCooldown: 999, bloodRageCheckTimer: 999
    });
    api.autoStep(1);
    const afterHammer = api.getFullState().player.hp;
    api.setPlayer({ x: 800, y: -2320, vx: 0, vy: 0, on: false, standingPlatform: null, inv: 0, hp: 5 });
    api.setBossState({ state: 'shield_bash', stateTimer: 7, attackHit: false });
    api.autoStep(1);
    return { beforeHammer, afterHammer, afterAirShieldBash: api.getFullState().player.hp };
  });
  expect(result.beforeHammer, 'Level 6 starts with six HP').toBe(6);
  expect(result.afterHammer, JSON.stringify(result)).toBe(4);
  expect(result.afterAirShieldBash, JSON.stringify(result)).toBe(5);
});

test('V10 飞行怪：刀光高度之外的平砍不会命中，跳到同一高度后可以命中', async ({ page }) => {
  await page.goto('http://127.0.0.1:4173/DARK_RUINS_LEVEL6_V10_PLAYABLE_TEST.html?autotest=1');
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.startV10Level6();
    api.placePlayerOnPlatform(29, 850);
    api.autoStep(120);
    const before = api.getFullState().enemies.find(e => e.type === 'stormflyer');
    const groundedPlayer = api.getFullState().player;
    api.autoInput({ attack: true });
    api.autoStep(1);
    api.autoRelease();
    const afterGrounded = api.getFullState().enemies.find(e => e.type === 'stormflyer');

    // 测试夹具把角色放到飞行怪的攻击高度；实际游戏通过起跳达到这里。
    api.setPlayer({
      x: before.x - 8, y: before.y - 4, face: 1,
      on: false, vy: 0, atk: 0, atkCd: 0, downSlashTimer: 0
    });
    api.autoInput({ attack: true });
    api.autoStep(1);
    api.autoRelease();
    const afterAligned = api.getFullState().enemies.find(e => e.type === 'stormflyer');
    return { before, groundedPlayer, afterGrounded, afterAligned, player: api.getFullState().player };
  });
  expect(result.before?.alive).toBe(true);
  expect(result.afterGrounded.hp, JSON.stringify(result)).toBe(result.before.hp);
  expect(result.afterAligned.hp, JSON.stringify(result)).toBeLessThan(result.afterGrounded.hp);
});

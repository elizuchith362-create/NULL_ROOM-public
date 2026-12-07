const { test, expect } = require('@playwright/test');
const BASE = 'http://127.0.0.1:4173';

async function bootBossSandbox(page) {
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  await page.goto(BASE + '/DARK_RUINS_IRON_OATH_BOSS_TEST_V8-1.html?autotest=1&magic=fireball');
  await expect(page.locator('canvas')).toBeVisible();
  await page.locator('#startbtn').click();
  // Pause the real-time animation loop so autoStep is the single deterministic clock.
  const active = await page.evaluate(() => window.__NULLROOM_TEST__.setGameActive(false));
  expect(active).toBe(false);
  const state = await page.evaluate(() => window.__NULLROOM_TEST__.getState().state);
  expect(state).toBe('play');
  const boss = await page.evaluate(() => window.__NULLROOM_TEST__?.getBossState());
  expect(boss, 'the original Iron Oath battle sandbox must expose its Boss').toBeTruthy();
  expect(errors).toEqual([]);
  return errors;
}

test('鐵誓會在第二階段以後提高血怒觸發頻率，並先消耗3點生命進行怒吼前搖', async ({ page }) => {
  await bootBossSandbox(page);
  await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setPlayer({ x: 150, y: 133, vx: 0, vy: 0, inv: 0, on: true });
    // Phase 1 must not trigger Blood Rage even when the proc roll succeeds.
    api.setBossState({
      x: 248, y: 111, dir: -1, hp: 36, phase: 1,
      state: 'guard', stateTimer: 0, cooldown: 40, dashCooldown: 999,
      turnTimer: 0, bloodRageTimer: 0, bloodRageCooldown: 0,
      bloodRageCheckTimer: 1, bloodRageUses: 0
    });
    Math.random = () => 0;
    api.autoStep(1);
    const phaseOneBoss = api.getBossState();
    if (phaseOneBoss.state === 'bloodrage_windup' || phaseOneBoss.hp !== 36) {
      throw new Error('Blood Rage must remain unavailable in phase 1');
    }
    api.setBossState({
      x: 248, y: 111, dir: -1, hp: 24, phase: 2,
      state: 'guard', stateTimer: 0, cooldown: 40, dashCooldown: 999,
      turnTimer: 0, bloodRageTimer: 0, bloodRageCooldown: 0,
      bloodRageCheckTimer: 1, bloodRageUses: 0
    });
    // 固定隨機值，只為穩定測到 65% 觸發分支；正式遊戲仍使用正常隨機數。
    api.autoStep(1);
  });
  const boss = await page.evaluate(() => window.__NULLROOM_TEST__.getBossState());
  expect(boss.state).toBe('bloodrage_windup');
  expect(boss.hp).toBe(21);
  expect(boss.bloodRageHpPaid).toBe(3);
  expect(boss.bloodRageUses).toBe(1);
  expect(boss.bloodRageWindupFrames).toBe(72);
  expect(boss.bloodRageCooldown).toBe(1500);
  expect(boss.roarCuePlayed).toBe(true);
});


test('血怒最多连续错过两次检查，第三次合格检查必定触发', async ({ page }) => {
  await bootBossSandbox(page);
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setPlayer({ x: 150, y: 133, vx: 0, vy: 0, inv: 0, on: true });
    api.setBossState({
      x: 248, y: 111, dir: -1, hp: 24, phase: 2,
      state: 'guard', stateTimer: 0, cooldown: 999, dashCooldown: 999,
      turnTimer: 0, bloodRageTimer: 0, bloodRageCooldown: 0,
      bloodRageCheckTimer: 1, bloodRageUses: 0, bloodRageMisses: 0
    });
    Math.random = () => 0.99; // 前两次故意不通过随机概率
    api.autoStep(181); // 首次检查 + 两个90帧检查间隔
    return api.getBossState();
  });
  expect(result.state).toBe('bloodrage_windup');
  expect(result.hp).toBe(21);
  expect(result.bloodRageUses).toBe(1);
  expect(result.bloodRageMisses).toBe(0);
});

test('铁誓每次冲刺的总移动距离提升至520，约为旧版两倍', async ({ page }) => {
  await bootBossSandbox(page);
  const boss = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setPlayer({ x: 390, y: 133, vx: 0, vy: 0, inv: 0, on: true });
    api.setBossState({
      x: 248, y: 111, dir: 1, hp: 36, phase: 3,
      state: 'guard', stateTimer: 0, cooldown: 999, dashCooldown: 0,
      turnTimer: 0, bloodRageTimer: 0, bloodRageCooldown: 999,
      bloodRageCheckTimer: 999, bloodRageUses: 0
    });
    api.autoStep(1);
    return api.getBossState();
  });
  expect(boss.state).toBe('dash_windup');
  expect(boss.dashDistance).toBeGreaterThan(520);
  expect(boss.dashMinX).toBe(8);
  expect(boss.dashMaxX).toBe(474);
});



test('衝刺從場地左右任意位置開始，都至少撞牆反彈兩次', async ({ page }) => {
  await bootBossSandbox(page);
  const runs = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    const results = [];
    for (const start of [{ x: 30, dir: -1 }, { x: 440, dir: 1 }]) {
      api.setBossState({
        x: start.x, y: 111, dir: start.dir, hp: 36, phase: 3,
        state: 'dash', stateTimer: 0, cooldown: 999, dashCooldown: 999,
        dashDistance: 894, dashTravelled: 0, dashSpeed: 3.8,
        dashBounces: 0, dashMinX: 8, dashMaxX: 474, dashHitPlayer: true,
        turnTimer: 0, bloodRageTimer: 0, bloodRageCooldown: 999,
        bloodRageCheckTimer: 999, bloodRageUses: 0
      });
      api.autoStep(260);
      results.push(api.getBossState());
    }
    return results;
  });
  for (const result of runs) {
    expect(result.dashBounces).toBeGreaterThanOrEqual(2);
    expect(result.dashTravelled).toBeGreaterThanOrEqual(894);
  }
});



test('V10 额头广场的铁誓冲刺限制在 Boss 场地，并完成至少两次反弹', async ({ page }) => {
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  await page.goto(BASE + '/DARK_RUINS_LEVEL6_V10_PLAYABLE_TEST.html?autotest=1');
  await page.evaluate(() => window.__NULLROOM_TEST__.startV10Level6());
  const apiReady = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setPlayer({ x: 820, y: -2300, vx: 0, vy: 0, inv: 0, on: true });
    api.setBossState({
      x: 761, y: -2300, dir: -1, phase: 3, hp: 12,
      state: 'dash_windup', stateTimer: 1, cooldown: 999, dashCooldown: 999,
      dashDistance: 0, dashTravelled: 0, dashBounces: 0,
      dashMinX: 0, dashMaxX: 0, dashHitPlayer: true,
      bloodRageTimer: 0, bloodRageCooldown: 999, bloodRageCheckTimer: 999
    });
    api.autoStep(1);
    return api.getBossState();
  });
  expect(apiReady.state).toBe('dash');
  expect(apiReady.dashMinX).toBe(638);
  expect(apiReady.dashMaxX).toBe(884);
  expect(apiReady.dashDistance).toBe(494);
  await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setBossState({
      x: 640, dir: -1, state: 'dash', stateTimer: 0,
      dashTravelled: 0, dashBounces: 0, dashDistance: 494,
      dashSpeed: 3.8, dashMinX: 638, dashMaxX: 884, dashHitPlayer: true
    });
    api.autoStep(150);
  });
  const result = await page.evaluate(() => window.__NULLROOM_TEST__.getBossState());
  expect(result.dashBounces).toBeGreaterThanOrEqual(2);
  expect(result.dashTravelled).toBeGreaterThanOrEqual(494);
  expect(errors).toEqual([]);
});

test('玩家绕到背后后 Boss 不会卡在等待转身，并会恢复攻击决策', async ({ page }) => {
  await bootBossSandbox(page);
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setPlayer({ x: 300, y: 133, vx: 0, vy: 0, inv: 0, on: true });
    api.setBossState({
      x: 248, y: 111, dir: -1, hp: 36, phase: 1,
      state: 'guard', stateTimer: 0, cooldown: 100, dashCooldown: 999,
      turnTimer: 0, bloodRageTimer: 0, bloodRageCooldown: 999,
      bloodRageCheckTimer: 999, bloodRageUses: 0
    });
    api.autoStep(12);
    const turned = api.getBossState();
    api.setBossState({ cooldown: 0 });
    api.autoStep(1);
    return { ...api.getBossState(), turnedDir: turned.dir, turnedState: turned.state };
  });
  expect(result.turnedDir).toBe(1);
  expect(result.turnedState).toBe('guard');
  expect(result.dir).toBe(1);
  expect(result.state).toBe('hammer_windup');
  expect(result.turnTimer).toBe(0);
});

test('血怒怒吼完成後持續600幀無敵，結束後恢復正常受傷', async ({ page }) => {
  await bootBossSandbox(page);
  expect(await page.evaluate(() => window.__NULLROOM_TEST__.startBossBloodRage())).toBe(true);
  expect(await page.evaluate(() => window.__NULLROOM_TEST__.startBossBloodRage())).toBe(false);
  let boss = await page.evaluate(() => window.__NULLROOM_TEST__.getBossState());
  expect(boss.hp).toBe(33);
  expect(boss.bloodRageHpPaid).toBe(3);
  expect(boss.state).toBe('bloodrage_windup');
  expect(boss.bloodRageTimer).toBe(0);

  await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.autoStep(72);
    api.setBossState({ state: 'stagger', stateTimer: 1000 });
  });
  boss = await page.evaluate(() => window.__NULLROOM_TEST__.getBossState());
  expect(boss.bloodRageTimer).toBe(600);
  expect(boss.redAppearance).toBe(true);

  await page.evaluate(() => window.__NULLROOM_TEST__.autoStep(599));
  boss = await page.evaluate(() => window.__NULLROOM_TEST__.getBossState());
  expect(boss.bloodRageTimer).toBe(1);
  const immuneHit = await page.evaluate(() => window.__NULLROOM_TEST__.damageBoss(5));
  boss = await page.evaluate(() => window.__NULLROOM_TEST__.getBossState());
  expect(immuneHit.immune).toBe(true);
  expect(immuneHit.damage).toBe(0);
  expect(boss.hp).toBe(33);

  await page.evaluate(() => window.__NULLROOM_TEST__.autoStep(1));
  boss = await page.evaluate(() => window.__NULLROOM_TEST__.getBossState());
  expect(boss.bloodRageTimer).toBe(0);
  expect(boss.redAppearance).toBe(false);
  const normalHit = await page.evaluate(() => window.__NULLROOM_TEST__.damageBoss(5));
  boss = await page.evaluate(() => window.__NULLROOM_TEST__.getBossState());
  expect(normalHit.damage).toBe(5);
  expect(boss.hp).toBe(28);
  expect(await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setBossState({ state: 'guard', stateTimer: 0 });
    return api.startBossBloodRage();
  })).toBe(false); // the 25-second cooldown still prevents a repeat cast
});

test('血怒期间移速和攻击前摇加快，每场最多发动两次', async ({ page }) => {
  await bootBossSandbox(page);
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setPlayer({ x: 220, y: 133, vx: 0, vy: 0, inv: 0, on: true });
    api.setBossState({
      x: 100, y: 111, dir: 1, phase: 1, state: 'approach',
      stateTimer: 0, cooldown: 100, dashCooldown: 999, turnTimer: 0,
      bloodRageTimer: 0, bloodRageCooldown: 999, bloodRageCheckTimer: 180, bloodRageUses: 0
    });
    let x0 = api.getBossState().x;
    api.autoStep(1);
    const normalMove = api.getBossState().x - x0;

    api.setBossState({
      x: 100, y: 111, dir: 1, phase: 1, state: 'approach',
      stateTimer: 0, cooldown: 100, dashCooldown: 999, turnTimer: 0,
      bloodRageTimer: 100, bloodRageCooldown: 999, bloodRageCheckTimer: 180, bloodRageUses: 0
    });
    x0 = api.getBossState().x;
    api.autoStep(1);
    const rageMove = api.getBossState().x - x0;

    api.setPlayer({ x: 155, y: 133, vx: 0, vy: 0, inv: 0, on: true });
    api.setBossState({
      x: 100, y: 111, dir: 1, phase: 1, state: 'guard',
      stateTimer: 0, cooldown: 0, dashCooldown: 999, turnTimer: 0,
      bloodRageTimer: 100, bloodRageCooldown: 999, bloodRageCheckTimer: 180, bloodRageUses: 0
    });
    api.autoStep(1);
    const rageWindup = api.getBossState().stateTimer;

    api.setBossState({
      x: 100, y: 111, dir: 1, phase: 1, state: 'guard',
      stateTimer: 0, cooldown: 0, dashCooldown: 999, turnTimer: 0,
      bloodRageTimer: 0, bloodRageCooldown: 999, bloodRageCheckTimer: 180, bloodRageUses: 0
    });
    api.autoStep(1);
    const normalWindup = api.getBossState().stateTimer;

    api.setBossState({
      hp: 10, phase: 3, state: 'guard', stateTimer: 0, cooldown: 0,
      bloodRageTimer: 0, bloodRageCooldown: 0, bloodRageUses: 2
    });
    const thirdActivation = api.startBossBloodRage();
    return { normalMove, rageMove, rageWindup, normalWindup, thirdActivation };
  });
  expect(result.rageMove).toBeGreaterThan(result.normalMove * 1.4);
  expect(result.rageWindup).toBeLessThan(result.normalWindup);
  expect(result.thirdActivation).toBe(false);
});

test('V10 守望者地圖中的鐵誓 Boss 也載入血怒行為', async ({ page }) => {
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  await page.goto(BASE + '/DARK_RUINS_LEVEL6_V10_PLAYABLE_TEST.html?autotest=1');
  const initial = await page.evaluate(() => window.__NULLROOM_TEST__?.startV10Level6());
  expect(initial?.boss, 'V10 level must create the forehead Boss').toBeTruthy();
  await page.evaluate(() => window.__NULLROOM_TEST__.placePlayerOnPlatform(47, 850));
  expect(await page.evaluate(() => window.__NULLROOM_TEST__.startBossBloodRage())).toBe(true);
  await page.evaluate(() => window.__NULLROOM_TEST__.autoStep(72));
  const boss = await page.evaluate(() => window.__NULLROOM_TEST__.getBossState());
  expect(boss.hp).toBe(33);
  expect(boss.bloodRageTimer).toBe(600);
  expect(boss.redAppearance).toBe(true);
  expect(errors).toEqual([]);
});

test('血量不足4点时不会以血怒自杀', async ({ page }) => {
  await bootBossSandbox(page);
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setBossState({
      hp: 3, phase: 3, state: 'guard', stateTimer: 0,
      bloodRageTimer: 0, bloodRageCooldown: 0, bloodRageUses: 0
    });
    const started = api.startBossBloodRage();
    const boss = api.getBossState();
    return { started, hp: boss.hp, uses: boss.bloodRageUses };
  });
  expect(result.started).toBe(false);
  expect(result.hp).toBe(3);
  expect(result.uses).toBe(0);
});

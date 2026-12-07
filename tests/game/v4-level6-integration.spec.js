const { test, expect } = require('@playwright/test');

const BASE = 'http://127.0.0.1:4173';

test('正式 V4：第五关结算后解锁并载入整合版第六关与铁誓 Boss', async ({ page }) => {
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));

  await page.goto(BASE + '/dark_ruins_v4.html?autotest=1');

  const initial = await page.evaluate(() => window.__NULLROOM_TEST__.getFullState());
  expect(initial.level, '无第六关进度时应保留 V4 原有开局').toBe(1);

  const enteredLevelFive = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    const ok = api.setLevel(5);
    // V4 may ask for an inherited magic when the test profile has no saved spell.
    if (api.getState().state === 'magic_select') api.chooseSkill('fireball');
    const state = api.getFullState();
    return { ok, level: state.level, state: state.state };
  });
  expect(enteredLevelFive).toEqual({ ok: true, level: 5, state: 'play' });

  const exitActivated = await page.evaluate(() => window.__NULLROOM_TEST__.activateExit());
  expect(exitActivated).toBe(true);
  await page.locator('#gatecontinue').click();

  const save = await page.evaluate(() => JSON.parse(localStorage.getItem('nullroom_save_v1') || '{}'));
  expect(save.dark_ruins_level5_unlocked).toBe(true);
  expect(save.dark_ruins_level6_unlocked).toBe(true);
  expect(save.dark_ruins_level).toBe(6);

  // A fresh load must select the integrated V4 level 6 from the real save,
  // not from the old standalone test page's forced test mode.
  await page.reload();
  const loaded = await page.evaluate(() => window.__NULLROOM_TEST__.getFullState());
  expect(loaded.level).toBe(6);
  expect(loaded.worldWidth).toBe(1100);
  expect(loaded.worldHeight).toBe(2640);
  // V4 uses the canonical 104-platform map; climbing uses the actual tower walls.
  // This is the pre-Boss-entry load, so the arena cleanup has not run yet.
  expect(loaded.mapPlatformCount).toBe(104);
  expect(loaded.platformGeometry.filter(p => p.role === 'climb-wall')).toHaveLength(0);
  expect(loaded.platformGeometry.filter(p => p.role === 'tower-wall')).toEqual(expect.arrayContaining([
    expect.objectContaining({ x: 930, y: -2480, w: 12, h: 170 }),
    expect.objectContaining({ x: 1080, y: -2480, w: 12, h: 220 })
  ]));
  expect(loaded.exit).toEqual({ x: 1048, y: -2472, w: 18, h: 24 });
  expect(loaded.platformGeometry.find(p => p.x === 946 && p.y === -2448 && p.role === 'tower-floor')?.h).toBe(18);
  expect(loaded.boss).toMatchObject({ alive: true, hp: 36, phase: 1 });
  expect(errors).toEqual([]);
});

test('正式 V4：未解锁第六关时不会因为测试参数而强制进入 Boss 场', async ({ page }) => {
  await page.goto(BASE + '/dark_ruins_v4.html?autotest=1&auto=1');
  const state = await page.evaluate(() => window.__NULLROOM_TEST__.getFullState());
  expect(state.level).toBe(1);
  expect(state.boss).toBeNull();
});
test('心核苏醒火炬可重复触发，返回触发台后再次升空', async ({ page }) => {
  await page.goto(BASE + '/dark_ruins_v4.html?autotest=1');
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setLevel(6);
    const state = api.getFullState();
    const index = state.platforms.findIndex(p => p.role === 'heart-core-lift-trigger');
    if (index < 0) throw new Error('心核苏醒触发平台不存在');
    api.placePlayerOnPlatform(index, 940);
    api.autoStep(1);
    const firstStarted = api.getFullState().liftActive;
    api.autoStep(150);
    const landed = api.getFullState();
    const firstCompleted = !landed.liftActive;
    api.placePlayerOnPlatform(index, 940);
    api.autoStep(1);
    const secondStarted = api.getFullState().liftActive;
    return {
      firstStarted,
      firstCompleted,
      landed: {
        liftActive: landed.liftActive,
        standingPlatformRole: landed.player.standingPlatformRole,
        playerOnPlatform: landed.player.on
      },
      secondStarted
    };
  });
  expect(result.firstStarted).toBe(true);
  expect(result.firstCompleted).toBe(true);
  expect(result.landed.liftActive).toBe(false);
  expect(result.landed.standingPlatformRole).toBe('heart-core-lift-landing');
  expect(result.landed.playerOnPlatform).toBe(true);
  expect(result.secondStarted).toBe(true);
});

test('第六关尖刺会贴合真实平台表面，不再悬空或落在平台外', async ({ page }) => {
  await page.goto(BASE + '/dark_ruins_v4.html?autotest=1');
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setLevel(6);
    const state = api.getFullState();
    const supported = (x, y, w, expectedY) => state.platforms.some(p =>
      !p.moving && Math.abs(expectedY - y) < 0.01 &&
      x >= p.x + 3 && x + w <= p.x + p.w - 3 &&
      Math.abs((p.y + p.h) - expectedY) < 0.01
    );
    return {
      spikes: state.hazards.map(h => ({
        hazard: h,
        supported: state.platforms.some(p =>
          !p.moving && Math.abs((p.y - 10) - h.y) < 0.01 &&
          h.x >= p.x + 3 && h.x + h.w <= p.x + p.w - 3
        )
      })),
      verticalArrows: state.arrowTraps.filter(t => t.axis !== 'x').map(t => ({
        trap: t, supported: supported(t.x, t.y, 14, t.y)
      })),
      horizontalArrows: state.arrowTraps.filter(t => t.axis === 'x').map(t => ({
        trap: t,
        supported: state.platforms.some(p =>
          !p.moving && Math.abs((p.y - 6) - t.y) < 0.01 &&
          (Math.abs(t.x - p.x) < 0.01 || Math.abs(t.x - (p.x + p.w)) < 0.01)
        )
      })),
      crushers: state.crushers.map(c => ({
        trap: c, supported: supported(c.x, c.y, c.w, c.y)
      }))
    };
  });
  expect(result.spikes.length).toBeGreaterThan(0);
  expect(result.spikes.every(item => item.supported), JSON.stringify(result.spikes)).toBe(true);
  expect(result.verticalArrows.every(item => item.supported), JSON.stringify(result.verticalArrows)).toBe(true);
  expect(result.horizontalArrows.every(item => item.supported), JSON.stringify(result.horizontalArrows)).toBe(true);
  expect(result.crushers.every(item => item.supported), JSON.stringify(result.crushers)).toBe(true);
});

test('Boss 存活时终点门锁定；真实击败铁誓并完成战后奖励后才开放', async ({ page }) => {
  await page.goto(BASE + '/dark_ruins_v4.html?autotest=1');
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setLevel(6);
    if (!api.triggerBossIntro()) throw new Error('Boss 登场未启动');
    api.autoStep(121);

    api.setPlayer({ x: 1048, y: -2470, on: true, vx: 0, vy: 0 });
    api.autoStep(1);
    const exitHidden = !api.getFullState().nearExit;
    const blocked = api.activateExit();
    const blockedState = api.getFullState().state;

    // Use the real damage path; merely setting alive=false must not count as a win.
    const lethalHit = api.damageBoss(999);
    api.autoStep(1);
    const deadBoss = api.getBossState();

    // Let the real post-battle scene and reward dialogue finish.
    for (let frame = 0; frame < 600 && api.getFullState().state === 'boss_aftermath'; frame++) {
      api.autoStep(1);
    }
    for (let line = 0; line < 8 && api.getFullState().state === 'dialogue'; line++) {
      api.autoContinue();
    }
    if (api.getFullState().state === 'magic_select') {
      api.chooseSkill('fireball');
    }
    api.autoStep(1);

    const exitVisibleAfterVictory = api.getFullState().nearExit;
    const opened = api.activateExit();
    return {
      exitHidden, blocked, blockedState,
      lethalHit, deadBoss,
      canUseExit: api.canUseExitForTest(),
      finalState: api.getFullState().state,
      exitVisibleAfterVictory, opened,
      openedState: api.getFullState().state
    };
  });
  expect(result.exitHidden).toBe(true);
  expect(result.blocked).toBe(false);
  expect(result.blockedState).toBe('play');
  expect(result.lethalHit.blocked).toBe(false);
  expect(result.deadBoss).toMatchObject({ alive: false, hp: 0, state: 'dead' });
  expect(result.canUseExit).toBe(true);
  expect(result.exitVisibleAfterVictory).toBe(true);
  expect(result.opened).toBe(true);
  expect(result.openedState).toBe('gateText');
});

test('铁誓冲刺冷却约五秒，冷却期间会主动追击玩家', async ({ page }) => {
  await page.goto(BASE + '/dark_ruins_v4.html?autotest=1');
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setLevel(6);
    api.triggerBossIntro();
    api.autoStep(121);
    api.setPlayer({ x: 820, y: -2298, on: true, vx: 0, vy: 0 });
    api.setBossState({ x: 700, y: -2300, dir: 1, phase: 1, alive: true, state: 'guard', stateTimer: 0, cooldown: 0, dashCooldown: 300 });
    const before = api.getBossState();
    api.autoStep(30);
    const duringCooldown = api.getBossState();
    api.setBossState({ state: 'guard', stateTimer: 0, cooldown: 0, dashCooldown: 0, x: 700 });
    api.autoStep(1);
    const dashReady = api.getBossState();
    return {
      beforeX: before.x,
      cooldownX: duringCooldown.x,
      cooldown: duringCooldown.dashCooldown,
      stateDuringCooldown: duringCooldown.state,
      stateWhenReady: dashReady.state,
      cooldownAfterDashStart: dashReady.dashCooldown
    };
  });
  expect(result.cooldownX).toBeGreaterThan(result.beforeX);
  expect(result.cooldown).toBeLessThanOrEqual(300);
  expect(result.stateDuringCooldown).not.toBe('dash_windup');
  expect(result.stateWhenReady).toBe('dash_windup');
  // 冷却在冲刺结束时才启动；进入前摇时应已归零，而非再次重置。
  expect(result.cooldownAfterDashStart).toBe(0);
});

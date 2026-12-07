const { test, expect } = require('@playwright/test');

const BASE = 'http://127.0.0.1:4173';

test('V10 铁誓竞技场只保留连续地面，不留下视觉平台或不可踩石柱', async ({ page }) => {
  await page.goto(BASE + '/DARK_RUINS_LEVEL6_V10_PLAYABLE_TEST.html?autotest=1');
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.startV10Level6();
    const before = api.getFullState();
    const floorIndex = before.platforms.findIndex(p => p.role === 'boss-arena-floor');
    const floor = before.platforms[floorIndex];
    const towerFloorIndexBefore = before.platforms.findIndex(p => p.role === 'tower-floor');
    api.placePlayerOnPlatform(floorIndex, floor.x + floor.w / 2);
    api.triggerBossArenaForTest();
    const full = api.getFullState();
    const overlaps = full.platforms.filter(p =>
      p.role !== 'boss-arena-floor' &&
      p.role !== 'tower-wall' &&
      p.role !== 'tower-roof' &&
      p.role !== 'boss-lock-wall' &&
      p.visible !== false && p.solid !== false &&
      p.x < floor.x + floor.w && p.x + p.w > floor.x &&
      p.y < floor.y && p.y + p.h > floor.y - 260
    );
    return {
      floor,
      overlaps,
      towerFloorIndexBefore,
      towerFloorIndexAfter: full.platforms.findIndex(p => p.role === 'tower-floor'),
      nonSolidVisible: full.platforms.filter(p => p.visible !== false && p.solid === false)
    };
  });
  expect(result.floor).toBeTruthy();
  expect(result.overlaps).toEqual([]);
  expect(result.nonSolidVisible.filter(p => p.role !== 'tower-wall' && p.role !== 'tower-roof')).toEqual([]);
  expect(result.towerFloorIndexAfter).toBe(result.towerFloorIndexBefore);
});

test('BOSS 只有与玩家同一竞技场地面高度时才能触发登场，两侧墙体同时封闭', async ({ page }) => {
  await page.goto(BASE + '/DARK_RUINS_LEVEL6_V10_PLAYABLE_TEST.html?autotest=1');
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.startV10Level6();
    const full = api.getFullState();
    const floor = full.platforms.find(p => p.role === 'boss-arena-floor');
    const floorIndex = full.platforms.findIndex(p => p.role === 'boss-arena-floor');
    const boss = full.enemies.find(e => e.type === 'ironOath');
    api.setBossState({ y: floor.y - boss.h - 42 });
    const early = api.canTriggerBossArenaForTest({
      x: floor.x + floor.w / 2 - 5,
      y: floor.y - 18,
      role: 'boss-arena-floor'
    });
    api.setBossState({ y: floor.y - boss.h });
    const aligned = api.canTriggerBossArenaForTest({
      x: floor.x + floor.w / 2 - 5,
      y: floor.y - 18,
      role: 'boss-arena-floor'
    });
    api.placePlayerOnPlatform(floorIndex, floor.x + floor.w / 2 - 5);
    const started = api.triggerBossArenaForTest();
    const locked = api.getFullState();
    return {
      early, aligned, started,
      state: locked.state,
      wallCount: locked.bossLockWallCount,
      walls: locked.platforms.filter(p => p.role === 'boss-lock-wall')
    };
  });
  expect(result.early).toBe(false);
  expect(result.aligned).toBe(true);
  expect(result.started).toBe(true);
  expect(result.state).toBe('dialogue');
  expect(result.wallCount).toBe(2);
  expect(result.walls.map(w => w.h)).toEqual([260, 260]);
});

test('铁誓冲刺蓄力只显示原版感叹号，不出现额外的文字蓄力标签', async ({ page }) => {
  await page.goto(BASE + '/DARK_RUINS_LEVEL6_V10_PLAYABLE_TEST.html?autotest=1');
  const cue = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.startV10Level6();
    api.setBossState({ state: 'dash_windup', stateTimer: 20 });
    api.step(1);
    return {
      visible: document.querySelector('#bossWorldCue').classList.contains('visible'),
      text: document.querySelector('#bossWorldCue').textContent.trim(),
      canvasExists: !!document.querySelector('#game')
    };
  });
  expect(cue.visible).toBe(false);
  expect(cue.text).toBe('');
  expect(cue.canvasExists).toBe(true);
});

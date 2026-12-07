const { test, expect } = require('@playwright/test');

const BASE = 'http://127.0.0.1:4173';

async function enterBossArena(page) {
  await page.goto(BASE + '/dark_ruins_v4.html?autotest=1');
  await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setLevel(6);
    api.landPlayerOnPlatformForTest('boss-arena-floor', 700);
    api.autoStep(1);
    for (let i = 0; i < 6; i++) api.autoContinue();
    api.autoStep(120);
  });
  return page.evaluate(() => window.__NULLROOM_TEST__.getFullState());
}

test('第六关 Boss 竞技场：保留宽阔连续地面，不留可站立的近身高台', async ({ page }) => {
  const state = await enterBossArena(page);
  expect(state.state).toBe('play');
  expect(state.boss).toMatchObject({ alive: true, hp: 36, phase: 1 });

  const arena = state.platforms.find(p => p.role === 'boss-arena-floor');
  expect(arena, 'Boss 战应有专用连续地面').toBeTruthy();
  const archLedge = state.platforms.find(p => p.role === 'boss-arena-arch-ledge');
  expect(archLedge).toMatchObject({x:710,y:-2265,w:140,h:8,solid:true,visible:true});
  expect(arena).toMatchObject({ x: 620, y: -2260, w: 320 });
  expect(arena.w).toBeGreaterThanOrEqual(320);

  const overlapPlatforms = state.platforms.filter(p =>
    p !== arena &&
    p.solid && p.visible &&
    !p.ground &&
    p.role !== 'boss-arena-arch-ledge' &&
    p.role !== 'tower-wall' &&
    p.role !== 'tower-roof' &&
    p.x < arena.x + arena.w &&
    p.x + p.w > arena.x &&
    p.y >= -2310 &&
    p.y < -2180
  );
  expect(overlapPlatforms, 'Boss 近身战斗层不应有可供玩家站立、压制 Boss 的额外平台').toEqual([]);
});

test('铁誓 Boss：血怒前摇、持续免疫、结束后恢复受伤与阶段转换', async ({ page }) => {
  await enterBossArena(page);

  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    const initial = api.getFullState();
    api.setPlayer({ x: initial.boss.x - 80, y: initial.boss.y, on: true, vy: 0 });
    const before = api.getBossState();
    const started = api.startBossBloodRage();
    const windup = api.getBossState();
    api.autoStep(72);
    const active = api.getBossState();
    const blockedHit = api.damageBoss(4);
    api.autoStep(600);
    const expired = api.getBossState();
    const normalHit = api.damageBoss(4);
    const afterNormalHit = api.getBossState();
    const phaseHit = api.damageBoss(20);
    const afterPhaseHit = api.getBossState();
    return { before, started, windup, active, blockedHit, expired, normalHit, afterNormalHit, phaseHit, afterPhaseHit };
  });

  expect(result.started).toBe(true);
  expect(result.windup.state).toBe('bloodrage_windup');
  expect(result.windup.hp).toBe(result.before.hp - 3);
  expect(result.windup.bloodRageHpPaid).toBe(3);
  expect(result.active.bloodRageTimer).toBeGreaterThan(0);
  expect(result.active.redAppearance).toBe(true);
  expect(result.blockedHit).toMatchObject({ blocked: true, damage: 0, immune: true });
  expect(result.expired.bloodRageTimer).toBe(0);
  expect(result.normalHit).toMatchObject({ blocked: false, damage: 4 });
  expect(result.afterNormalHit.hp).toBe(result.active.hp - 4);
  expect(result.phaseHit.blocked).toBe(false);
  expect(result.afterPhaseHit.hp).toBeLessThanOrEqual(12);
  expect(result.afterPhaseHit.phase).toBe(3);
});

test('铁誓 Boss：致命伤害进入死亡状态', async ({ page }) => {
  await enterBossArena(page);

  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    const hit = api.damageBoss(999);
    api.autoStep(1);
    return { hit, boss: api.getBossState(), full: api.getFullState() };
  });

  expect(result.hit.blocked).toBe(false);
  expect(result.boss.alive).toBe(false);
  expect(result.boss.state).toBe('dead');
  expect(result.full.bossRewardStarted).toBe(true);
  expect(result.full.state).toBe('boss_aftermath');
});


test('鐵誓 Boss：玩家近戰距離保持短距離，僅 Boss 受擊框額外擴大', async ({ page }) => {
  await enterBossArena(page);
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    let boss = api.getBossState();
    api.setBossState({ dir: 1, state: 'stagger', stateTimer: 500, dashCooldown: 999 });
    // 玩家與 Boss 身體間隔約 27px：超出正常短距離近戰與 Boss 專屬受擊框，不能命中。
    api.setPlayer({ x: boss.x - 40, y: boss.y, face: 1, on: true, vy: 0, atk: 0, atkCd: 0 });
    api.input('attack', true);
    api.autoStep(1);
    api.input('attack', false);
    const tooFarHp = api.getBossState().hp;

    boss = api.getBossState();
    api.setBossState({ dir: 1, state: 'stagger', stateTimer: 500, dashCooldown: 999 });
    // 間隔縮短至約 16px：7px 刀光仍保持原尺寸，僅 Boss 專屬 11px 受擊框接住命中。
    api.setPlayer({ x: boss.x - 26, y: boss.y, face: 1, on: true, vy: 0, atk: 0, atkCd: 0 });
    api.input('attack', true);
    api.autoStep(1);
    api.input('attack', false);
    return { tooFarHp, closeHp: api.getBossState().hp };
  });
  expect(result.tooFarHp).toBe(36);
  expect(result.closeHp).toBeLessThan(result.tooFarHp);
});

test('鐵誓 Boss：衝刺後恢復原版眩暈時長，冷卻從衝刺結束後完整計算', async ({ page }) => {
  await enterBossArena(page);
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    let boss = api.getBossState();
    api.landPlayerOnPlatformForTest('boss-arena-floor', 930);
    api.setPlayer({ inv: 999 });
    api.setBossState({
      state: 'dash', stateTimer: 0, dir: 1, phase: 1,
      dashDistance: 1, dashTravelled: 0, dashSpeed: 3.2,
      dashMinX: boss.x - 10, dashMaxX: boss.x + 30,
      dashBounces: 0, dashHitPlayer: true, dashCooldown: 0,
      bloodRageTimer: 0, bloodRageCooldown: 999, bloodRageCheckTimer: 999
    });
    api.autoStep(1);
    const afterDash = api.getBossState();
    // 冷卻結束時把玩家放在 Boss 的有效衝刺距離內，避免把「玩家太近」誤判成冷卻狀態轉換失敗。
    api.setPlayer({ x: afterDash.x + 120, y: afterDash.y, on: true, vy: 0, inv: 999 });
    api.autoStep(179);
    const beforeStunEnd = api.getBossState();
    // 冷却后半段持续把玩家保持在 Boss 前方约 120px，确保满足冲刺触发距离。
    // Hold the Boss in its recovery state while the cooldown clock expires.
    // This isolates cooldown timing from a chase that would otherwise drive him to the wall.
    api.setBossState({ state: 'stagger', stateTimer: 1000 });
    for (let i = 0; i < 240; i++) {
      const current = api.getBossState();
      api.setPlayer({ x: current.x + 120, y: current.y, on: true, vy: 0, inv: 999 });
      api.autoStep(1);
    }
    const beforeCooldownEnd = api.getBossState();
    const current = api.getBossState();
    api.setBossState({ state: 'guard', stateTimer: 0, dir: 1 });
    api.setPlayer({ x: current.x + 120, y: current.y, on: true, vy: 0, inv: 999 });
    api.autoStep(1);
    const cooldownEnd = api.getBossState();
    return { afterDash, beforeStunEnd, beforeCooldownEnd, cooldownEnd };
  });
  expect(result.afterDash.state).toBe('stagger');
  expect(result.afterDash.stateTimer).toBe(180);
  expect(result.afterDash.dashCooldown).toBe(420);
  expect(result.beforeStunEnd.state).toBe('stagger');
  expect(result.beforeStunEnd.stateTimer).toBe(1);
  expect(result.beforeCooldownEnd.dashCooldown).toBe(1);
  expect(result.cooldownEnd.state).toBe('dash_windup');
});

test('鐵誓 Boss：血怒期間衝刺後也保留原版 110 幀眩暈', async ({ page }) => {
  await enterBossArena(page);
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    const boss = api.getBossState();
    api.landPlayerOnPlatformForTest('boss-arena-floor', 930);
    api.setPlayer({ inv: 999 });
    api.setBossState({
      state: 'dash', stateTimer: 0, dir: 1, phase: 2,
      dashDistance: 1, dashTravelled: 0, dashSpeed: 3.5,
      dashMinX: boss.x - 10, dashMaxX: boss.x + 30,
      dashBounces: 0, dashHitPlayer: true, dashCooldown: 0,
      bloodRageTimer: 100, bloodRageCooldown: 999, bloodRageCheckTimer: 999
    });
    api.autoStep(1);
    const afterDash = api.getBossState();
    api.autoStep(109);
    const beforeEnd = api.getBossState();
    api.autoStep(1);
    return { afterDash, beforeEnd, afterEnd: api.getBossState() };
  });
  expect(result.afterDash.state).toBe('stagger');
  expect(result.afterDash.stateTimer).toBe(110);
  expect(result.beforeEnd.state).toBe('stagger');
  expect(result.beforeEnd.stateTimer).toBe(1);
  expect(result.afterEnd.state).toBe('guard');
});

test('第六关 Boss 战：未站上竞技场地面时不提前触发', async ({ page }) => {
  await page.goto(BASE + '/dark_ruins_v4.html?autotest=1');
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setLevel(6);
    api.startV10Level6();
    const before = api.getFullState();
    const floor = before.platforms.find(p => p.role === 'boss-arena-floor');
    const player = before.player;
    api.setPlayer({ x: 700, y: floor.y + 20, on: false, vy: 0 });
    api.autoStep(1);
    const belowOrApproaching = api.getFullState().state;
    api.setPlayer({ x: 700, y: floor.y - player.h - 40, on: true, vy: 0 });
    api.autoStep(1);
    const aboveFloor = api.getFullState().state;
    api.landPlayerOnPlatformForTest('boss-arena-floor', 700);
    api.autoStep(1);
    return { belowOrApproaching, aboveFloor, onArena: api.getFullState().state };
  });
  expect(result.belowOrApproaching).toBe('play');
  expect(result.aboveFloor).toBe('play');
  expect(result.onArena).toBe('dialogue');
});

test('玩家普通攻击判定严格贴合屏幕刀光，不再命中刀光之外的目标', async ({ page }) => {
  await page.goto(BASE + '/dark_ruins_v4.html?autotest=1');
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setLevel(1);
    let state = api.getFullState();
    const index = state.enemies.findIndex(e => e.alive && e.type === 'normal');
    if (index < 0) throw new Error('第1关没有可用于近战判定测试的普通敌人');
    const player = state.player;
    const y = player.y;
    api.setPlayer({ x: 100, y: 100, face: 1, on: true, vy: 0, atk: 0, atkCd: 0 });
    api.setEnemy(index, { x: 116, y: 104, base: 116, range: 0, vx: 0, hp: 3, alive: true, hit: 0 });
    api.input('attack', true);
    api.autoStep(1);
    api.input('attack', false);
    const outsideHp = api.getFullState().enemies[index].hp;

    api.setPlayer({ x: 100, y: 100, face: 1, on: true, vy: 0, atk: 0, atkCd: 0 });
    api.setEnemy(index, { x: 115, y: 104, base: 115, range: 0, vx: 0, hp: 3, alive: true, hit: 0 });
    api.input('attack', true);
    api.autoStep(1);
    api.input('attack', false);
    const insideHp = api.getFullState().enemies[index].hp;
    return { outsideHp, insideHp };
  });
  expect(result.outsideHp).toBe(3);
  expect(result.insideHp).toBeLessThan(3);
});

test('铁誓 Boss：常规追击移速随阶段提升', async ({ page }) => {
  await enterBossArena(page);
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    const boss = api.getBossState();
    const measure = phase => {
      api.setPlayer({ x: boss.x + 160, y: boss.y, on: true, vy: 0, inv: 999 });
      api.setBossState({ x: boss.x, dir: 1, phase, state: 'approach', stateTimer: 0, cooldown: 999, dashCooldown: 999, bloodRageTimer: 0, bloodRageCooldown: 999, bloodRageCheckTimer: 999 });
      const before = api.getBossState().x;
      api.autoStep(1);
      return api.getBossState().x - before;
    };
    return { phase1: measure(1), phase2: measure(2), phase3: measure(3) };
  });
  expect(result.phase1).toBeCloseTo(0.52, 2);
  expect(result.phase2).toBeCloseTo(0.65, 2);
  expect(result.phase3).toBeCloseTo(0.78, 2);
});

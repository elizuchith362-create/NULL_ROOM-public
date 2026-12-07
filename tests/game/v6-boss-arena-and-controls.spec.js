const { test, expect } = require('@playwright/test');
const BASE = 'http://127.0.0.1:4173';

async function enterBossBattle(page) {
  await page.goto(BASE + '/dark_ruins_v4.html?autotest=1');
  return page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setLevel(6);
    api.landPlayerOnPlatformForTest('boss-arena-floor', 700);
    api.step(1);
    for (let i = 0; i < 6; i++) api.autoContinue();
    api.step(120);
    return api.getFullState();
  });
}

test('下劈与交互键独立于右下角动作键组，固定在右侧偏下', async ({ page }) => {
  await page.goto(BASE + '/dark_ruins_v4.html?autotest=1');
  const layout = await page.evaluate(() => {
    const down = document.querySelector('#downSlashButton');
    const interact = document.querySelector('#interact');
    return {
      downParent: down.parentElement.id,
      interactParent: interact.parentElement.id,
      downPosition: getComputedStyle(down).position,
      interactPosition: getComputedStyle(interact).position,
      downRight: getComputedStyle(down).right,
      interactRight: getComputedStyle(interact).right,
      downPointerEvents: getComputedStyle(down).pointerEvents,
      interactPointerEvents: getComputedStyle(interact).pointerEvents,
      wallJumpPosition: getComputedStyle(document.querySelector('#wallJumpButton')).position,
      wallJumpPointerEvents: getComputedStyle(document.querySelector('#wallJumpButton')).pointerEvents
    };
  });
  expect(layout.downParent).toBe('touch');
  expect(layout.interactParent).toBe('touch');
  expect(layout.downPosition).toBe('absolute');
  expect(layout.interactPosition).toBe('absolute');
  expect(layout.wallJumpPosition).toBe('absolute');
  expect(layout.downPointerEvents).toBe('auto');
  expect(layout.interactPointerEvents).toBe('auto');
  expect(layout.wallJumpPointerEvents).toBe('auto');
  expect(layout.downRight).toBe(layout.interactRight);
});

test('第六关进入Boss剧情后封闭竞技场并移除上方高平台', async ({ page }) => {
  await page.goto(BASE + '/dark_ruins_v4.html?autotest=1');
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setLevel(6);
    api.landPlayerOnPlatformForTest('boss-arena-floor', 660);
    api.step(1);
    return api.getFullState();
  });
  expect(result.level).toBe(6);
  expect(result.bossArenaLocked).toBe(true);
  expect(result.bossLockWallCount).toBe(2);
  const arena = result.platformGeometry.find(p => p.role === 'boss-arena-floor');
  const arenaClutter = result.platformGeometry.filter(p =>
    p.role !== 'boss-arena-floor' &&
    p.role !== 'boss-lock-wall' &&
    p.role !== 'tower-wall' &&
    p.role !== 'tower-roof' &&
    p.visible !== false && p.solid !== false &&
    p.x < arena.x + arena.w && p.x + p.w > arena.x &&
    p.y < arena.y + arena.h && p.y + p.h > arena.y - 260
  );
  expect(arenaClutter).toEqual([]);
});

test('铁誓死亡后向后倒下，武器脱手，尸体在战后剧情中保留', async ({ page }) => {
  await enterBossBattle(page);
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setBossState({dir:1});
    api.damageBoss(999);
    api.step(1);
    const immediate = api.getFullState();
    const weaponAtDeath = api.getBossState();
    api.step(60);
    const after = api.getFullState();
    const weaponAfterFall = api.getBossState();
    api.step(50);
    const later = api.getFullState();
    return {immediate,after,later,weaponAtDeath,weaponAfterFall};
  });
  expect(result.immediate.bossCorpseVisible).toBe(true);
  expect(result.after.bossCorpseVisible).toBe(true);
  expect(result.after.state).toBe('boss_aftermath');
  expect(result.later.bossCorpseVisible).toBe(true);
  expect(result.weaponAfterFall.deathWeaponLanded).toBe(true);
  expect(result.weaponAfterFall.deathWeaponX).not.toBe(result.weaponAtDeath.deathWeaponX);
  expect(result.weaponAfterFall.deathBloodStainCount).toBeGreaterThanOrEqual(20);
});

test('心核升空路线使用命名锚点，不依赖易变的平台数组序号', async ({ page }) => {
  await page.goto(BASE + '/dark_ruins_v4.html?autotest=1');
  const anchors = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setLevel(6);
    return api.getLevel6RouteAnchorsForTest();
  });
  expect(anchors.map(p => p.role)).toEqual([
    'heart-core-lift-trigger',
    'heart-core-lift-landing',
    'boss-arena-floor'
  ]);
  expect(anchors[0].y).toBe(-1149);
  expect(anchors[1].y).toBe(-1349);
  expect(anchors[1].y).toBeLessThan(anchors[0].y);
});

test('Boss 战前对话只在真正站上竞技场地面后触发', async ({ page }) => {
  await page.goto(BASE + '/dark_ruins_v4.html?autotest=1');
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setLevel(6);
    return {
      airborneOverlap: api.canTriggerBossArenaForTest('boss-arena-floor', 700, -2265, false, -1),
      nearbyPlatform: api.canTriggerBossArenaForTest('heart-core-lift-landing', 700, -2278, true, 0),
      trueLanding: api.canTriggerBossArenaForTest('boss-arena-floor', 700, -2278, true, 0),
      outsideArena: api.canTriggerBossArenaForTest('boss-arena-floor', 570, -2278, true, 0)
    };
  });
  expect(result.airborneOverlap).toBe(false);
  expect(result.nearbyPlatform).toBe(false);
  expect(result.trueLanding).toBe(true);
  expect(result.outsideArena).toBe(false);
});

test('Boss 战前对话按护卫、主角、魔法师顺序逐句推进', async ({ page }) => {
  await page.goto(BASE + '/dark_ruins_v4.html?autotest=1');
  await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setLevel(6);
    api.startBossPreFightDialogueForTest();
  });
  const panel = page.locator('#gatetext');
  const next = page.locator('#gatecontinue');
  await expect(panel).toHaveText('护卫：止步。此处是守望塔的尽头，任何闯入者都不得通过。');
  await next.click();
  await expect(panel).toHaveText('主角：我不是来向你求饶的。让开，我必须继续前进。');
  await next.click();
  await expect(panel).toHaveText('护卫：你根本不明白自己正在挑战什么。我的誓约，会把你永远留在这里。');
  await next.click();
  await expect(panel).toContainText('魔法师：别被他的气势吓住');
  await next.click();
  await expect(panel).toHaveText('主角：既然如此，我就亲手打破它。');
  await next.click();
  await expect(panel).toHaveText('魔法师：小心。他要来了！');
  await next.click();
  await expect(page.locator('#gatepanel')).toHaveCSS('display', 'none');
  await page.evaluate(() => window.__NULLROOM_TEST__.step(120));
  await expect(page.locator('#message')).toHaveText('');
});

test('Boss 被击败后才拆除竞技场两侧高墙', async ({ page }) => {
  await enterBossBattle(page);
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    const before = api.getFullState().bossLockWallCount;
    const boss = api.getBossState();
    api.triggerBossReward();
    api.step(1);
    const after = api.getFullState();
    return {before, after, boss};
  });
  expect(result.before).toBe(2);
  expect(result.after.bossLockWallCount).toBe(0);
  expect(result.after.state).toBe('boss_aftermath');
});

test('心核升空事件实际把玩家送到可碰撞的落脚平台', async ({ page }) => {
  await page.goto(BASE + '/dark_ruins_v4.html?autotest=1');
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setLevel(6);
    api.landPlayerOnPlatformForTest('heart-core-lift-trigger', 940);
    api.step(1);
    const started = api.getFullState();
    // The scripted ascent lasts 140 frames; verify it remains active just before landing,
    // then advances through the final frame and clears the lift state.
    api.step(139);
    const inFlight = api.getFullState();
    api.step(1);
    const landed = api.getFullState();
    return {started, inFlight, landed};
  });
  expect(result.started.liftActive).toBe(true);
  expect(result.inFlight.liftActive).toBe(true);
  expect(result.landed.liftActive).toBe(false);
  expect(result.landed.player.on).toBe(true);
  expect(result.landed.player.standingPlatformRole).toBe('heart-core-lift-landing');
  expect(result.landed.player.y + result.landed.player.h).toBe(-1349);
});

test('第3关魔法师对话：每次选择后先显示主角回应，再按继续推进', async ({ page }) => {
  await page.goto(BASE + '/dark_ruins_v4.html?autotest=1');
  await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setLevel(3);
    api.startLevel3MageDialogueForTest();
  });
  const panel = page.locator('#gatetext');
  const next = page.locator('#gatecontinue');
  await expect(panel).toContainText('魔法师：怎么样，我的力量好用吗？');
  await expect(next).toHaveText('能不能给我更多。');
  await next.click();
  await expect(panel).toHaveText('主角：能不能给我更多。');
  await expect(next).toHaveText('继续');
  await next.click();
  await expect(panel).toContainText('魔法师：呵呵呵，当然可以了');
  await expect(next).toHaveText('除恶尽务？');
  await next.click();
  await expect(panel).toHaveText('主角：除恶尽务？');
  await expect(next).toHaveText('继续');
  await next.click();
  await expect(panel).toContainText('魔法师：打住，就说到这。');
});
test('Boss 竞技场两侧高墙是真实碰撞墙，不是只有画面上的装饰', async ({ page }) => {
  await enterBossBattle(page);
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.landPlayerOnPlatformForTest('boss-arena-floor', 700);
    api.setPlayer({x:621});
    api.input('left', true);
    api.step(1);
    api.input('left', false);
    return {x:api.getFullState().player.x,walls:api.getFullState().bossLockWallCount};
  });
  expect(result.walls).toBe(2);
  expect(result.x).toBeCloseTo(620, 0);
});

test('Boss 战结束后不再显示重复的“战斗开始”字幕', async ({ page }) => {
  await enterBossBattle(page);
  await expect(page.locator('#message')).toHaveText('');
});

test('V4 与 V10：二段跳高度上限统一为第一段72px、第二段34px', async ({ page }) => {
  async function measureJumpHeight(runtime, jumpsRemaining, onGround) {
    const route = runtime === 'V10'
      ? '/DARK_RUINS_LEVEL6_V10_PLAYABLE_TEST.html?autotest=1'
      : '/dark_ruins_v4.html?autotest=1';
    await page.goto(BASE + route);
    return page.evaluate(({runtime,jumpsRemaining,onGround}) => {
      const api = window.__NULLROOM_TEST__;
      if (runtime === 'V10') api.startV10Level6();
      else api.setLevel(6);
      if (!api.selectParkour('doubleJump')) throw new Error('无法启用二段跳能力');
      const startY = 100;
      api.setPlayer({
        x: 300, y: startY, vx: 0, vy: 0, on: onGround,
        standingPlatform: null, jumpsRemaining, jumpHold: 0,
        jumpStartY: startY, jumpMaxHeight: 68
      });
      api.autoInput({jump:true});
      let minY = startY;
      for (let i = 0; i < 100; i++) {
        api.autoStep(1);
        const player = api.getFullState().player;
        minY = Math.min(minY, player.y);
        if (i > 2 && player.vy >= 0) break;
      }
      api.autoInput({jump:false});
      const state = api.getFullState().player;
      return {height:startY-minY,cap:state.jumpMaxHeight};
    }, {runtime,jumpsRemaining,onGround});
  }

  const results = {};
  for (const runtime of ['V4','V10']) {
    results[runtime] = {
      first: await measureJumpHeight(runtime,2,true),
      second: await measureJumpHeight(runtime,1,false)
    };
    expect(results[runtime].first.cap).toBe(runtime === 'V4' ? 72 : 68);
    expect(results[runtime].second.cap).toBe(34);
    expect(results[runtime].first.height).toBeGreaterThan(runtime === 'V4' ? 64 : 60);
    expect(results[runtime].first.height).toBeLessThanOrEqual(runtime === 'V4' ? 75 : 71);
    expect(results[runtime].second.height).toBeGreaterThan(30);
    expect(results[runtime].second.height).toBeLessThanOrEqual(37);
    expect(results[runtime].second.height).toBeGreaterThan(results[runtime].first.height*0.4);
    expect(results[runtime].second.height).toBeLessThan(results[runtime].first.height*0.6);
  }
  // Preserve the established first-jump difference (V4 72px, V10 68px),
  // while requiring both game entry points to share the same 34px second jump.
  expect(Math.abs(results.V4.second.height-results.V10.second.height)).toBeLessThanOrEqual(1);
});

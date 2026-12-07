const { test, expect } = require('@playwright/test');
const fs = require('node:fs');
const path = require('node:path');

const BASE = 'http://127.0.0.1:4173';
const GAME = '/DARK_RUINS_LEVEL6_V10_PLAYABLE_TEST.html?autotest=1';
const GAME_SOURCE = fs.readFileSync(
  path.join(__dirname, '..', '..', 'DARK_RUINS_LEVEL6_V10_PLAYABLE_TEST.html'),
  'utf8'
);

async function boot(page) {
  await page.goto(BASE + GAME);
  await page.evaluate(() => window.__NULLROOM_TEST__.startV10Level6());
}

test('铁誓不会因进入同一屏幕区域或处于空中就提前触发', async ({ page }) => {
  await boot(page);
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    const initial = api.getFullState();
    const floor = initial.platforms.find(p => p.role === 'boss-arena-floor');

    const airborne = api.canTriggerBossArenaForTest({
      x: 780, y: floor.y - 18, on: false, vy: 0
    });
    const notActuallyStanding = api.canTriggerBossArenaForTest({
      x: 780, y: floor.y - 18, on: true, vy: 0, role: 'tower-floor'
    });
    const tooFarLeft = api.canTriggerBossArenaForTest({
      x: floor.x + 2, y: floor.y - 18, on: true, vy: 0
    });
    const tooFarRight = api.canTriggerBossArenaForTest({
      x: floor.x + floor.w - 8, y: floor.y - 18, on: true, vy: 0
    });

    // Put the player at the same coordinates but with no standing-platform identity.
    api.setPlayer({
      x: 780, y: floor.y - 18, on: true, vy: 0,
      standingPlatform: null, springLiftTimer: 0
    });
    api.autoStep(1);
    const afterOneFrame = api.getFullState();
    return {
      airborne, notActuallyStanding, tooFarLeft, tooFarRight,
      state: afterOneFrame.state,
      bossIntroPlayed: afterOneFrame.bossIntroPlayed,
      bossArenaLocked: afterOneFrame.bossArenaLocked
    };
  });

  expect(result.airborne).toBe(false);
  expect(result.notActuallyStanding).toBe(false);
  expect(result.tooFarLeft).toBe(false);
  expect(result.tooFarRight).toBe(false);
  expect(result.state).toBe('play');
  expect(result.bossIntroPlayed).toBe(false);
  expect(result.bossArenaLocked).toBe(false);
});

test('只有真正站上宽竞技场地面才触发剧情；战斗场内不保留额外高台', async ({ page }) => {
  await boot(page);
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    const before = api.getFullState();
    const floorIndex = before.platforms.findIndex(p => p.role === 'boss-arena-floor');
    const floor = before.platforms[floorIndex];
    api.placePlayerOnPlatform(floorIndex, 700);

    const validLanding = api.canTriggerBossArenaForTest();
    const started = api.triggerBossArenaForTest();
    const state = api.getFullState();
    const overlappingLayers = state.platforms.filter(p =>
      p.solid && p.visible &&
      p.role !== 'boss-arena-floor' &&
      p.role !== 'boss-arena-arch-ledge' &&
      p.role !== 'tower-wall' &&
      p.role !== 'tower-roof' &&
      p.role !== 'boss-lock-wall' &&
      p.x < floor.x + floor.w &&
      p.x + p.w > floor.x &&
      p.y < floor.y + floor.h + 32 &&
      p.y + p.h > floor.y - 260
    );
    return {
      validLanding,
      started,
      gameState: state.state,
      introPlayed: state.bossIntroPlayed,
      locked: state.bossArenaLocked,
      wallCount: state.bossLockWallCount,
      floor: state.bossArenaFloor,
      archLedge: state.platforms.find(p => p.role === 'boss-arena-arch-ledge'),
      walls: state.platforms.filter(p => p.role === 'boss-lock-wall'),
      overlappingLayers
    };
  });

  expect(result.validLanding).toBe(true);
  expect(result.started).toBe(true);
  expect(result.gameState).toBe('dialogue');
  expect(result.introPlayed).toBe(true);
  expect(result.locked).toBe(true);
  expect(result.wallCount).toBe(2);
  expect(result.floor).toMatchObject({ x: 620, y: -2260, w: 320, h: 48 });
  expect(result.archLedge).toMatchObject({x:710,y:-2265,w:140,h:8,solid:true,visible:true});
  expect(result.walls).toEqual(expect.arrayContaining([
    expect.objectContaining({ x: 608, y: -2520, w: 12, h: 260 }),
    expect.objectContaining({ x: 940, y: -2520, w: 12, h: 260 })
  ]));
  expect(result.overlappingLayers).toEqual([]);
});

test('左右封锁墙是真实碰撞墙；铁誓不能越出竞技场；战后恢复守望塔入口', async ({ page }) => {
  await boot(page);
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    const initial = api.getFullState();
    const floorIndex = initial.platforms.findIndex(p => p.role === 'boss-arena-floor');
    const floor = initial.platforms[floorIndex];

    api.placePlayerOnPlatform(floorIndex, 700);
    api.triggerBossArenaForTest();
    api.finishBossDialogueForTest();
    api.autoStep(120); // Finish the Boss entrance cinematic.
    // Arena cleanup removes upper platforms, so resolve the live floor index again.
    const battleFloorIndex = api.getFullState().platforms.findIndex(p => p.role === 'boss-arena-floor');

    // Press into the right wall.
    api.placePlayerOnPlatform(battleFloorIndex, 935);
    api.autoInput({ right: true });
    api.autoStep(8);
    api.autoRelease();
    const rightEdgeX = api.getFullState().player.x;

    // Even flight/rewind-style movement above the wall must remain inside the arena bounds.
    api.setPlayer({
      x: floor.x + floor.w + 60,
      y: floor.y - 240,
      vx: 0,
      vy: 0,
      launchVx: 0,
      on: false,
      standingPlatform: null
    });
    api.autoStep(1);
    const airborneRightEdgeX = api.getFullState().player.x;

    // Press into the left wall.
    api.placePlayerOnPlatform(battleFloorIndex, 621);
    api.autoInput({ left: true });
    api.autoStep(8);
    api.autoRelease();
    const leftEdgeX = api.getFullState().player.x;

    // Try forcing Iron Oath beyond both floor limits; the runtime clamp must hold.
    api.setBossState({
      x: floor.x - 120,
      y: floor.y - 40,
      state: 'guard',
      cooldown: 999,
      stateTimer: 999,
      dashCooldown: 999
    });
    api.autoStep(1);
    const leftBossX = api.getBossState().x;
    api.setBossState({
      x: floor.x + floor.w + 120,
      y: floor.y - 40,
      state: 'guard',
      cooldown: 999,
      stateTimer: 999,
      dashCooldown: 999
    });
    api.autoStep(1);
    const rightBossX = api.getBossState().x;

    // Defeat the Boss. Lock walls must disappear and the temporarily hidden tower floor must return.
    api.triggerBossReward();
    api.autoStep(1);
    const afterDeath = api.getFullState();
    return {
      rightEdgeX, airborneRightEdgeX, leftEdgeX, leftBossX, rightBossX,
      lockedAfterDeath: afterDeath.bossArenaLocked,
      wallsAfterDeath: afterDeath.bossLockWallCount,
      towerEntryRestored: afterDeath.platforms.some(p =>
        p.role === 'tower-floor' && p.x === 930 && p.y === -2260
      )
    };
  });

  expect(result.rightEdgeX).toBeLessThanOrEqual(930);
  expect(result.airborneRightEdgeX).toBeLessThanOrEqual(930);
  expect(result.leftEdgeX).toBeGreaterThanOrEqual(620);
  expect(result.leftBossX).toBeGreaterThanOrEqual(628);
  expect(result.rightBossX).toBeLessThanOrEqual(894);
  expect(result.lockedAfterDeath).toBe(false);
  expect(result.wallsAfterDeath).toBe(0);
  expect(result.towerEntryRestored).toBe(true);
});

test('第六关不会显示嵌入地板的假平台；可踩平台没有过窄踏点', async ({ page }) => {
  await boot(page);
  const result = await page.evaluate(() => {
    const platforms = window.__NULLROOM_TEST__.getFullState().platforms;
    const retired = [45, 46, 48, 49, 50, 51, 52, 53, 54, 55].map(index => ({
      index,
      platform: platforms[index]
    }));
    const narrowWalkable = platforms
      .map((p, index) => ({ ...p, index }))
      .filter(p =>
        p.solid && p.visible &&
        !['tower-wall', 'tower-roof', 'boss-lock-wall', 'climb-wall'].includes(p.role) &&
        p.w < 28
      );
    return { retired, narrowWalkable };
  });

  for (const entry of result.retired) {
    expect(entry.platform.solid, 'retired platform ' + entry.index).toBe(false);
    expect(entry.platform.visible, 'retired platform ' + entry.index).toBe(false);
  }
  expect(result.narrowWalkable).toEqual([]);
});

test('铁誓冲刺预警保留头顶感叹号，不显示“冲刺蓄力”文字', async ({ page }) => {
  await boot(page);
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setBossState({ state: 'dash_windup', stateTimer: 40 });
    api.autoStep(1);
    const cue = document.getElementById('bossWorldCue');
    return {
      cueVisible: cue.classList.contains('visible'),
      cueText: cue.textContent,
      bossState: api.getBossState()?.state
    };
  });

  expect(result.bossState).toBe('dash_windup');
  expect(result.cueVisible).toBe(false);
  expect(result.cueText).not.toContain('冲刺蓄力');

  const dashBlock = GAME_SOURCE.match(/if\(e\.state==='dash_windup'\)\{[\s\S]{0,260}/);
  expect(dashBlock, 'dash windup canvas warning block exists').not.toBeNull();
  expect(dashBlock[0]).toContain("pixelText('!'");
  expect(GAME_SOURCE).not.toContain('冲刺蓄力');
});

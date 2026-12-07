const { test, expect } = require('@playwright/test');
const fs = require('node:fs');
const path = require('node:path');

const GAME = '/DARK_RUINS_LEVEL6_V10_PLAYABLE_TEST.html?autotest=1';
const MAP = JSON.parse(fs.readFileSync(
  path.join(__dirname, '..', '..', 'DARK_RUINS_LEVEL6_MAP_V10_SECRET_EXPLORATION.json'),
  'utf8'
));

async function boot(page) {
  await page.goto('http://127.0.0.1:4173' + GAME);
  await page.evaluate(() => window.__NULLROOM_TEST__.startV10Level6());
  await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setPlayer({ hp: 999, max: 999, inv: 9999 });
    for (let i = 0; i < 3; i++) { try { api.setEnemy(i, { alive: false }); } catch (_) {} }
  });
}

function launchPlan(fromIndex, toIndex) {
  if (fromIndex === 78 && toIndex === 47) return { from: 78, to: 47, x: 665, direction: 'right' };
  const a = MAP.platforms[fromIndex];
  const b = MAP.platforms[toIndex];
  const overlapLeft = Math.max(a.x, b.x);
  const overlapRight = Math.min(a.x + a.w, b.x + b.w);
  const overlap = overlapRight - overlapLeft;
  const centerA = a.x + a.w / 2;
  const centerB = b.x + b.w / 2;

  if (overlap >= 10) {
    const x = Math.max(a.x, Math.min(a.x + a.w - 10, (overlapLeft + overlapRight) / 2 - 5));
    const delta = centerB - (x + 5);
    return { from: fromIndex, to: toIndex, x, direction: Math.abs(delta) < 12 ? null : (delta > 0 ? 'right' : 'left') };
  }

  const direction = centerB > centerA ? 'right' : 'left';
  const x = direction === 'right' ? a.x + a.w - 10 : a.x;
  return { from: fromIndex, to: toIndex, x, direction };
}

async function tryActualJump(page, segment) {
  return page.evaluate(({ from, to, x, direction }) => {
    const api = window.__NULLROOM_TEST__;
    api.placePlayerOnPlatform(from, x);
    const initial = api.getFullState();
    if (!initial.player.on || initial.player.standingPlatformIndex !== from) {
      return { ok: false, landing: initial.player.standingPlatformIndex, reason: 'spawn_not_grounded', x: initial.player.x, y: initial.player.y };
    }

    const movement = direction ? { [direction]: true } : {};
    api.autoInput({ ...movement, jump: true });
    api.autoStep(18);
    api.autoInput({ ...movement, jump: false });

    for (let frame = 1; frame <= 85; frame++) {
      api.autoStep(1);
      const state = api.getFullState();
      if (state.player.on) {
        const landing = state.player.standingPlatformIndex;
        api.autoRelease();
        return {
          ok: landing === to,
          landing,
          frame: frame + 18,
          x: state.player.x,
          y: state.player.y,
          hp: state.player.hp
        };
      }
    }

    const final = api.getFullState();
    api.autoRelease();
    return { ok: false, landing: final.player.standingPlatformIndex, reason: 'no_landing', x: final.player.x, y: final.player.y, hp: final.player.hp };
  }, segment);
}

test('V10 foot-to-heart main route: every ordinary hop can be landed with real physics', async ({ page }) => {
  // This route performs 27 sequential real-physics jumps; allow the complete route to finish.
  test.setTimeout(120_000);
  await boot(page);

  const failed = [];
  for (let i = 0; i < 27; i++) {
    const segment = launchPlan(i, i + 1);
    const result = await tryActualJump(page, segment);
    if (!result.ok) failed.push({ ...segment, ...result });
  }

  expect(
    failed,
    'route segments must not be blocked by unreachable gaps or intervening platforms'
  ).toEqual([]);
});

test('V10 awakening lift carries the player from H1300 to H1500', async ({ page }) => {
  await boot(page);

  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.placePlayerOnPlatform(27, 900);
    api.autoInput({ right: true });
    api.autoStep(40);
    api.autoRelease();
    const duringLift = api.getFullState();
    api.autoStep(110);
    return { duringLift, final: api.getFullState() };
  });

  expect(result.duringLift.liftTriggered).toBe(true);
  expect(result.final.liftActive).toBe(false);
  expect(result.final.player.on).toBe(true);
  expect(result.final.player.standingPlatformIndex).toBe(28);
  expect(result.final.player.y).toBe(-1367);
});

test('V10 post-awakening route reaches the forehead arena through the intended ear-return bypass', async ({ page }) => {
  await boot(page);

  // The right-side ear return ledges form a physical alternate connector
  // between the neck and face route. The intermediate ledges intercept a
  // direct 40 -> 41 jump, so the intended route is tested explicitly.
  const route = [
    ...Array.from({ length: 11 }, (_, i) => [28 + i, 29 + i]),
    [39, 41],
    [41, 75]
  ];

  const failed = [];
  for (const [from, to] of route) {
    const segment = launchPlan(from, to);
    const result = await tryActualJump(page, segment);
    if (!result.ok) failed.push({ ...segment, ...result });
  }
  expect(failed, 'ordinary shoulder/neck/face jumps must connect to the ear return route').toEqual([]);

  const walk1 = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.autoInput({ left: true });
    for (let frame = 1; frame <= 85; frame++) {
      api.autoStep(1);
      const state = api.getFullState();
      if (state.player.on && state.player.standingPlatformIndex === 42) {
        api.autoRelease();
        return { ok: true, frame, x: state.player.x, y: state.player.y };
      }
    }
    const state = api.getFullState();
    api.autoRelease();
    return { ok: false, frame: 85, x: state.player.x, y: state.player.y, platform: state.player.standingPlatformIndex };
  });
  expect(walk1.ok, `ear return bridge should walk onto platform 42: ${JSON.stringify(walk1)}`).toBe(true);

  const finalEdges = [[42, 43], [43, 44], [44, 78], [78, 47]];
  const finalFailed = [];
  for (const [from, to] of finalEdges) {
    const segment = launchPlan(from, to);
    const result = await tryActualJump(page, segment);
    if (!result.ok) finalFailed.push({ ...segment, ...result });
  }
  expect(finalFailed, 'crown route must physically land on the forehead arena floor').toEqual([]);

  const towerEntry = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.placePlayerOnPlatform(47, 930);
    api.autoInput({ right: true });
    for (let frame = 1; frame <= 12; frame++) {
      api.autoStep(1);
      const state = api.getFullState();
      if (state.player.on && state.player.standingPlatformIndex === 80) {
        api.autoRelease();
        return { ok: true, frame, x: state.player.x };
      }
    }
    const state = api.getFullState();
    api.autoRelease();
    return { ok: false, frame: 12, x: state.player.x, platform: state.player.standingPlatformIndex };
  });
  expect(towerEntry.ok, `forehead arena should connect to the watchtower door: ${JSON.stringify(towerEntry)}`).toBe(true);
});

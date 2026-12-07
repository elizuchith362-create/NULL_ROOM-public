const { test, expect } = require('@playwright/test');

const GAME = '/DARK_RUINS_LEVEL6_V10_PLAYABLE_TEST.html?autotest=1';

async function bootV10(page) {
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  await page.goto('http://127.0.0.1:4173' + GAME);
  const state = await page.evaluate(() => window.__NULLROOM_TEST__?.startV10Level6());
  expect(state, 'V10 test API must start the level').toBeTruthy();
  expect(errors, 'runtime must not throw JavaScript errors on startup').toEqual([]);
  return state;
}

async function jumpUntilPlatform(page, direction, fromIndex, targetIndex, holdFrames = 18, maxAirFrames = 70) {
  return page.evaluate(({ direction, fromIndex, targetIndex, holdFrames, maxAirFrames }) => {
    const api = window.__NULLROOM_TEST__;
    const initial = api.getFullState();
    if (initial.player.standingPlatformIndex !== fromIndex) {
      return {
        landed: false,
        landedOn: initial.player.standingPlatformIndex,
        frame: 0,
        x: initial.player.x,
        y: initial.player.y,
        hp: initial.player.hp
      };
    }
    const moveInput = direction ? { [direction]: true } : {};
    api.autoInput({ ...moveInput, jump: true });
    api.autoStep(holdFrames);
    api.autoInput({ ...moveInput, jump: false });

    // Advance the real game physics one frame at a time and stop immediately
    // on landing. This prevents the test itself from walking off a platform
    // after a valid landing and then misreporting the lower side ledge.
    for (let frame = 1; frame <= maxAirFrames; frame++) {
      api.autoStep(1);
      const state = api.getFullState();
      if (state.player.on) {
        const landedOn = state.player.standingPlatformIndex;
        api.autoRelease();
        return {
          landed: landedOn === targetIndex,
          landedOn,
          frame: holdFrames + frame,
          x: state.player.x,
          y: state.player.y,
          hp: state.player.hp
        };
      }
    }

    const state = api.getFullState();
    api.autoRelease();
    return {
      landed: false,
      landedOn: state.player.standingPlatformIndex,
      frame: holdFrames + maxAirFrames,
      x: state.player.x,
      y: state.player.y,
      hp: state.player.hp
    };
  }, { direction, fromIndex, targetIndex, holdFrames, maxAirFrames });
}

test('V10 runtime loads the actual vertical map and fixed exit', async ({ page }) => {
  const state = await bootV10(page);

  expect(state.level).toBe(6);
  expect(state.worldWidth).toBe(1100);
  expect(state.worldHeight).toBe(2640);
  expect(state.mapPlatformCount).toBe(104);
  expect(state.mapDecorationCount).toBe(124);
  expect(state.mapSectionCount).toBe(7);
  expect(state.player).toMatchObject({ x: 24, y: 133, on: true });
  expect(state.exit).toEqual({ x: 1048, y: -2472, w: 18, h: 24 });
  expect(state.boss).toMatchObject({ x: 761, y: -2300, alive: true });
});

test('player can really jump from the foot ground onto V10 platform 1', async ({ page }) => {
  await bootV10(page);

  await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.autoInput({ right: true });
    api.autoStep(238);
    api.autoRelease();
  });

  const beforeJump = await page.evaluate(() => window.__NULLROOM_TEST__.getFullState());
  expect(beforeJump.player.x).toBeGreaterThan(380);
  expect(beforeJump.player.on).toBe(true);
  expect(beforeJump.player.standingPlatformIndex).toBe(0);

  const landing = await jumpUntilPlatform(page, 'right', 0, 1);
  expect(landing.landed, `player should land on platform 1; got ${landing.landedOn} at (${landing.x}, ${landing.y})`).toBe(true);
  expect(landing.x).toBeGreaterThanOrEqual(430);
  expect(landing.x).toBeLessThan(508);
});

test('all four Z-shaped tower jumps use the real player physics and collisions', async ({ page }) => {
  await bootV10(page);

  const route = [
    // The main floor platforms overlap in a 36px-wide central lane.
    // A straight-up jump through that shared lane avoids optional side connectors.
    { from: 80, x: 1000, to: 84, direction: null },
    { from: 84, x: 1000, to: 85, direction: null },
    { from: 85, x: 1000, to: 86, direction: null },
    { from: 86, x: 1000, to: 87, direction: null },
    { from: 87, x: 1000, to: 88, direction: null }
  ];

  for (const segment of route) {
    await page.evaluate(({ from, x }) => {
      window.__NULLROOM_TEST__.placePlayerOnPlatform(from, x);
    }, segment);

    const landing = await jumpUntilPlatform(page, segment.direction, segment.from, segment.to);
    expect(
      landing.landed,
      `expected a physical landing on platform ${segment.to}; got ${landing.landedOn} at (${landing.x}, ${landing.y}) after ${landing.frame} frames`
    ).toBe(true);
  }
});

test('vertical camera follows the player while preserving world coordinates', async ({ page }) => {
  await bootV10(page);

  await page.evaluate(() => {
    window.__NULLROOM_TEST__.placePlayerOnPlatform(88, 1000);
    window.__NULLROOM_TEST__.autoStep(2);
  });

  const state = await page.evaluate(() => window.__NULLROOM_TEST__.getFullState());
  expect(state.player.y).toBeLessThan(-2400);
  expect(state.cameraY).toBeLessThan(-2400);
  expect(state.exit).toEqual({ x: 1048, y: -2472, w: 18, h: 24 });
});

const { test, expect } = require('@playwright/test');

const BASE = 'http://127.0.0.1:4173';

async function boot(page) {
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  await page.goto(BASE + '/DARK_RUINS_LEVEL6_V10_PLAYABLE_TEST.html?autotest=1');
  await page.evaluate(() => { const api=window.__NULLROOM_TEST__;api.startV10Level6();api.selectParkour('wallClimb'); });
  return errors;
}

async function placeBesideTestWall(page, extraPlayer = {}) {
  return page.evaluate(extraPlayer => {
    const api = window.__NULLROOM_TEST__;
    api.setPlayer({
      x: 920, y: -2400, vx: 0, vy: 0, launchVx: 0,
      on: false, standingPlatform: null, jumpsRemaining: 1,
      ...extraPlayer
    });
    api.setWallClimbState({
      active: false, wall: null, side: 0, usedHeight: 0,
      stamina: 100, exhausted: false, frameDy: 0, wallJumpCooldown: 0
    });
    return api.getFullState().player;
  }, extraPlayer);
}

test('V10 wall grab uses first jump press; releasing keeps grip and second press wall-jumps', async ({ page }) => {
  const errors = await boot(page);
  await placeBesideTestWall(page);

  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.autoInput({ jump: true });
    api.autoStep(1);
    const grabbed = api.getFullState().player;
    api.autoInput({ jump: false });
    api.autoStep(1);
    const released = api.getFullState().player;
    api.autoInput({ jump: true });
    api.autoStep(1);
    const wallJumped = api.getFullState().player;
    api.setPlayer({ x: 500, y: -2400, vx: 0, vy: 0, on: false });
    api.autoInput({ jump: false });
    api.autoStep(1);
    api.autoInput({ jump: true });
    api.autoStep(1);
    return { grabbed, released, wallJumped, noContact: api.getFullState().player };
  });

  expect(result.grabbed.wallClimbing).toBe(true);
  expect(result.released.wallClimbing).toBe(true);
  expect(result.wallJumped.wallClimbing).toBe(false);
  expect(result.wallJumped.vy).toBeLessThan(0);
  expect(result.noContact.wallClimbing).toBe(false);
  expect(await page.locator('[data-key="up"]').count()).toBe(1);
  expect(await page.locator('[data-key="jump"]').count()).toBe(1);
  expect(await page.locator('[data-key="wallJump"]').count()).toBe(0);
  expect(errors).toEqual([]);
});

test('climbing moves at the configured rate and idle grip slides while draining stamina', async ({ page }) => {
  const errors = await boot(page);
  await placeBesideTestWall(page, { x: 500 });

  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setWallClimbState({
      active: true, wall: { x: 510, y: -3000, w: 12, h: 1200 }, side: 1
    });
    api.autoInput({ up: true });
    api.autoStep(60);
    const climbing = api.getFullState().player;
    api.autoInput({ up: false });
    api.autoStep(1);
    return { climbing, idle: api.getFullState().player };
  });

  expect(result.climbing.wallClimbing).toBe(true);
  expect(result.climbing.wallHeightUsed).toBeCloseTo(180, 0);
  expect(result.climbing.y).toBeCloseTo(-2580, 0);
  expect(result.climbing.wallStamina).toBeLessThan(70);
  expect(result.idle.y).toBeGreaterThan(result.climbing.y);
  expect(errors).toEqual([]);
});

test('20-body-height budget cannot be exceeded by continued input or re-grabbing', async ({ page }) => {
  const errors = await boot(page);
  await placeBesideTestWall(page, { x: 500 });

  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setWallClimbState({
      active: true, wall: { x: 510, y: -3000, w: 12, h: 1200 },
      side: 1, usedHeight: 359, stamina: 100, exhausted: false
    });
    api.autoInput({ up: true });
    api.autoStep(2);
    const atLimit = api.getFullState().player;
    api.autoInput({ jump: false });
    api.autoStep(1);
    api.autoInput({ jump: true, up: true });
    api.autoStep(1);
    return { atLimit, afterRegrab: api.getFullState().player };
  });

  expect(result.atLimit.wallHeightUsed).toBe(360);
  expect(result.afterRegrab.wallHeightUsed).toBe(360);
  expect(result.afterRegrab.wallClimbing).toBe(false);
  expect(errors).toEqual([]);
});

test('empty stamina forces a slide and prevents upward movement', async ({ page }) => {
  const errors = await boot(page);
  await placeBesideTestWall(page, { x: 500 });

  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setWallClimbState({
      active: true, wall: { x: 510, y: -2500, w: 12, h: 1000 },
      side: 1, stamina: 100, exhausted: false, usedHeight: 0
    });
    api.autoStep(180);
    const exhausted = api.getFullState().player;
    api.autoInput({ up: true });
    api.autoStep(10);
    return { exhausted, afterUp: api.getFullState().player };
  });

  expect(result.exhausted.wallStamina).toBe(0);
  expect(result.exhausted.wallExhausted).toBe(true);
  expect(result.afterUp.wallHeightUsed).toBe(0);
  expect(result.afterUp.y).toBeGreaterThan(result.exhausted.y);
  expect(errors).toEqual([]);
});

test('independent wall-jump input follows direction and preserves double-jump charge', async ({ page }) => {
  const errors = await boot(page);
  await placeBesideTestWall(page, { x: 500, jumpsRemaining: 1 });

  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setWallClimbState({
      active: true, wall: { x: 510, y: -3000, w: 12, h: 1200 },
      side: 1, stamina: 80, usedHeight: 60
    });
    api.autoInput({ jump: false, left: true });
    api.autoStep(1);
    api.autoInput({ jump: true, left: true });
    api.autoStep(1);
    return api.getFullState().player;
  });

  expect(result.wallClimbing).toBe(false);
  expect(result.vx).toBeLessThan(0);
  expect(result.vy).toBeLessThan(0);
  expect(result.jumpsRemaining).toBe(1);
  expect(errors).toEqual([]);
});


test('wall jump without a direction automatically launches away from the wall', async ({ page }) => {
  const errors = await boot(page);
  await placeBesideTestWall(page);

  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setWallClimbState({
      active: true, wall: { x: 930, y: -3000, w: 12, h: 1200 },
      side: 1, stamina: 80, usedHeight: 60
    });
    api.autoInput({ jump: false });
    api.autoStep(1);
    api.autoInput({ jump: true });
    api.autoStep(1);
    return api.getFullState().player;
  });

  expect(result.wallClimbing).toBe(false);
  expect(result.vx).toBeLessThan(0);
  expect(result.jumpsRemaining).toBe(1);
  expect(errors).toEqual([]);
});

test('wall stamina recovers off the wall over the configured three seconds', async ({ page }) => {
  const errors = await boot(page);
  await placeBesideTestWall(page);

  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setWallClimbState({
      active: false, wall: null, stamina: 0, exhausted: true
    });
    api.autoStep(180);
    return api.getFullState().player;
  });

  expect(result.wallStamina).toBe(100);
  expect(result.wallExhausted).toBe(false);
  expect(errors).toEqual([]);
});

const { test, expect } = require('@playwright/test');

const BASE = 'http://127.0.0.1:4173';

async function bootLevel6(page) {
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  await page.goto(BASE + '/dark_ruins_v4.html?autotest=1');
  await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setLevel(6);
    api.selectParkour('wallClimb');
  });
  return errors;
}

async function placeAtRealWestTowerWall(page, y = -2400) {
  return page.evaluate(y => {
    const api = window.__NULLROOM_TEST__;
    const state = api.getFullState();
    const wall = state.platforms.find(p => p.role === 'tower-wall' && p.x === 930);
    if (!wall) throw new Error('第六关真实西侧塔墙不存在');
    api.setPlayer({
      x: wall.x - 10, y, vx: 0, vy: 0, launchVx: 0,
      on: false, standingPlatform: null, jumpsRemaining: 2
    });
    api.setWallClimbState({
      active: false, wall: null, side: 0, usedHeight: 0,
      stamina: 100, exhausted: false, frameDy: 0, wallJumpCooldown: 0
    });
    return { wall, player: api.getFullState().player };
  }, y);
}

test('level 6 real west tower wall is discoverable and grabs from its actual collision edge', async ({ page }) => {
  const errors = await bootLevel6(page);
  const setup = await placeAtRealWestTowerWall(page);

  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.autoInput({ jump: true });
    api.autoStep(1);
    return api.getFullState();
  });

  expect(setup.wall).toMatchObject({ x: 930, y: -2480, w: 12, h: 170, role: 'tower-wall' });
  expect(result.player.wallClimbing).toBe(true);
  expect(result.player.x + result.player.w).toBe(930);
  await expect(page.locator('#wallJumpButton')).toHaveClass(/visible/);
  expect(errors).toEqual([]);
});

test('jump plus up climbs; releasing jump immediately detaches', async ({ page }) => {
  const errors = await bootLevel6(page);
  await placeAtRealWestTowerWall(page);

  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.autoInput({ jump: true, up: true });
    api.autoStep(20);
    const climbing = api.getFullState().player;
    api.autoInput({ jump: false, up: false });
    api.autoStep(1);
    return { climbing, released: api.getFullState().player };
  });

  expect(result.climbing.wallClimbing).toBe(true);
  expect(result.climbing.x + result.climbing.w).toBe(930);
  expect(result.climbing.y).toBeLessThan(-2400);
  expect(result.climbing.wallHeightUsed).toBeGreaterThan(0);
  expect(result.released.wallClimbing).toBe(false);
  expect(result.released.vy).toBeGreaterThan(0);
  expect(errors).toEqual([]);
});

test('wall jump from the real tower wall launches in the requested direction', async ({ page }) => {
  const errors = await bootLevel6(page);
  await placeAtRealWestTowerWall(page);

  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.autoInput({ jump: true });
    api.autoStep(1);
    api.autoInput({ jump: true, left: true, wallJump: true });
    api.autoStep(1);
    api.autoInput({ wallJump: false, left: true });
    return api.getFullState().player;
  });

  expect(result.wallClimbing).toBe(false);
  expect(result.vx).toBeLessThan(0);
  await expect(page.locator('#wallJumpButton')).not.toHaveClass(/visible/);
  expect(result.vy).toBeLessThan(0);
  expect(result.jumpsRemaining).toBe(2);
  expect(errors).toEqual([]);
});

test('climbing into the real tower roof edge releases instead of remaining attached beyond the wall', async ({ page }) => {
  const errors = await bootLevel6(page);
  await placeAtRealWestTowerWall(page, -2470);

  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.autoInput({ jump: true, up: true });
    api.autoStep(12);
    const state = api.getFullState();
    return {
      player: state.player,
      wall: state.platforms.find(p => p.role === 'tower-wall' && p.x === 930)
    };
  });

  expect(result.wall).toBeTruthy();
  expect(result.player.wallClimbing).toBe(false);
  expect(result.player.y + result.player.h).toBeLessThanOrEqual(result.wall.y + 1);
  expect(errors).toEqual([]);
});

test('sliding off the real tower wall does not leave the player embedded in its wall or roof', async ({ page }) => {
  const errors = await bootLevel6(page);
  await placeAtRealWestTowerWall(page, -2318);

  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.autoInput({ jump: true });
    api.autoStep(1);
    api.autoInput({ jump: false, down: true });
    api.autoStep(24);
    const beforeRelease = api.getFullState().player;
    api.autoInput({ jump: false, down: false });
    api.autoStep(12);
    const finalState = api.getFullState();
    const wall = finalState.platforms.find(p => p.role === 'tower-wall' && p.x === 930);
    return { beforeRelease, afterRelease: finalState.player, wall };
  });

  expect(result.beforeRelease.wallClimbing).toBe(false);
  expect(result.afterRelease.wallClimbing).toBe(false);
  // The wall ends at y=-2310. The player may already have landed on the
  // tower-floor collision surface during the release window, so a stable Y
  // is valid; what matters is that the hitbox is fully below the wall segment.
  expect(result.wall).toBeTruthy();
  expect(result.afterRelease.y + result.afterRelease.h).toBeGreaterThan(result.wall.y + result.wall.h);
  expect(result.afterRelease.x + result.afterRelease.w).toBeLessThanOrEqual(result.wall.x);
  expect(errors).toEqual([]);
});

test('触屏墙跳按钮只在攀墙时出现，点击后执行独立墙跳', async ({ page }) => {
  const errors = await bootLevel6(page);
  await placeAtRealWestTowerWall(page);
  await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.autoInput({jump:true});
    api.autoStep(1);
    // Keep the grip key held; wall jump is an independent input.
  });
  const button = page.locator('#wallJumpButton');
  await expect(button).toHaveClass(/visible/);
  await button.click();
  await page.evaluate(() => window.__NULLROOM_TEST__.autoStep(1));
  const player = await page.evaluate(() => window.__NULLROOM_TEST__.getFullState().player);
  expect(player.wallClimbing).toBe(false);
  expect(player.vx).toBeLessThan(0);
  await expect(button).not.toHaveClass(/visible/);
  expect(errors).toEqual([]);
});
test('攀爬也能抓住守望塔东墙的真实内侧边缘', async ({ page }) => {
  const errors = await bootLevel6(page);
  const setup = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    const state = api.getFullState();
    const wall = state.platforms.find(p => p.role === 'tower-wall' && p.x === 1080);
    if (!wall) throw new Error('第六关真实东侧塔墙不存在');
    api.setPlayer({
      x: wall.x - 10, y: -2400, vx: 0, vy: 0, launchVx: 0,
      on: false, standingPlatform: null, jumpsRemaining: 2
    });
    api.setWallClimbState({
      active: false, wall: null, side: 0, usedHeight: 0,
      stamina: 100, exhausted: false, frameDy: 0, wallJumpCooldown: 0
    });
    return wall;
  });
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.autoInput({ jump: true });
    api.autoStep(1);
    return api.getFullState().player;
  });
  expect(setup).toMatchObject({ x: 1080, y: -2480, w: 12, h: 220, role: 'tower-wall' });
  expect(result.wallClimbing).toBe(true);
  expect(result.x + result.w).toBe(1080);
  expect(errors).toEqual([]);
});

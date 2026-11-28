const { test, expect } = require('@playwright/test');

const BASE = 'http://127.0.0.1:4173';

async function bootIntegratedLevel6(page) {
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  await page.goto(BASE + '/dark_ruins_v4.html?autotest=1');
  const state = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setLevel(6);
    const before = api.getFullState();
    const selected = api.selectParkour('wallClimb');
    return { before, selected, after: api.getFullState() };
  });
  expect(state.after.level).toBe(6);
  expect(state.selected).toBe(true);
  expect(state.after.parkourSkill).toBe('wallClimb');
  return { errors, state: state.after };
}

async function placeAtIntegratedWestTowerWall(page, y = -2400) {
  return page.evaluate(y => {
    const api = window.__NULLROOM_TEST__;
    const state = api.getFullState();
    const wall = state.platforms.find(p => p.role === 'tower-wall' && p.x === 930);
    if (!wall) throw new Error('整合版第六关西侧塔墙不存在');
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

test('正式 V4 整合版：第六关西侧塔墙：跳跃键抓墙，跳跃键+上方向键攀爬', async ({ page }) => {
  const { errors } = await bootIntegratedLevel6(page);
  const setup = await placeAtIntegratedWestTowerWall(page);

  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.autoInput({ jump: true });
    api.autoStep(1);
    const grabbed = api.getFullState().player;
    api.autoInput({ jump: true, up: true });
    api.autoStep(20);
    const climbing = api.getFullState().player;
    api.autoRelease();
    return { grabbed, climbing };
  });

  expect(setup.wall).toMatchObject({ x: 930, y: -2480, w: 12, h: 170, role: 'tower-wall' });
  expect(result.grabbed.wallClimbing).toBe(true);
  expect(result.grabbed.x + result.grabbed.w).toBe(930);
  expect(result.climbing.wallClimbing).toBe(true);
  expect(result.climbing.x + result.climbing.w).toBe(930);
  expect(result.climbing.y).toBeLessThan(-2400);
  expect(result.climbing.wallHeightUsed).toBeGreaterThan(0);
  expect(errors).toEqual([]);
});

test('正式 V4 整合版：塔墙独立墙跳输入能向指定方向弹出', async ({ page }) => {
  const { errors } = await bootIntegratedLevel6(page);
  await placeAtIntegratedWestTowerWall(page);

  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.autoInput({ jump: true });
    api.autoStep(1);
    api.autoInput({ jump: true, left: true, wallJump: true });
    api.autoStep(1);
    api.autoInput({ wallJump: false, left: true });
    api.autoRelease();
    return api.getFullState().player;
  });

  expect(result.wallClimbing).toBe(false);
  expect(result.vx).toBeLessThan(0);
  expect(result.vy).toBeLessThan(0);
  expect(result.jumpsRemaining).toBe(2);
  expect(errors).toEqual([]);
});

test('正式 V4 整合版：墙顶边缘会释放攀爬，不会卡在塔顶碰撞体', async ({ page }) => {
  const { errors } = await bootIntegratedLevel6(page);
  await placeAtIntegratedWestTowerWall(page, -2470);

  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.autoInput({ jump: true, up: true });
    api.autoStep(12);
    api.autoRelease();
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

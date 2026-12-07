const { test, expect } = require('@playwright/test');

const GAME = '/dark_ruins_v4.html?autotest=1';

async function bootLevel7(page) {
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  await page.goto('http://127.0.0.1:4173' + GAME);

  const state = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    if (!api) throw new Error('2D runtime audit API is missing');
    // Level 7 inherits the spell learned in earlier chapters; seed the clean test browser with that existing progression.
    localStorage.setItem('nullroom_magic_skills', JSON.stringify(['fireball']));
    localStorage.setItem('nullroom_magic_skill', 'fireball');
    if (!api.setLevel(7)) throw new Error('Could not initialize level 7');
    return api.getFullState();
  });

  expect(errors, 'level 7 must initialize without runtime errors').toEqual([]);
  return state;
}

test('level 7 loads the full sky-prison ACT map and retains Android touch controls', async ({ page }) => {
  const state = await bootLevel7(page);

  expect(state.level).toBe(7);
  expect(state.state).toBe('play');
  expect(state.worldWidth).toBe(9960);
  expect(state.worldHeight).toBe(805);
  expect(state.player).toMatchObject({ x: 24, y: 133, on: true });
  expect(state.mapPlatformCount).toBe(92);
  expect(state.movingPlatformCount).toBe(8);
  expect(state.level7SecretRoomCount).toBe(2);
  expect(state.level7SecretFound).toEqual([false, false]);
  expect(state.level7EnemyCount).toBe(42);
  expect(state.level7HazardCount).toBe(20);
  expect(state.level7ArrowTrapCount).toBe(16);
  expect(state.level7EnemyTypes).toEqual(
    expect.arrayContaining(['normal', 'hunter', 'stormflyer', 'jailerSword', 'jailerArcher'])
  );
  expect(state.touchControlsPresent).toBe(true);
  expect(state.downSlashUnlocked).toBe(false);
  expect(state.spikeGeometry.length).toBe(20);
  expect(state.level7SecretRoomLabels).toEqual([
    '隐藏牢房 A：云端档案室',
    '隐藏牢房 B：无名囚室'
  ]);
});

test('level 7 includes vertical and horizontal moving platforms and a two-way camera range', async ({ page }) => {
  const initial = await bootLevel7(page);
  const verticalPlatform = initial.platformGeometry.find(p => p.moving && p.moveAxis === 'y');
  const horizontalPlatform = initial.platformGeometry.find(p => p.moving && p.moveAxis === 'x');

  expect(verticalPlatform).toBeTruthy();
  expect(verticalPlatform.rangeY).toBeGreaterThan(0);
  expect(horizontalPlatform).toBeTruthy();

  const moved = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    const before = api.getFullState().platformGeometry.find(p => p.moving && p.moveAxis === 'y');
    api.autoStep(24);
    const after = api.getFullState().platformGeometry.find(p => p.moving && p.moveAxis === 'y');
    api.setPlayer({ x: 6400, y: -180, vx: 0, vy: 0, on: false });
    api.autoStep(1);
    return {
      beforeY: before.y,
      afterY: after.y,
      cameraY: api.getFullState().cameraY,
      playerY: api.getFullState().player.y
    };
  });

  expect(Math.abs(moved.afterY - moved.beforeY)).toBeGreaterThan(2);
  expect(moved.playerY).toBeLessThan(-100);
  expect(moved.cameraY).toBeLessThan(-80);
});

test('both hidden prison rooms can be opened with the existing touch interaction input', async ({ page }) => {
  await bootLevel7(page);

  const first = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setPlayer({ x: 1030, y: -236, vx: 0, vy: 0, on: false, inv: 0 });
    api.autoInput({ interact: true });
    api.autoStep(1);
    api.autoInput({ interact: false });
    return api.getFullState();
  });

  expect(first.level7SecretFound).toEqual([true, false]);

  const second = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setPlayer({ x: 2690, y: 312, vx: 0, vy: 0, on: false, inv: 0 });
    api.autoInput({ interact: true });
    api.autoStep(1);
    api.autoInput({ interact: false });
    return api.getFullState();
  });

  expect(second.level7SecretFound).toEqual([true, true]);
});

test('armored sword jailer telegraphs and performs its close-range attack', async ({ page }) => {
  await bootLevel7(page);

  const state = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    const all = api.getFullState().enemies;
    const index = all.findIndex(e => e.type === 'jailerSword');
    if (index < 0) throw new Error('Sword-and-shield jailer did not spawn');

    api.setPlayer({ x: 875, y: -40, vx: 0, vy: 0, on: true, inv: 0, face: 1 });
    api.setEnemy(index, {
      x: 890, y: -40, dir: -1, aggro: true,
      state: 'patrol', stateTimer: 0, attackCooldown: 0, attackHit: false, stunTimer: 0
    });
    api.autoStep(1);
    const windup = api.getFullState().enemies[index];
    api.autoStep(23);
    const follow = api.getFullState().enemies[index];
    return { windup, follow };
  });

  expect(state.windup.state).toBe('windup');
  expect(state.follow.state).toBe('swing');
});

test('armored crossbow jailer aims and releases a real hostile arrow', async ({ page }) => {
  await bootLevel7(page);

  const state = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    const all = api.getFullState().enemies;
    const index = all.findIndex(e => e.type === 'jailerArcher' && e.x > 1900);
    if (index < 0) throw new Error('Crossbow jailer did not spawn');

    api.setPlayer({ x: 1800, y: -22, vx: 0, vy: 0, on: true, inv: 0, face: 1 });
    api.setEnemy(index, {
      x: 1940, y: -22, dir: -1, aggro: true,
      state: 'patrol', stateTimer: 0, shootCooldown: 0, stunTimer: 0
    });
    api.autoStep(1);
    const aiming = api.getFullState().enemies[index];
    api.autoStep(28);
    const fired = api.getFullState();
    return { aiming, arrows: fired.arrowProjectileCount, state: fired.enemies[index].state };
  });

  expect(state.aiming.state).toBe('aim');
  expect(state.arrows).toBeGreaterThan(0);
  expect(state.state).toBe('reload');
});

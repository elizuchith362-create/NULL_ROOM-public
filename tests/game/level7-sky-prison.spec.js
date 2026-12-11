const { test, expect } = require('@playwright/test');

const GAME = '/dark_ruins_level7.html?autotest=1';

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
  expect(state.mapPlatformCount).toBe(97);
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

test('section lights are real safe landings and an in-run retry preserves the latest checkpoint', async ({ page }) => {
  const initial = await bootLevel7(page);
  expect(initial.level7Route.sections).toHaveLength(7);
  const checkpoints = initial.level7Route.checkpoints;
  expect(checkpoints).toHaveLength(6);
  expect(initial.level7Route.activeCheckpoint).toBeNull();
  for (const cp of checkpoints) {
    const pl = initial.platformGeometry[cp.platformIndex];
    expect(pl.landingCollision).toBe(true);
    expect(pl.moving).toBe(false);
    expect(pl.y).toBe(cp.y);
    expect(cp.x).toBeGreaterThan(pl.x + 8);
    expect(cp.x).toBeLessThan(pl.x + pl.w - 8);
    expect(initial.hazards.every(h => !(cp.x + 12 > h.x && cp.x - 12 < h.x + h.w && cp.y > h.y && cp.y - 18 < h.y + h.h))).toBe(true);
  }
  const cp = checkpoints[2];
  const down = await page.evaluate(({ point, earlier }) => {
    const api = window.__NULLROOM_TEST__;
    api.setPlayer({ x: point.x - 5, y: point.y - 18, vx: 0, vy: 0, on: false, inv: 90 });
    api.autoStep(2);
    api.setPlayer({ x: earlier.x - 5, y: earlier.y - 18, vx: 0, vy: 0, on: false, inv: 90 });
    api.autoStep(2);
    api.setPlayer({ hp: 0 });
    api.autoStep(1);
    return api.getFullState();
  }, { point: cp, earlier: checkpoints[0] });
  expect(down.state).toBe('dead');
  expect(down.level7Route.activeCheckpoint).toBe(cp.id);
  await expect(page.locator('#restart')).toHaveText('从检查点重试');
  await page.locator('#restart').click();
  await expect.poll(async () => page.evaluate(() => window.__NULLROOM_TEST__.getFullState().player.x)).toBeCloseTo(cp.x - 5, 2);
  const resumed = await page.evaluate(() => window.__NULLROOM_TEST__.getFullState());
  expect(resumed.state).toBe('play');
  expect(resumed.level7Route.activeCheckpoint).toBe(cp.id);
  expect(resumed.player).toMatchObject({ hp: 6, on: true });
  await expect(page.locator('#level7RouteHud')).toBeVisible();
});

test('the optional high route rejoins the floor and the visible gate can finish Level 7', async ({ page }) => {
  const initial = await bootLevel7(page);
  const bypass = initial.platformGeometry.filter(p => p.role === 'level7-bypass');
  expect(bypass).toHaveLength(4);
  const main = initial.platformGeometry.find(p => p.ground && p.x === 6660);
  expect(main).toBeTruthy();
  expect(bypass.every(p => p.x > main.x && p.x + p.w < main.x + main.w && p.y < main.y && p.landingCollision)).toBe(true);
  const result = await page.evaluate(({ path, floor }) => {
    const api = window.__NULLROOM_TEST__;
    api.setPlayer({ x: path[0].x + 35, y: floor.y - 18, vx: 0, vy: 0, on: true, inv: 120 });
    api.autoInput({ jump: true });
    api.autoStep(46);
    api.autoInput({ jump: false });
    const first = api.getFullState().player;
    api.setPlayer({ x: path.at(-1).x + path.at(-1).w + 8, y: path.at(-1).y - 18, vx: 0, vy: 0, on: false, inv: 120 });
    api.autoStep(30);
    const rejoined = api.getFullState().player;
    return { first, rejoined };
  }, { path: bypass, floor: main });
  expect(result.first.standingPlatformRole).toBe('level7-bypass');
  expect(result.rejoined.y + result.rejoined.h).toBe(main.y);
  await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    const { exit } = api.getFullState();
    api.setPlayer({ x: exit.x + 4, y: exit.y + exit.h - 18, vx: 0, vy: 0, on: true, inv: 120 });
    api.autoInput({ interact: true });
    api.autoStep(1);
    api.autoInput({ interact: false });
  });
  await expect(page.locator('#gatepanel')).toBeVisible();
  await page.locator('#gatecontinue').click();
  expect(await page.evaluate(() => JSON.parse(localStorage.getItem('nullroom_save_v1')).dark_ruins_level7_complete)).toBe(true);
});

test('the nameless cell has a normal-jump return around the low iron wall', async ({ page }) => {
  await bootLevel7(page);
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setPlayer({ x: 2774, y: 312, vx: 0, vy: 0, on: true, inv: 999 });
    api.autoInput({ right: true });
    api.autoStep(27);
    api.autoInput({ right: false });
    const underWall = api.getFullState().player;
    const hop = (frames, walk) => {
      api.autoInput({ jump: true, right: true });
      api.autoStep(walk);
      api.autoInput({ right: false });
      api.autoStep(frames - walk);
      api.autoInput({ jump: false });
      return api.getFullState().player;
    };
    const first = hop(46, 12);
    const second = hop(46, 13);
    const third = hop(46, 14);
    return { underWall, first, second, third };
  });
  expect(result.underWall.x).toBeGreaterThan(2808);
  expect(result.first.y + result.first.h).toBe(275);
  expect(result.second.y + result.second.h).toBe(220);
  expect(result.third.y + result.third.h).toBe(150);
});

test('seven sectors connect through ordinary-jump geometry and the lift waiting ledge is safe through its cycle', async ({ page }) => {
  const { platformGeometry: geometry, platforms, level7Route: route, exit, hazards } = await bootLevel7(page);
  const fixed = geometry.filter(p => p.landingCollision && !p.moving && !p.role.startsWith('level7-secret') && !p.role.startsWith('secret-') && p.role !== 'level7-bypass');
  const moving = geometry.map((p, index) => ({ ...p, baseX: platforms[index].baseX, range: platforms[index].range })).filter(p => p.landingCollision && p.moving);
  // Fixed platforms and sampled lift positions let this audit check a wait-and-ride route
  // at conservative sight-line sizes; it does not claim a complete human combat run.
  const nodes = [...fixed];
  for (const platform of moving) {
    for (const time of [-1, 0, 1]) {
      nodes.push({
        ...platform,
        x: (platform.baseX ?? platform.x) + (platform.moveAxis === 'x' ? time * (platform.range ?? 0) : 0),
        y: (platform.baseY ?? platform.y) + (platform.moveAxis === 'y' ? time * platform.rangeY : 0),
        lift: platform
      });
    }
  }
  const enter = nodes.find(p => p.ground && p.x === 0);
  const finish = nodes.find(p => p.ground && p.x <= exit.x && p.x + p.w >= exit.x + exit.w && p.y === exit.y + exit.h);
  const visited = new Set([enter]);
  const queue = [enter];
  while (queue.length) {
    const node = queue.shift();
    for (const next of nodes) {
      if (visited.has(next)) continue;
      const gap = Math.max(0, node.x - (next.x + next.w), next.x - (node.x + node.w));
      const rise = node.y - next.y;
      if (!(node.lift && node.lift === next.lift) && (gap > 43 || rise > 57 || rise < -175)) continue;
      visited.add(next);
      queue.push(next);
    }
  }
  expect(visited.has(finish)).toBe(true);
  for (const cp of route.checkpoints) {
    expect([...visited].some(p => p.x <= cp.x && p.x + p.w >= cp.x && p.y === cp.y), cp.label).toBe(true);
  }
  const waiting = fixed.find(p => p.role === 'level7-lift-wait');
  const lift = moving.find(p => p.moveAxis === 'y' && Math.abs(p.x - 8380) < 3);
  expect(lift).toBeTruthy();
  expect(waiting.y - ((lift.baseY ?? 10) - lift.rangeY)).toBeLessThanOrEqual(72);
  expect(lift.x - (waiting.x + waiting.w)).toBeLessThan(5);
  for (const h of hazards) {
    expect(fixed.some(p => p.y === h.y + h.h && p.x <= h.x && p.x + p.w >= h.x + h.w)).toBe(true);
  }
});

test('cloud archive can be reached by ordinary jumps, opened by touch, and exited downhill', async ({ browser }) => {
  const context = await browser.newContext({ hasTouch: true, isMobile: true, viewport: { width: 915, height: 412 } });
  const page = await context.newPage();
  try {
    await bootLevel7(page);
    const landing = await page.evaluate(() => {
      const api = window.__NULLROOM_TEST__;
      api.setPlayer({ x: 853, y: -36, vx: 0, vy: 0, on: true, inv: 999 });
      const hop = (walk, total = 45) => {
        api.autoInput({ jump: true, right: walk > 0 });
        if (walk > 0) api.autoStep(walk);
        api.autoInput({ right: false });
        api.autoStep(total - walk);
        api.autoInput({ jump: false });
        return api.getFullState().player;
      };
      const first = hop(0);
      const second = hop(31);
      const third = hop(33);
      const fourth = hop(36);
      api.autoInput({ right: true });
      api.autoStep(10);
      api.autoInput({ right: false });
      api.autoStep(1);
      return { surfaces: [first, second, third, fourth].map(p => p.y + p.h), near: api.getFullState().activeInteractableId };
    });
    expect(landing.surfaces).toEqual([-65, -112, -160, -218]);
    expect(landing.near).toBe('level7_secret_0');
    await page.locator('#interact').tap();
    await page.evaluate(() => window.__NULLROOM_TEST__.autoStep(1));
    expect(await page.evaluate(() => window.__NULLROOM_TEST__.getFullState().level7SecretFound)).toEqual([true, false]);
    const returnSurface = await page.evaluate(() => {
      const api = window.__NULLROOM_TEST__;
      api.autoInput({ right: true });
      api.autoStep(99);
      api.autoInput({ right: false });
      api.autoStep(22);
      return api.getFullState().player;
    });
    expect(returnSurface.x).toBeGreaterThan(1175);
    expect(returnSurface.x).toBeLessThan(1202);
    expect(returnSurface.y + returnSurface.h).toBe(-155);
  } finally {
    await context.close();
  }
});

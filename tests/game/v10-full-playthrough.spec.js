const { test, expect } = require('@playwright/test');

test('V10 traversal: reach the fixed top exit physically, but keep it locked until Boss victory', async ({ page }) => {
  test.setTimeout(120_000);
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));

  await page.goto('http://127.0.0.1:4173/DARK_RUINS_LEVEL6_V10_PLAYABLE_TEST.html?autotest=1');

  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.startV10Level6();
    api.setPlayer({ hp: 999, max: 999, inv: 9999 });
    // This run checks traversal geometry and the scripted lift, not combat.
    for (let i = 0; i < 3; i++) { try { api.setEnemy(i, { alive: false }); } catch (_) {} }
    // Let the normal collision solver register the spawn point on platform 0.
    api.autoStep(1);

    const log = [];
    const fail = (stage, detail) => ({ ok: false, stage, detail, log, state: api.getFullState() });

    function choosePlan(from, to, state) {
      if (from === 78 && to === 47) return { x: 685, direction: 'right' };
      const a = state.platforms[from];
      const b = state.platforms[to];
      const left = Math.max(a.x, b.x);
      const right = Math.min(a.x + a.w, b.x + b.w);
      const overlap = right - left;
      const centerA = a.x + a.w / 2;
      const centerB = b.x + b.w / 2;
      let x;
      if (overlap >= 10) {
        x = Math.max(a.x, Math.min(a.x + a.w - 10, (left + right) / 2 - 5));
      } else {
        x = centerB > centerA ? a.x + a.w - 10 : a.x;
      }
      // Start to the right of the golden spring, then jump left to platform 7.
      // Crossing the spring while walking to the launch point would lift the player mid-setup.
      if (from === 6 && to === 7) return { x: 950, direction: 'left' };
      if (from === 30 && to === 31) return { x: state.platforms[from].x + 2, direction: 'left' };
      // Optional gallery/connector shelves sit over the Z-shaped main route.
      // Keep each main-floor hop in a clear vertical lane: the first landing
      // at x=1000 avoids platform 90; x=1005 clears 94/95/96/103 on later floors.
      if (from === 80 && to === 84) {
        x = 1000;
        return { x, direction: null };
      }
      if (from >= 84 && from <= 87 && to === from + 1) {
        x = 1005;
        return { x, direction: null };
      }
      const delta = centerB - (x + 5);
      return { x, direction: Math.abs(delta) < 12 ? null : (delta > 0 ? 'right' : 'left') };
    }

    function moveToLaunchPoint(from, baseX, maxFrames = 500) {
      const initial = api.getFullState();
      if (!initial.player.on || initial.player.standingPlatformIndex !== from) {
        return { ok: false, reason: 'not_on_source_platform', player: initial.player };
      }
      const platformStartX = initial.platforms[from].x;
      const relativeOffset = baseX - platformStartX;

      for (let frame = 0; frame < maxFrames; frame++) {
        const state = api.getFullState();
        if (!state.player.on || state.player.standingPlatformIndex !== from) {
          api.autoRelease();
          return { ok: false, reason: 'walked_off_source_platform', frame, player: state.player };
        }
        const targetX = state.platforms[from].x + relativeOffset;
        const difference = targetX - state.player.x;
        if (Math.abs(difference) <= 1.6) {
          api.autoRelease();
          return { ok: true, frame, x: state.player.x };
        }
        const direction = difference > 0 ? 'right' : 'left';
        api.autoInput({ left: direction === 'left', right: direction === 'right' });
        api.autoStep(1);
      }
      const state = api.getFullState();
      api.autoRelease();
      return { ok: false, reason: 'could_not_reach_launch_point', player: state.player };
    }

    function jumpToPlatform(from, to, maxAirFrames = 85) {
      let state = api.getFullState();
      if (!state.player.on || state.player.standingPlatformIndex !== from) {
        return { ok: false, reason: 'not_on_source_platform', landing: state.player.standingPlatformIndex, player: state.player };
      }
      // Wait until the moving source shelf reaches the left launch window, matching the live traversal route.
      if (from === 30 && to === 31) {
        let waitFrame = 0;
        while (waitFrame < 180) {
          state = api.getFullState();
          if (state.platforms[from].x <= 835) break;
          if (!state.player.on || state.player.standingPlatformIndex !== from) return { ok: false, reason: 'left_launch_wait_lost_source_platform', waitFrame, player: state.player };
          api.autoInput({ left: false, right: false, jump: false });
          api.autoStep(1);
          waitFrame++;
        }
        state = api.getFullState();
        if (state.platforms[from].x > 835) return { ok: false, reason: 'moving_platform_missed_left_launch_window', player: state.player, sourcePlatform: state.platforms[from] };
      }
      const plan = choosePlan(from, to, state);
      const moved = moveToLaunchPoint(from, plan.x);
      if (!moved.ok) return { ok: false, reason: 'launch_position', moved, player: api.getFullState().player };

      const movement = plan.direction ? { [plan.direction]: true } : {};
      api.autoInput({ ...movement, jump: true });
      api.autoStep(18);
      api.autoInput({ ...movement, jump: false });

      for (let frame = 1; frame <= maxAirFrames; frame++) {
        api.autoStep(1);
        state = api.getFullState();
        if (state.player.on) {
          const landing = state.player.standingPlatformIndex;
          api.autoRelease();
          return {
            ok: landing === to,
            landing,
            frame: frame + 18,
            x: state.player.x,
            y: state.player.y,
            from,
            to,
            direction: plan.direction
          };
        }
      }
      state = api.getFullState();
      api.autoRelease();
      return { ok: false, reason: 'no_landing', from, to, player: state.player };
    }

    function walkUntilPlatform(from, to, direction, maxFrames = 120) {
      for (let frame = 1; frame <= maxFrames; frame++) {
        api.autoInput({ left: direction === 'left', right: direction === 'right' });
        api.autoStep(1);
        const state = api.getFullState();
        if (state.player.on && state.player.standingPlatformIndex === to) {
          api.autoRelease();
          return { ok: true, frame, x: state.player.x, from, to };
        }
        if (state.player.dead) {
          api.autoRelease();
          return { ok: false, reason: 'player_died', frame, player: state.player };
        }
      }
      const state = api.getFullState();
      api.autoRelease();
      return { ok: false, reason: 'walk_timeout', from, to, direction, player: state.player };
    }

    // Foot to H1300 heart plaza: ordinary physical jumps, no teleport after spawn.
    for (let i = 0; i < 27; i++) {
      const result = jumpToPlatform(i, i + 1);
      log.push({ stage: 'giant-ascent', from: i, to: i + 1, ok: result.ok, landing: result.landing });
      if (!result.ok) return fail('giant-ascent', result);
    }

    // Trigger the V10 story lift by walking to the marked H1300 awakening point.
    let liftTriggered = false;
    for (let frame = 1; frame <= 160; frame++) {
      api.autoInput({ right: true });
      api.autoStep(1);
      const state = api.getFullState();
      if (state.liftTriggered) { liftTriggered = true; break; }
      if (!state.player.on || state.player.standingPlatformIndex !== 27) {
        api.autoRelease();
        return fail('awakening-approach', { frame, player: state.player });
      }
    }
    api.autoRelease();
    if (!liftTriggered) return fail('awakening-approach', { reason: 'H1300 event marker was not reached' });
    api.autoStep(100);
    let state = api.getFullState();
    log.push({ stage: 'awakening-lift', ok: state.player.on && state.player.standingPlatformIndex === 28, platform: state.player.standingPlatformIndex });
    if (!state.player.on || state.player.standingPlatformIndex !== 28) return fail('awakening-lift', state.player);

    // After the lift: shoulder/neck route, using the ear-return connector to
    // rejoin the face route where the main platform sequence is intercepted.
    for (let i = 28; i <= 38; i++) {
      const result = jumpToPlatform(i, i + 1);
      log.push({ stage: 'shoulder-neck', from: i, to: i + 1, ok: result.ok, landing: result.landing });
      if (!result.ok) return fail('shoulder-neck', result);
    }
    for (const [from, to] of [[39, 41], [41, 75]]) {
      const result = jumpToPlatform(from, to);
      log.push({ stage: 'ear-return-link', from, to, ok: result.ok, landing: result.landing });
      if (!result.ok) return fail('ear-return-link', result);
    }

    const earWalk = walkUntilPlatform(75, 42, 'left', 80);
    log.push({ stage: 'ear-return-walk', ...earWalk });
    if (!earWalk.ok) return fail('ear-return-walk', earWalk);

    for (const [from, to] of [[42, 43], [43, 44], [44, 78], [78, 47]]) {
      const result = jumpToPlatform(from, to);
      log.push({ stage: 'face-crown-boss-arena', from, to, ok: result.ok, landing: result.landing });
      if (!result.ok) return fail('face-crown-boss-arena', result);
    }

    // Cross the same-height continuous threshold from the forehead arena into
    // the open west doorway of the watchtower.
    const entry = walkUntilPlatform(47, 80, 'right', 220);
    log.push({ stage: 'tower-entry', ...entry });
    if (!entry.ok) return fail('tower-entry', entry);

    // Move into the clear overlap lane inside the tower and physically jump
    // all five floors; no teleporting between floors.
    const towerPosition = moveToLaunchPoint(80, 1000, 80);
    if (!towerPosition.ok) return fail('tower-position', towerPosition);
    for (const [from, to] of [[80, 84], [84, 85], [85, 86], [86, 87], [87, 88]]) {
      const result = jumpToPlatform(from, to);
      log.push({ stage: 'tower-climb', from, to, ok: result.ok, landing: result.landing });
      if (!result.ok) return fail('tower-climb', result);
    }

    // Walk to the fixed east-side arch and activate the real exit interaction.
    const topWalk = moveToLaunchPoint(88, 1040, 80);
    if (!topWalk.ok) return fail('top-exit-approach', topWalk);
    // Reaching the door without defeating Iron Oath must never complete the level.
    api.autoInput({ interact: true });
    api.autoStep(1);
    api.autoRelease();
    state = api.getFullState();
    const opened = api.activateExit();
    state = api.getFullState();
    return {
      ok: state.state === 'play' && !state.nearExit && !opened && !api.canUseExitForTest(),
      stage: 'exit-locked-before-boss-victory',
      state: state.state,
      exit: state.exit,
      player: state.player,
      nearExit: state.nearExit,
      log
    };
  });

  expect(errors, 'the V10 runtime must not throw JavaScript errors').toEqual([]);
  expect(result.ok, JSON.stringify(result, null, 2)).toBe(true);
});

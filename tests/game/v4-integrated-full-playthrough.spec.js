const { test, expect } = require('@playwright/test');

test('正式 V4 整合版第六关：从巨像脚下真实跳跃，经心核升空与耳侧回程路线进入守望塔，抵达固定出口', async ({ page }) => {
  test.setTimeout(120_000);
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));

  await page.goto('http://127.0.0.1:4173/dark_ruins_v4.html?autotest=1');

  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setLevel(6);
    api.startV10Level6();
    api.setPlayer({ hp: 999, max: 999, inv: 9999 });
    // This run checks traversal geometry and the scripted lift, not ordinary combat.
    // Do not disable enemies by a hard-coded count: Iron Oath is appended as
    // the third enemy (index 2) after the two map enemies are loaded.
    // Resolve the current enemy list by semantic type so the boss remains alive.
    const initialEnemies = api.getFullState().enemies;
    initialEnemies.forEach((enemy, index) => {
      if (enemy.type !== 'ironOath') api.setEnemy(index, { alive: false });
    });
    const bossAtSpawn = api.getBossState();
    if (!bossAtSpawn || !bossAtSpawn.alive || bossAtSpawn.hp !== bossAtSpawn.maxHp) {
      throw new Error('Iron Oath must spawn alive at full HP before traversal begins');
    }
    // Let the normal collision solver register the spawn point on platform 0.
    api.autoStep(1);

    const log = [];
    const fail = (stage, detail) => ({ ok: false, stage, detail, log, state: api.getFullState() });

    function choosePlan(from, to, state) {
      if (from === 78 && to === 47) return { x: 665, direction: 'right' };
      const a = state.platforms[from];
      const b = state.platforms[to];
      // The centered doorway jump lane is intercepted by the connector step
      // at x=978..996, y=-2328. Land on the clear east side of the first
      // interior floor instead; x=1005 is still within its x=946..1028 span.
      if (a.role === 'tower-floor' && b.role === 'tower-floor' &&
          a.y - b.y >= 30 && a.y - b.y <= 50) {
        // For narrow interior floors, launch from the shared horizontal span.
        // This keeps the player over the next main floor and clear of the
        // 18px connector steps that sit beside/above the Z-shaped route.
        if (a.w < 120 && b.w < 120) {
          const overlapLeft = Math.max(a.x, b.x);
          const overlapRight = Math.min(a.x + a.w, b.x + b.w);
          return { x: Math.round((overlapLeft + overlapRight) / 2), direction: null };
        }
        // The wide doorway has a connector step near its center; use the
        // east-side lane for the first interior landing.
        return { x: Math.round(b.x + b.w * 0.72), direction: null };
      }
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
      // Land on the west side of platform 6, outside the golden spring's
      // activation radius. This preserves a real platform-6 foothold for the
      // following leftward jump instead of treating the automatic lift as a landing.
      if (from === 5 && to === 6) return { x: 805, direction: 'right' };
      // Launch from the west side so setup never walks across the spring marker.
      if (from === 6 && to === 7) return { x: 860, direction: 'left' };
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

    function jumpToPlatform(from, to, maxAirFrames = 85, jumpHoldFrames = 18) {
      let state = api.getFullState();
      const initialSpringLaunchCount = state.springLaunchCount || 0;
      const sourcePlatformAtLaunch = { ...state.platforms[from] };
      const targetPlatformAtLaunch = { ...state.platforms[to] };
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
      api.autoStep(jumpHoldFrames);
      api.autoInput({ ...movement, jump: false });

      for (let frame = 1; frame <= maxAirFrames; frame++) {
        api.autoStep(1);
        state = api.getFullState();
        // Platform 6 contains the golden spring. Landing activates its 140-frame lift
        // in the same physics update, so the player is airborne before this loop can
        // observe player.on. Treat the named spring activation as proof of platform 6 contact.
        if (from === 5 && to === 6 && (state.springLaunchCount || 0) > initialSpringLaunchCount && state.springLiftTimer > 0) {
          api.autoRelease();
          return { ok: true, landing: 6, springActivated: true, springLiftTimer: state.springLiftTimer, frame: frame + jumpHoldFrames, x: state.player.x, y: state.player.y, from, to, direction: plan.direction };
        }
        if (state.player.on) {
          const landing = state.player.standingPlatformIndex;
          api.autoRelease();
          return {
            ok: landing === to,
            landing,
            frame: frame + jumpHoldFrames,
            x: state.player.x,
            y: state.player.y,
            from,
            to,
            direction: plan.direction,
            plan,
            launch: moved,
            sourcePlatform: sourcePlatformAtLaunch,
            targetPlatform: targetPlatformAtLaunch,
            landingPlatform: state.platforms[landing]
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
    // The story lift lasts 140 physics frames. Wait for the real lift
    // completion instead of sampling its in-flight position after only 100.
    let liftFrames = 0;
    let state = api.getFullState();
    while (state.liftActive && liftFrames < 180) {
      api.autoStep(1);
      liftFrames++;
      state = api.getFullState();
    }
    const liftLandingOk = !state.liftActive && state.player.on && state.player.standingPlatformIndex === 28;
    log.push({
      stage: 'awakening-lift',
      ok: liftLandingOk,
      platform: state.player.standingPlatformIndex,
      liftFrames,
      liftActive: state.liftActive,
      playerY: state.player.y,
      playerBottom: state.player.y + state.player.h,
      landingPlatform: state.platformGeometry?.find(p => p.role === 'heart-core-lift-landing') || null
    });
    if (!liftLandingOk) return fail('awakening-lift', { player: state.player, liftActive: state.liftActive, liftFrames });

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

    // Entering the forehead arena deliberately starts the six-line boss
    // pre-fight dialogue. Movement is locked until the player advances it.
    // Complete the real dialogue and let the 120-frame boss entrance finish
    // before attempting to walk through the tower doorway.
    // The landing collision is resolved at the end of jumpToPlatform's final
    // physics frame. Advance one more real update so the arena-entry trigger
    // can observe the stable boss-arena-floor landing before reading dialogue.
    api.autoStep(1);
    state = api.getFullState();
    log.push({
      stage: 'boss-arena-entry-trigger',
      ok: state.state === 'dialogue' && state.bossIntroPlayed && state.bossArenaLocked,
      state: state.state,
      bossIntroPlayed: state.bossIntroPlayed,
      bossArenaLocked: state.bossArenaLocked,
      player: { x: state.player.x, y: state.player.y, on: state.player.on, standingPlatformIndex: state.player.standingPlatformIndex, standingPlatformRole: state.player.standingPlatformRole }
    });
    if (state.state !== 'dialogue' || !state.bossIntroPlayed || !state.bossArenaLocked) {
      return fail('boss-arena-entry-trigger', { state: state.state, bossIntroPlayed: state.bossIntroPlayed, bossArenaLocked: state.bossArenaLocked, player: state.player });
    }
    let bossDialogueSteps = 0;
    while (state.state === 'dialogue' && bossDialogueSteps < 8) {
      if (!api.autoContinue()) break;
      bossDialogueSteps++;
      state = api.getFullState();
    }
    if (state.state === 'boss_intro') {
      api.autoStep(120);
      state = api.getFullState();
    }
    log.push({
      stage: 'boss-intro-dialogue',
      ok: state.state === 'play' && state.bossIntroPlayed,
      dialogueSteps: bossDialogueSteps,
      state: state.state,
      bossIntroPlayed: state.bossIntroPlayed,
      player: { x: state.player.x, y: state.player.y, on: state.player.on, standingPlatformIndex: state.player.standingPlatformIndex }
    });
    if (state.state !== 'play' || !state.bossIntroPlayed) {
      return fail('boss-intro-dialogue', { dialogueSteps: bossDialogueSteps, state: state.state, bossIntroTimer: state.bossIntroTimer });
    }

    // The arena is intentionally sealed by two solid boss-lock walls after
    // the intro. Defeat Iron Oath through the game's real damage/death path
    // before attempting to enter the watchtower; do not bypass the collision.
    const bossBeforeDefeat = api.getBossState();
    if (!bossBeforeDefeat || !bossBeforeDefeat.alive) {
      return fail('boss-defeat-setup', { reason: 'Iron Oath was not alive after the intro', boss: bossBeforeDefeat });
    }
    const bossDefeated = api.triggerBossReward();
    api.autoStep(1);
    state = api.getFullState();
    const bossDeathTransitionOk = bossDefeated && !state.bossArenaLocked &&
      state.bossLockWallCount === 0 && state.state === 'boss_aftermath';
    log.push({
      stage: 'boss-defeat-unlocks-arena',
      ok: bossDeathTransitionOk,
      bossDefeated,
      bossArenaLocked: state.bossArenaLocked,
      bossLockWallCount: state.bossLockWallCount,
      state: state.state
    });
    if (!bossDeathTransitionOk) {
      return fail('boss-defeat-unlocks-arena', { bossDefeated, boss: api.getBossState(), state: state.state, bossArenaLocked: state.bossArenaLocked, bossLockWallCount: state.bossLockWallCount });
    }

    // Complete the actual aftermath timer, reward dialogue, and second-magic
    // selection before continuing the physical route into the tower.
    api.autoStep(96);
    state = api.getFullState();
    let rewardDialogueSteps = 0;
    while (state.state === 'dialogue' && rewardDialogueSteps < 5) {
      if (!api.autoContinue()) break;
      rewardDialogueSteps++;
      state = api.getFullState();
    }
    if (state.state === 'magic_select') {
      api.grantSkill('fireball');
      state = api.getFullState();
    }
    const rewardFlowOk = state.state === 'play';
    log.push({
      stage: 'boss-reward-dialogue',
      ok: rewardFlowOk,
      dialogueSteps: rewardDialogueSteps,
      state: state.state
    });
    if (!rewardFlowOk) {
      return fail('boss-reward-dialogue', { dialogueSteps: rewardDialogueSteps, state: state.state });
    }

    // Cross the now-unlocked same-height threshold into the watchtower.
    // Arena cleanup removes temporary collision platforms, so fixed numeric
    // platform indexes from the pre-dialogue map are no longer stable. Resolve
    // the actual first tower floor by its semantic role and world position.
    state = api.getFullState();
    const towerFloors = state.platforms
      .map((platform, index) => ({ platform, index }))
      .filter(item => item.platform.role === 'tower-floor')
      .sort((a, b) => b.platform.y - a.platform.y);
    const towerEntry = towerFloors[0] || null;
    const towerEntryIndex = towerEntry ? towerEntry.index : -1;
    const towerInteriorFloors = towerFloors
      .filter(item => towerEntry && item.platform.y < towerEntry.platform.y - 20)
      .sort((a, b) => b.platform.y - a.platform.y);
    if (towerFloors.length < 6 || towerEntryIndex < 0 || towerInteriorFloors.length !== 5) {
      return fail('tower-entry-target', {
        reason: 'tower entry or five interior floors missing after arena transition',
        platformCount: state.platforms.length,
        towerFloorCount: towerFloors.length,
        towerInteriorFloorCount: towerInteriorFloors.length,
        towerFloorGeometry: towerFloors.map(item => item.platform)
      });
    }
    const entry = walkUntilPlatform(state.player.standingPlatformIndex, towerEntryIndex, 'right', 220);
    log.push({ stage: 'tower-entry', targetPlatformIndex: towerEntryIndex, targetPlatform: state.platforms[towerEntryIndex], bossArenaLocked: state.bossArenaLocked, boss: state.boss, ...entry });
    if (!entry.ok) return fail('tower-entry', entry);

    // The wide tower threshold at y=-2260 is the doorway/entry floor, not
    // the first interior landing. Physically jump from that threshold onto
    // the first raised floor before positioning for the five-floor climb.
    const firstInteriorIndex = towerInteriorFloors[0].index;
    // The first floor is only 38px above the doorway, while the next floor is
    // another 38px higher. A full 18-frame jump reaches the upper floor and
    // correctly lands there first, so use a controlled 10-frame hop for this
    // single transition; keep the normal collision/landing assertion intact.
    const enterInterior = jumpToPlatform(towerEntryIndex, firstInteriorIndex, 85, 10);
    log.push({ stage: 'tower-interior-entry', from: towerEntryIndex, to: firstInteriorIndex, ok: enterInterior.ok, landing: enterInterior.landing, player: api.getFullState().player });
    if (!enterInterior.ok) return fail('tower-interior-entry', enterInterior);

    // Resolve all five interior floors by their runtime indices. Do not rely
    // on fixed indices: the restored doorway platform is appended after combat.
    const towerPosition = moveToLaunchPoint(firstInteriorIndex, 1000, 80);
    if (!towerPosition.ok) return fail('tower-position', towerPosition);
    for (let i = 0; i < towerInteriorFloors.length - 1; i++) {
      const from = towerInteriorFloors[i].index;
      const to = towerInteriorFloors[i + 1].index;
      // Adjacent tower floors are only 38px apart; use the same controlled
      // short-hop profile as the doorway entry instead of the default full jump.
      const result = jumpToPlatform(from, to, 85, 10);
      log.push({ stage: 'tower-climb', from, to, ok: result.ok, landing: result.landing });
      if (!result.ok) return fail('tower-climb', result);
    }

    // Walk to the fixed east-side arch and activate the real exit interaction.
    const topFloorIndex = towerInteriorFloors[towerInteriorFloors.length - 1].index;
    const topWalk = moveToLaunchPoint(topFloorIndex, 1040, 80);
    if (!topWalk.ok) return fail('top-exit-approach', topWalk);
    api.autoInput({ interact: true });
    api.autoStep(1);
    api.autoRelease();
    state = api.getFullState();
    if (state.state !== 'gateText') return fail('exit-interaction', state);
    api.autoContinue();
    state = api.getFullState();
    return { ok: state.state === 'won', stage: 'complete', state: state.state, exit: state.exit, player: state.player, log };
  });

  expect(errors, 'the V10 runtime must not throw JavaScript errors').toEqual([]);
  expect(result.ok, JSON.stringify(result, null, 2)).toBe(true);
});

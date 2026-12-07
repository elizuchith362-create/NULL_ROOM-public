const { test, expect } = require('@playwright/test');

test('V10 level 6 traps are mounted to platforms and projectiles have bounded travel', async ({ page }) => {
  await page.goto('http://127.0.0.1:4173/DARK_RUINS_LEVEL6_V10_PLAYABLE_TEST.html?autotest=1');
  const geometry = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.startV10Level6();
    const state = api.getFullState();
    return { platforms: state.platforms, hazards: state.hazards, arrowTraps: state.arrowTraps };
  });

  const unsupportedHazards = geometry.hazards.filter(h =>
    !geometry.platforms.some(p =>
      Math.abs((h.y + 8) - p.y) <= 1 &&
      Math.min(h.x + h.w, p.x + p.w) - Math.max(h.x, p.x) >= Math.min(10, h.w * 0.5)
    )
  );
  expect(unsupportedHazards, 'every spike strip must sit on a real platform surface').toEqual([]);

  const unsupportedArrowTraps = geometry.arrowTraps.filter(t =>
    !geometry.platforms.some(p =>
      Math.abs((t.y + 8) - p.y) <= 1 &&
      Math.min(t.x + 6, p.x + p.w) - Math.max(t.x - 6, p.x) >= 8
    )
  );
  expect(unsupportedArrowTraps, 'every arrow launcher must be mounted beside a platform').toEqual([]);
  expect(geometry.arrowTraps.every(t => Number.isFinite(t.range) && t.range >= 140), 'every arrow must have a finite travel limit (the horizontal launcher is intentionally 145px)').toBe(true);
});

test('V10 downward slash bounces from spikes and grants one 1.5 short jump', async ({ page }) => {
  await page.goto('http://127.0.0.1:4173/DARK_RUINS_LEVEL6_V10_PLAYABLE_TEST.html?autotest=1');
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.startV10Level6();
    const spike = api.getFullState().hazards[0];
    api.setPlayer({
      x: spike.x + 5,
      y: spike.y - 16,
      vy: 2,
      on: false,
      standingPlatform: null,
      jumpsRemaining: 0,
      inv: 0,
      hp: 5,
      downSlashTimer: 0,
      spikeBounceJumpAvailable: false
    });
    api.input('downSlash', true);
    api.step(1);
    const bouncedState = api.getFullState();
    const bounced = bouncedState.player;
    api.input('downSlash', false);
    api.input('jump', true);
    api.step(1);
    const afterShortJump = api.getFullState().player;
    return { bounced, afterShortJump, bouncedInput: bouncedState.input, bouncedState: bouncedState.state };
  });

  expect(result.bounced.hp, JSON.stringify({ bounced: result.bounced, input: result.bouncedInput, state: result.bouncedState })).toBe(5);
  expect(result.bounced.vy, 'down-slashing into spikes must launch the player upward').toBeLessThan(0);
  expect(result.bounced.spikeBounceJumpAvailable).toBe(true);
  expect(result.bounced.downSlashTimer).toBe(0);
  expect(result.afterShortJump.spikeBounceJumpAvailable, 'the follow-up jump can only be used once').toBe(false);
  expect(result.afterShortJump.vy, 'the follow-up jump must use the fixed short-jump impulse').toBeGreaterThan(-1.3);
  expect(result.afterShortJump.vy).toBeLessThan(-1.0);
});

test('LIVE V10 clear: normal HP, active enemies, physical traversal, defeat Iron Oath, and reach the fixed exit', async ({ page }) => {
  test.setTimeout(180_000);
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));

  await page.goto('http://127.0.0.1:4173/DARK_RUINS_LEVEL6_V10_PLAYABLE_TEST.html?autotest=1');

  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.startV10Level6();
    // Add the legitimate shield with the game's own test API; fireball remains primary.
    if (!api.grantSkill('shield') || api.getFullState().magicType !== 'shield') {
      throw new Error('Live-clear setup could not grant and activate shield');
    }
    // No HP boost, invulnerability, enemy disabling, or platform teleporting.
    // Let the normal collision solver register the spawn point on platform 0.
    api.autoStep(1);

    const log = [];
    let skillCooldown = 0, shieldCooldown = 0;
    function combatStep(input = {}, frames = 1) {
      for (let n = 0; n < frames; n++) {
        let full = api.getFullState();
        const p = full.player;
        const candidates = full.enemies.filter(e => e.alive && Math.abs(e.y - p.y) < 90);
        const target = candidates.sort((a,b) => Math.abs(a.x - p.x) - Math.abs(b.x - p.x))[0];
        const dx = target ? (target.x + target.w/2) - (p.x + p.w/2) : Infinity;
        const dy = target ? Math.abs((target.y + target.h/2) - (p.y + p.h/2)) : Infinity;
        const attack = !!target && Math.abs(dx) < (target.type === 'stormflyer' ? 85 : 40) && dy < 80;
        const boss = target && target.type === 'ironOath' ? api.getBossState() : null;
        const exposed = boss && ['dash','stagger','bloodrage_windup'].includes(boss.state);
        const arrowThreat = full.arrows.find(a => Math.abs(a.x - (p.x+p.w/2)) < 45 && Math.abs(a.y - (p.y+8)) < 60);
        const enemyThreat = target && Math.abs(dx) < 28 && dy < 40;
        const bossNeedsBlock = !!boss && ['hammer_windup', 'hammer_slam', 'shield_windup', 'shield_bash'].includes(boss.state);
        const shouldUseShield = !!arrowThreat || (!!enemyThreat && (!boss || bossNeedsBlock));
        if (shouldUseShield && full.magicType !== 'shield' && !full.shieldActive) {
          api.selectMagic('shield');
          full = api.getFullState();
        } else if (!shouldUseShield && !!boss && exposed && !boss.redAppearance &&
                   full.magicType !== 'fireball' && !full.shieldActive) {
          api.selectMagic('fireball');
          full = api.getFullState();
        }
        const shieldTap = full.magicType === 'shield' &&
          (!!arrowThreat || (!!enemyThreat && (!boss || bossNeedsBlock))) && shieldCooldown <= 0;
        const fireballTap = !!boss && exposed && !boss.redAppearance &&
          Math.abs(dx) < 130 && dy < 65 && full.magicType === 'fireball' &&
          full.magicUses > 0 && skillCooldown <= 0;
        const skill = shieldTap || fireballTap;
        let faceInput = {};
        if (arrowThreat && shieldTap) {
          faceInput = arrowThreat.vx > 0 ? { left: true } : (arrowThreat.vx < 0 ? { right: true } : (arrowThreat.x >= p.x+p.w/2-2 ? { right: true } : { left: true }));
        } else if (enemyThreat && shieldTap) {
          faceInput = dx < 0 ? { left: true } : { right: true };
        } else if ((attack || fireballTap) && p.on && !input.left && !input.right && p.face !== (dx < 0 ? -1 : 1)) {
          faceInput = dx < 0 ? { left: true } : { right: true };
        }
        // autoInput only changes supplied keys; explicitly release stale directions/jump each frame.
        api.autoInput({ left: false, right: false, down: false, jump: false, ...input, ...faceInput, attack, skill });
        api.autoStep(1);
        if (shieldTap) shieldCooldown = 120; else shieldCooldown = Math.max(0, shieldCooldown - 1);
        if (fireballTap) skillCooldown = 40; else skillCooldown = Math.max(0, skillCooldown - 1);
      }
    }
    const fail = (stage, detail) => ({ ok: false, stage, detail, log, state: api.getFullState() });

    function choosePlan(from, to, state) {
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
      // The H100 crusher's warning/fall cycle overlaps the only low route; bait it from outside its trigger band.
      if (from === 6 && to === 7) return { x: 859, direction: 'left' };
      if (from === 44 && to === 78) return { x: 685, direction: null };
      if (from === 78 && to === 47) {
        // Step onto the boss floor through the reachable west threshold;
        // this approach ledge stays below the arena and cannot be used as high ground.
        return { x: 685, direction: 'right', jumpHoldFrames: 18 };
      }
      if (from === 7 && to === 8) return { x: 800, direction: 'left' };
      if (from === 8 && to === 9) return { x: 790, direction: 'left', jumpHoldFrames: 14, releaseAfterJump: true };
      if (from === 9 && to === 10) return { x: 760, direction: null };
      if (from === 10 && to === 11) return { x: 769, direction: null };
      if (from === 11 && to === 12) return { x: 816, direction: 'left' };
      if (from === 12 && to === 13) return { x: 770, direction: null };
      if (from === 14 && to === 15) return { x: 770, direction: null };
      if (from === 20 && to === 21) return { x: 760, direction: null };
      if (from === 26 && to === 27) return { x: 776, direction: 'right' };
      if (from === 28 && to === 29) return { x: 800, direction: null, jumpHoldFrames: 18 };
      if (from === 29 && to === 30) {
        // Platform 30 oscillates across x=827..863 above the fixed source
        // shelf. Keep the player at x=855 with a vertical jump: the 10px
        // player hitbox overlaps the moving platform throughout its cycle.
        return { x: 855, direction: null, jumpHoldFrames: 18 };
      }
      if (from === 30 && to === 31) {
        // The next hop leaves the moving shelf for the fixed shelf at x=700..808.
        return { x: state.platforms[from].x + 2, direction: 'left', jumpHoldFrames: 18 };
      }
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
        combatStep({ left: direction === 'left', right: direction === 'right' });
      }
      const state = api.getFullState();
      api.autoRelease();
      return { ok: false, reason: 'could_not_reach_launch_point', player: state.player, lastDamageInfo: state.player.lastDamageInfo, nearbyEnemies: state.enemies.filter(e => e.alive && Math.abs(e.y-state.player.y)<100) };
    }

    function jumpToPlatform(from, to, maxAirFrames = 85) {
      let state = api.getFullState();
      if (!state.player.on || state.player.standingPlatformIndex !== from) {
        return { ok: false, reason: 'not_on_source_platform', landing: state.player.standingPlatformIndex, player: state.player };
      }
      // Wait for the moving source shelf to reach its leftward launch window.
      // This keeps the horizontal gap to the fixed platform 30 within a real jump.
      if (from === 30 && to === 31) {
        let waitFrame = 0;
        while (waitFrame < 180) {
          state = api.getFullState();
          if (state.platforms[from].x <= 835) break;
          if (!state.player.on || state.player.standingPlatformIndex !== from) {
            return { ok: false, reason: 'left_launch_wait_lost_source_platform', waitFrame, player: state.player, sourcePlatform: state.platforms[from] };
          }
          combatStep({ left: false, right: false, jump: false });
          waitFrame++;
        }
        state = api.getFullState();
        if (state.platforms[from].x > 835) {
          return { ok: false, reason: 'moving_platform_missed_left_launch_window', waitFrame, player: state.player, sourcePlatform: state.platforms[from] };
        }
      }
      const plan = choosePlan(from, to, state);
      const moved = moveToLaunchPoint(from, plan.x);
      if (!moved.ok) return { ok: false, reason: 'launch_position', moved, player: api.getFullState().player };

      const movement = plan.direction ? { [plan.direction]: true } : {};
      const jumpHoldFrames = plan.jumpHoldFrames || 18;
      combatStep({ ...movement, jump: true }, jumpHoldFrames);
      if (plan.releaseAfterJump) combatStep({ left: false, right: false, jump: false }, 1);
      else combatStep({ ...movement, jump: false }, 1);

      for (let frame = 1; frame <= maxAirFrames; frame++) {
        combatStep(plan.releaseAfterJump ? { left: false, right: false, jump: false } : {});
        state = api.getFullState();
        if (state.player.on) {
          const landing = state.player.standingPlatformIndex;
          api.autoRelease();
          return {
            ok: landing === to,
            landing,
            frame: frame + jumpHoldFrames,
            x: state.player.x,
            y: state.player.y,
            hp: state.player.hp,
            lastDamageInfo: state.player.lastDamageInfo,
            sourcePlatform: state.platforms[from],
            targetPlatform: state.platforms[to],
            aliveEnemies: state.enemies.filter(e=>e.alive).map(e=>({type:e.type,x:e.x,y:e.y,hp:e.hp})),
            nearbyCrushers: state.crushers.filter(c=>Math.abs(c.x-state.player.x)<90),
            arrows: state.arrows.filter(a=>Math.abs(a.x-state.player.x)<90),
            from,
            to,
            direction: plan.direction
          };
        }
      }
      state = api.getFullState();
      api.autoRelease();
      return { ok: false, reason: 'no_landing', from, to, player: state.player, nearbyEnemies: state.enemies.filter(e => e.alive && Math.abs(e.y-state.player.y)<100) };
    }

    function fightStormflyer(maxFrames = 200) {
      let jumpHoldFrames=0;
      for (let frame = 0; frame < maxFrames; frame++) {
        const full = api.getFullState();
        const flyer = full.enemies.find(e => e.type === 'stormflyer' && e.alive);
        if (!flyer) {
          // 击杀后先自然落回肩部平台，再开始下一段平台跳跃；禁止在空中直接接下一跳。
          for (let settleFrame=0; settleFrame<160; settleFrame++) {
            const landed=api.getFullState();
            if (landed.player.hp<=0) return { ok:false,reason:'player_died_after_flyer',frame,settleFrame,player:landed.player,flyer:null };
            if (landed.player.on&&[28,29,30].includes(landed.player.standingPlatformIndex)) {
              return { ok:true,frame,settleFrame,landing:landed.player.standingPlatformIndex,player:landed.player,flyer:null };
            }
            api.autoInput({left:false,right:false,down:false,jump:false,attack:false,skill:false});
            api.autoStep(1);
          }
          const unsettled=api.getFullState();
          return { ok:false,reason:'did_not_land_on_shoulder_shelf',frame,player:unsettled.player,flyer:null };
        }
        if (full.player.hp <= 0) return { ok: false, reason: 'player_died', frame, player: full.player, flyer };
        // 普通刀光只有 7x8；飞行怪在肩部平台上方时，先完整按住跳跃，再落入刀光高度近战。
        const dx=(flyer.x+flyer.w/2)-(full.player.x+full.player.w/2);
        const approach=Math.abs(dx)>12?(dx<0?{left:true}:{right:true}):{};
        const slashTop=full.player.y+4,slashBottom=full.player.y+12;
        const verticalOverlap=flyer.y<slashBottom&&flyer.y+flyer.h>slashTop;
        const flyerAboveSlash=!verticalOverlap&&flyer.y+flyer.h<=slashTop;
        if(full.player.on&&flyerAboveSlash&&jumpHoldFrames===0)jumpHoldFrames=18;
        const jump=jumpHoldFrames>0;
        if(jumpHoldFrames>0)jumpHoldFrames--;
        const targetFace=dx<0?-1:1;
        if(full.player.face!==targetFace)api.setPlayer({face:targetFace});
        combatStep({...approach,jump});
      }
      const full = api.getFullState();
      const flyer = full.enemies.find(e => e.type === 'stormflyer' && e.alive);
      return { ok: !flyer, reason: flyer ? 'flyer_not_defeated' : null, player: full.player, flyer };
    }

    function waitForCrusherIdle(x = 795, maxFrames = 260) {
      for (let frame = 0; frame < maxFrames; frame++) {
        const full = api.getFullState();
        const crusher = full.crushers.find(c => Math.abs(c.x - x) < 2);
        if (crusher && crusher.state === 'idle') return { ok: true, frame, crusher };
        combatStep({ left: false, right: false, jump: false });
      }
      const full = api.getFullState();
      const crusher = full.crushers.find(c => Math.abs(c.x - x) < 2);
      return { ok: !!crusher && crusher.state === 'idle', reason: 'crusher_did_not_reset', crusher, player: full.player };
    }

    function walkUntilPlatform(from, to, direction, maxFrames = 120) {
      for (let frame = 1; frame <= maxFrames; frame++) {
        combatStep({ left: direction === 'left', right: direction === 'right' });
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
      log.push({ stage: 'giant-ascent', from: i, to: i + 1, ...result });
      if (!result.ok) return fail('giant-ascent', result);
      if (i === 8) {
        const reset = waitForCrusherIdle(795);
        log.push({ stage: 'H100-crusher-reset', ...reset });
        if (!reset.ok) return fail('H100-crusher-reset', reset);
      }
    }

    // Trigger the V10 story lift by walking to the marked H1300 awakening point.
    let liftTriggered = false;
    for (let frame = 1; frame <= 160; frame++) {
      // This segment is a clear walk to the lift marker; do not let combat facing
      // or shield-direction logic override the intended rightward movement.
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
    if (!liftTriggered) return fail('awakening-approach', { reason: 'H1300 event marker was not reached', player: api.getFullState().player });
    api.autoStep(100);
    let state = api.getFullState();
    log.push({ stage: 'awakening-lift', ok: state.player.on && state.player.standingPlatformIndex === 28, platform: state.player.standingPlatformIndex });
    if (!state.player.on || state.player.standingPlatformIndex !== 28) return fail('awakening-lift', state.player);

    // After the lift: shoulder/neck route, using the ear-return connector to
    // rejoin the face route where the main platform sequence is intercepted.
    for (let i = 28; i <= 38; i++) {
      if (i === 28) {
        // Fight the flyer from the safe shoulder shelf before jumping into its hover lane.
        const flyerFight = fightStormflyer();
        log.push({ stage: 'stormflyer-fight', ...flyerFight });
        if (!flyerFight.ok) return fail('stormflyer-fight', flyerFight);
        // 击杀后可能自然落在 28、29 或 30 号肩部平台；从真实落点续跑，不重复尝试已越过的平台。
        if ([29,30].includes(flyerFight.landing)) { i=flyerFight.landing-1; continue; }
      }
      const result = jumpToPlatform(i, i + 1);
      log.push({ stage: 'shoulder-neck', from: i, to: i + 1, ...result });
      if (!result.ok) return fail('shoulder-neck', result);
    }
    for (const [from, to] of [[39, 41], [41, 75]]) {
      const result = jumpToPlatform(from, to);
      log.push({ stage: 'ear-return-link', from, to, ok: result.ok, landing: result.landing });
      if (!result.ok) return fail('ear-return-link', result);
    }

    const earWalk = walkUntilPlatform(75, 42, 'left', 100);
    log.push({ stage: 'ear-return-walk', ...earWalk });
    if (!earWalk.ok) return fail('ear-return-walk', earWalk);

    for (const [from, to] of [[42, 43], [43, 44], [44, 78], [78, 47]]) {
      const result = jumpToPlatform(from, to);
      log.push({ stage: 'face-crown-boss-arena', from, to, ...result });
      if (!result.ok) return fail('face-crown-boss-arena', result);
    }

    // Actual Iron Oath fight: keep normal HP and approach from the west side of the arena.
// The Boss starts east of the player; crossing its body collider to x=900 is impossible.
// The west lane also stays clear of the approach spikes (x=650..675).
const bossStartPosition = (() => {
  let frame = 0;
  for (; frame < 90; frame++) {
    const current = api.getFullState();
    if (!current.player.on || ![47, 80].includes(current.player.standingPlatformIndex)) {
      api.autoRelease();
      return { ok: false, reason: 'left_boss_arena_floor', frame, player: current.player };
    }
    const delta = 700 - current.player.x;
    if (Math.abs(delta) <= 1.6) {
      api.autoRelease();
      return { ok: true, frame, x: current.player.x, hp: current.player.hp };
    }
    api.autoInput({ left: delta < 0, right: delta > 0, jump: false, attack: false, skill: false });
    api.autoStep(1);
  }
  const current = api.getFullState();
  api.autoRelease();
  return { ok: false, reason: 'could_not_reach_west_boss_lane', player: current.player, boss: api.getBossState() };
})();
if (!bossStartPosition.ok) return fail('boss-position', bossStartPosition);
// Run the real arena transition: hide ledges, add both lock walls, show the
// pre-fight dialogue, then finish the intro before enabling Boss AI.
if (!api.getFullState().bossIntroPlayed) {
  if (!api.triggerBossArenaForTest()) return fail('boss-arena-lock', { player: api.getFullState().player, boss: api.getBossState() });
  const dialogue = api.finishBossDialogueForTest();
  if (dialogue.state !== 'boss_intro') return fail('boss-pre-fight-dialogue', dialogue);
  api.autoStep(120);
  const arenaState = api.getFullState();
  if (arenaState.state !== 'play' || !arenaState.bossArenaLocked || arenaState.bossLockWallCount !== 2) {
    return fail('boss-arena-start', arenaState);
  }
}
// Keep the originally selected shield for the Boss fight. The combat
    // helper uses its real cooldown to block incoming arrows and close attacks;
    // damage still comes only from ordinary melee during exposed windows.
    api.autoInput({ left: true });
    api.autoStep(1);
    api.autoRelease();
    let bossFrame = 0, jumpUntil = -1, lastBossState = '', lastBossTelegraphState = '', dashJumpCountThisPass = 0, lastDashBounce = -1, dashJumpReleaseFrame = -1;
    const bossTrace = [];
    for (; bossFrame < 9000; bossFrame++) {
      state = api.getFullState();
      const boss = api.getBossState();
      if (!boss || !boss.alive) break;
      if (state.player.dead || state.player.hp <= 0) {
        return fail('boss-fight-player-dead', { boss, player: state.player, bossFrame, bossTrace });
      }
      const playerCenter = state.player.x + state.player.w/2;
      const bossCenter = boss.x + 19;
      const dx = bossCenter - playerCenter;
      const dist = Math.abs(dx);
      // Read Iron Oath's telegraph and jump over grounded-only hammer/shield attacks.
      // The real attack collision checks vertical separation; do not tank the hit
      // or alter Boss damage/health to make the route pass.
      if (['shield_windup', 'hammer_windup'].includes(boss.state) &&
          boss.state !== lastBossTelegraphState &&
          (state.player.on || state.player.jumpsRemaining > 0)) {
        jumpUntil = Math.max(jumpUntil, bossFrame + 26);
      }
      lastBossTelegraphState = boss.state;
      // The arena's vertical arrow lane crosses the retreat path near x=851.
      // Hop over an incoming arrow using the normal jump input; do not tank it.
      const incomingArrow = (state.arrows || []).some(a =>
        Math.abs(a.x - playerCenter) < 45 &&
        Math.abs(a.y - (state.player.y + 8)) < 60);
      let arrowJumpReleaseFrame = -1;
      if (incomingArrow && (state.player.on || state.player.jumpsRemaining > 0)) {
        // If already holding the first jump, insert one release frame so a
        // remaining mid-air jump can be triggered as a fresh press.
        if (!state.player.on && bossFrame < jumpUntil) {
          arrowJumpReleaseFrame = bossFrame;
          jumpUntil = bossFrame;
        } else {
          jumpUntil = Math.max(jumpUntil, bossFrame + 20);
        }
      }
      // Keep melee on the main arena floor, in the narrow x=756..800 lane
      // between the two raised side shelves (platforms 50 and 51). Approaching
      // on either shelf leaves a 28px vertical gap and melee cannot connect.
      const canPunish = boss.state === 'stagger' || boss.state === 'bloodrage_windup';
      const punishX = Math.max(756, Math.min(790, boss.x - 9));
      const desiredX = canPunish ? punishX : 700;
      const delta = desiredX - state.player.x;
      const movement = Math.abs(delta) > 3 ? (delta > 0 ? { right: true } : { left: true }) : {};
      // Iron Oath's extended charge makes multiple passes through the same lane.
      // Dodge each approach, not just once per entire dash: re-arm after the Boss
      // has crossed away (>135px), then jump late when it closes to 52px and the
      // player is grounded. This also works after a landing between return passes.
      if (boss.state === 'dash') {
        // Spend one jump per dash direction leg. Every wall bounce resets the
      // input edge, allowing the second jump to dodge the return pass.
      if (boss.dashBounces !== lastDashBounce) {
        dashJumpReleaseFrame = bossFrame;
        jumpUntil = bossFrame;
        dashJumpCountThisPass = 0;
        lastDashBounce = boss.dashBounces;
      }
      const dodgeThisLeg = dashJumpCountThisPass === 0 && dist < 85;
      if (bossFrame > dashJumpReleaseFrame && dodgeThisLeg &&
          (state.player.on || state.player.jumpsRemaining > 0)) {
        jumpUntil = bossFrame + 20;
        dashJumpCountThisPass++;
      }
      } else {
        dashJumpCountThisPass = 0;
        lastDashBounce = -1;
      }
      const jump = bossFrame !== dashJumpReleaseFrame && bossFrame !== arrowJumpReleaseFrame && bossFrame < jumpUntil;
      combatStep({ ...movement, jump });
      const after = api.getBossState();
      if (after && (after.state !== lastBossState || bossFrame % 60 === 0)) {
        const tracePlayer = api.getFullState();
        bossTrace.push({
          frame: bossFrame, state: after.state, stateTimer: after.stateTimer,
          hp: after.hp, phase: after.phase, rage: after.bloodRageTimer,
          rageUses: after.bloodRageUses, ragePaid: after.bloodRageHpPaid,
          bounces: after.dashBounces, x: after.x,
          playerHp: tracePlayer.player.hp, playerX: tracePlayer.player.x,
          playerY: tracePlayer.player.y, playerOn: tracePlayer.player.on,
          playerFace: tracePlayer.player.face, platform: tracePlayer.player.standingPlatformIndex,
          magicType: tracePlayer.magicType, magicUses: tracePlayer.magicUses,
          crossbowAiming: tracePlayer.crossbowAiming, ropeActive: tracePlayer.ropeActive,
          rollActive: tracePlayer.rollActive, shieldActive: tracePlayer.shieldActive,
          desiredX, moving: movement, dist
        });
        lastBossState = after.state;
      }
    }
    state = api.getFullState();
    const bossEnd = api.getBossState();
    log.push({ stage: 'iron-oath-combat', ok: !!bossEnd && !bossEnd.alive, frames: bossFrame, boss: bossEnd, player: state.player, trace: bossTrace });
    if (!bossEnd || bossEnd.alive) return fail('boss-not-defeated', { boss: bossEnd, player: state.player, bossFrame, bossTrace });
    if (state.player.dead || state.player.hp <= 0) return fail('boss-fight-player-dead', { boss: bossEnd, player: state.player, bossFrame, bossTrace });

    // Complete the real aftermath and mage dialogue, then add the second magic without replacing the first.
    if (api.getFullState().state === 'boss_aftermath') api.autoStep(96);
    for (let line = 0; line < 3 && api.getFullState().state === 'dialogue'; line++) api.autoContinue();
    if (api.getFullState().state === 'magic_select') {
      if (!api.chooseSkill('rope')) return fail('second-magic-selection', api.getMagicInventory());
    }
    if (api.getFullState().state !== 'play') return fail('second-magic-flow-state', api.getFullState());
    const afterReward = api.getMagicInventory();
    if (afterReward.primary !== 'fireball' || !afterReward.owned.includes('shield') || !afterReward.owned.includes('rope')) return fail('second-magic-replaced-primary', afterReward);
    if (!api.chooseSecondaryMagic('rope')) return fail('second-magic-slot-select', api.getMagicInventory());
    log.push({ stage: 'second-magic-reward', primary: api.getMagicInventory().primary, secondary: api.getMagicInventory().secondary, owned: api.getMagicInventory().owned });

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


test('V10 第二次获得魔法后保留第一项，并独立保存各技能次数', async ({ page }) => {
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  await page.goto('http://127.0.0.1:4173/DARK_RUINS_LEVEL6_V10_PLAYABLE_TEST.html?autotest=1');
  const initial = await page.evaluate(() => window.__NULLROOM_TEST__.startV10Level6());
  expect(initial.magicType).toBe('fireball');

  // 消耗第一项魔法的一次使用次数，再选择第二项魔法。
  await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.autoInput({ skill: true });
    api.autoStep(1);
    api.autoRelease();
  });
  const afterCast = await page.evaluate(() => window.__NULLROOM_TEST__.getFullState());
  expect(afterCast.magicUses).toBe(3);

  const opened = await page.evaluate(() => window.__NULLROOM_TEST__.openMagicSelection());
  expect(opened).toBe(true);
  const chosen = await page.evaluate(() => window.__NULLROOM_TEST__.chooseSkill('rope'));
  expect(chosen).toBe(true);

  let inventory = await page.evaluate(() => window.__NULLROOM_TEST__.getMagicInventory());
  expect(inventory.owned).toEqual(['fireball', 'rope']);
  expect(inventory.active).toBe('rope');

  // 切回第一项时，其剩余次数不得被第二项覆盖。
  expect(await page.evaluate(() => window.__NULLROOM_TEST__.selectMagic('fireball'))).toBe(true);
  const restored = await page.evaluate(() => window.__NULLROOM_TEST__.getFullState());
  expect(restored.magicType).toBe('fireball');
  expect(restored.magicUses).toBe(3);
  expect(errors).toEqual([]);
});


test('V10 跑酷三选一与通用魔法完全独立，翅膀使用独立输入', async ({ page }) => {
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  await page.goto('http://127.0.0.1:4173/DARK_RUINS_LEVEL6_V10_PLAYABLE_TEST.html?autotest=1');
  await page.evaluate(() => window.__NULLROOM_TEST__.startV10Level6());

  expect(await page.evaluate(() => window.__NULLROOM_TEST__.openParkourSelection())).toBe(true);
  expect(await page.locator('#magicCardsContainer .magic-card').count()).toBe(3);
  expect(await page.evaluate(() => window.__NULLROOM_TEST__.selectParkour('wings'))).toBe(true);

  let state = await page.evaluate(() => window.__NULLROOM_TEST__.getFullState());
  expect(state.parkourSkill).toBe('wings');
  expect(state.magicType).toBe('fireball');

  // G/独立翅膀触控输入启用飞行，不会切换或消耗通用魔法。
  await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.autoInput({ parkour: true });
    api.autoStep(1);
    api.autoRelease();
  });
  state = await page.evaluate(() => window.__NULLROOM_TEST__.getFullState());
  expect(state.wingsActive).toBe(true);
  expect(state.magicType).toBe('fireball');
  expect(state.magicUses).toBe(4);

  // 翅膀不再属于通用魔法池。
  const rejected = await page.evaluate(() => {
    try { window.__NULLROOM_TEST__.grantSkill('wings'); return false; }
    catch (error) { return /不存在/.test(error.message); }
  });
  expect(rejected).toBe(true);
  expect(errors).toEqual([]);
});


test('移动触控采用主世界设置控制：中心留空十字键或虚拟摇杆', async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 844 });
  await page.goto('http://127.0.0.1:4173/DARK_RUINS_LEVEL6_V10_PLAYABLE_TEST.html?autotest=1');
  await page.evaluate(() => window.__NULLROOM_TEST__.startV10Level6());

  const dpad = await page.evaluate(() => {
    const move = document.querySelector('#move');
    const pos = key => {
      const el = move.querySelector(`[data-key="${key}"]`);
      const style = getComputedStyle(el);
      return { row: style.gridRowStart, col: style.gridColumnStart, radius: style.borderRadius };
    };
    return {
      up: pos('up'), left: pos('left'), right: pos('right'), down: pos('down'),
      centerEmpty: move.querySelectorAll('[data-key]').length === 4,
      hasInGameToggle: !!document.getElementById('moveModeToggle')
    };
  });
  expect(dpad.up.row).toBe('1');
  expect(dpad.up.col).toBe('2');
  expect(dpad.left.row).toBe('2');
  expect(dpad.left.col).toBe('1');
  expect(dpad.right.row).toBe('2');
  expect(dpad.right.col).toBe('3');
  expect(dpad.down.row).toBe('3');
  expect(dpad.down.col).toBe('2');
  expect(dpad.centerEmpty).toBe(true);
  expect(dpad.hasInGameToggle).toBe(false);
  for (const key of ['up', 'left', 'right', 'down']) expect(dpad[key].radius).toBe('7px');

  await page.evaluate(() => window.__NULLROOM_TEST__.setMoveMode('joystick'));
  await expect(page.locator('#moveJoystick')).toBeVisible();
  await expect(page.locator('#move')).toBeHidden();

  const startX = await page.evaluate(() => window.__NULLROOM_TEST__.getFullState().player.x);
  const rect = await page.locator('#moveJoystick').boundingBox();
  const cx = rect.x + rect.width / 2, cy = rect.y + rect.height / 2;
  await page.mouse.move(cx, cy);
  await page.mouse.down();
  await page.mouse.move(cx + rect.width * 0.42, cy, { steps: 4 });
  await page.evaluate(() => window.__NULLROOM_TEST__.autoStep(12));
  const movedX = await page.evaluate(() => window.__NULLROOM_TEST__.getFullState().player.x);
  await page.mouse.up();
  await page.evaluate(() => window.__NULLROOM_TEST__.autoStep(1));
  expect(movedX).toBeGreaterThan(startX + 8);

  await page.evaluate(() => window.__NULLROOM_TEST__.setMoveMode('dpad'));
  await expect(page.locator('#move')).toBeVisible();
  await expect(page.locator('#moveJoystick')).toBeHidden();
});

test('V10 金色火炬弹射点开启后可重复踩踏升空', async ({ page }) => {
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  await page.goto('http://127.0.0.1:4173/DARK_RUINS_LEVEL6_V10_PLAYABLE_TEST.html?autotest=1');
  await page.evaluate(() => window.__NULLROOM_TEST__.startV10Level6());

  await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.placePlayerOnPlatform(6, 890);
    api.autoStep(1);
  });
  let state = await page.evaluate(() => window.__NULLROOM_TEST__.getFullState());
  expect(state.springLaunchCount).toBe(1);
  expect(state.springLiftTimer).toBeGreaterThan(0);

  // 再次等待触发锁结束并返回火炬平台，验证不是一次性机关。
  await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.autoStep(60);
    api.placePlayerOnPlatform(6, 890);
    api.autoStep(1);
  });
  state = await page.evaluate(() => window.__NULLROOM_TEST__.getFullState());
  expect(state.springLaunchCount).toBe(2);
  expect(state.springLiftTimer).toBeGreaterThan(0);
  expect(errors).toEqual([]);
});

test('V10 铁誓登场演出结束后开战，击败后剧情进入第二次通用魔法选择', async ({ page }) => {
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  await page.goto('http://127.0.0.1:4173/DARK_RUINS_LEVEL6_V10_PLAYABLE_TEST.html?autotest=1');
  await page.evaluate(() => window.__NULLROOM_TEST__.startV10Level6());

  expect(await page.evaluate(() => window.__NULLROOM_TEST__.triggerBossIntro())).toBe(true);
  await page.evaluate(() => window.__NULLROOM_TEST__.autoStep(120));
  let state = await page.evaluate(() => window.__NULLROOM_TEST__.getFullState());
  expect(state.state).toBe('play');
  expect(state.bossIntroPlayed).toBe(true);
  expect(state.bossIntroTimer).toBe(0);

  const lethal = await page.evaluate(() => window.__NULLROOM_TEST__.damageBoss(999));
  expect(lethal.damage).toBeGreaterThan(0);
  await page.evaluate(() => window.__NULLROOM_TEST__.autoStep(1));
  state = await page.evaluate(() => window.__NULLROOM_TEST__.getFullState());
  expect(state.state).toBe('boss_aftermath');
  await page.evaluate(() => window.__NULLROOM_TEST__.autoStep(96));
  expect(await page.evaluate(() => window.__NULLROOM_TEST__.getFullState().state)).toBe('dialogue');

  // 三句战后剧情结束后应打开第二次魔法选择，而不是跑酷选择。
  for (let i = 0; i < 3; i++) {
    expect(await page.evaluate(() => window.__NULLROOM_TEST__.autoContinue())).toBe(true);
  }
  expect(await page.locator('#magicPanel').getAttribute('data-mode')).toBe('magic');
  expect(await page.locator('#magicPanel').isVisible()).toBe(true);
  expect(await page.locator('#magicCardsContainer .magic-card').count()).toBe(3);

  await page.locator('#magicCardsContainer .magic-card').first().click();
  await page.locator('#confirmMagicBtn').click();
  const inventory = await page.evaluate(() => window.__NULLROOM_TEST__.getMagicInventory());
  expect(inventory.owned).toHaveLength(2);
  expect(inventory.owned).toContain('fireball');
  expect(inventory.active).not.toBe('');
  expect(errors).toEqual([]);
});

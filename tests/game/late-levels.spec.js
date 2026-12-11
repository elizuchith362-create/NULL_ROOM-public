const { test, expect } = require('@playwright/test');

const base = 'http://127.0.0.1:4173';
const path = level => '/dark_ruins_level7.html?level=' + level + '&autotest=1';
const state = page => page.evaluate(() => window.__NULLROOM_TEST__.getFullState());
test.use({ hasTouch: true, isMobile: true, viewport: { width: 720, height: 405 } });

async function open(page, level) {
  await page.goto(base + path(level));
  await expect(page.locator('#startbtn')).toContainText({ 8: '沉没水渠', 9: '余烬铸造厂', 10: '星仪观测站' }[level]);
  await page.locator('#startbtn').tap();
  if (await page.locator('#magicPanel').isVisible()) {
    await page.locator('#magicCardsContainer .magic-card').first().tap();
    await page.locator('#confirmMagicBtn').tap();
  }
  await expect.poll(async () => (await state(page)).state).toBe('play');
  return state(page);
}

test('Android touch entry exposes three full and genuinely distinct late maps', async ({ page }) => {
  const signatures = [];
  for (const level of [8, 9, 10]) {
    const s = await open(page, level);
    expect(s.level).toBe(level);
    expect(s.touchControlsPresent).toBe(true);
    expect(s.worldWidth).toBeGreaterThanOrEqual(9600);
    expect(s.mapPlatformCount).toBeGreaterThanOrEqual(65);
    expect(s.level7Route.sections).toHaveLength(7);
    expect(s.level7Route.checkpoints).toHaveLength(6);
    expect(s.level7SecretRoomCount).toBe(2);
    expect(s.level7EnemyCount).toBeGreaterThan(23);
    signatures.push(s.lateStage.kind);
    await expect(page.locator('#level7RouteHud')).toBeVisible();
  }
  expect(signatures).toEqual(['water', 'ember', 'star']);
});

test('drowned aqueduct warns, erupts and recovers; checkpoint retries in the same level', async ({ page }) => {
  const s = await open(page, 8);
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    const first = api.getFullState().lateStage.vents[0];
    const seen = new Set();
    for (let i = 0; i < first.period; i++) {
      api.setPlayer({ x: first.x + 6, y: first.y + first.h - 18, inv: 0, hp: 6, vx: 0, vy: 0, on: true });
      api.step(1);
      const frame = api.getFullState();
      const phase = frame.lateStage.vents[0].phase;
      seen.add(phase + ':' + (frame.player.lastDamageInfo?.tick === frame.tick ? frame.player.lastDamageInfo.type : 'safe'));
    }
    return [...seen];
  });
  expect(result).toEqual(expect.arrayContaining(['idle:safe', 'warning:safe', 'active:water-jet']));
  await page.evaluate(cp => {
    const api = window.__NULLROOM_TEST__;
    api.setPlayer({ x: cp.x - 5, y: cp.y - 18, vx: 0, vy: 0, inv: 0 });
    api.step(2); api.damage(99); api.step(1);
  }, s.level7Route.checkpoints[1]);
  await expect(page.locator('#restart')).toHaveText('从检查点重试');
  await page.locator('#restart').tap();
  const retry = await state(page);
  expect(retry.level).toBe(8);
  expect(retry.level7Route.activeCheckpoint).toBe(s.level7Route.checkpoints[1].id);
  expect(Math.abs(retry.player.x + 5 - s.level7Route.checkpoints[1].x)).toBeLessThan(1);
});

async function nearAndStep(page, target) {
  return page.evaluate(target => {
    const api = window.__NULLROOM_TEST__;
    api.setPlayer({ x: target.x - 5, y: target.y - 18, vx: 0, vy: 0, inv: 100, on: true });
    api.step(2);
    return api.getFullState().activeInteractableId;
  }, target);
}
async function gate(page, exit) {
  expect(await nearAndStep(page, { x: exit.x + 8, y: exit.y + exit.h })).toBe('exit');
  await page.locator('#interact').tap();
  await page.evaluate(() => window.__NULLROOM_TEST__.step(2));
  await expect(page.locator('#gatecontinue')).toBeVisible();
  await page.locator('#gatecontinue').tap();
}

test('foundry requires both valve routes, using the existing touch interaction', async ({ page }) => {
  const s = await open(page, 9);
  expect(s.lateStage.valves).toHaveLength(2);
  expect(s.platformGeometry[s.lateStage.gateIndex].structuralCollision).toBe(true);
  expect(await nearAndStep(page, { x: s.lateStage.exit.x + 8, y: s.lateStage.exit.y + s.lateStage.exit.h })).not.toBe('exit');
  for (const valve of s.lateStage.valves) {
    expect(await nearAndStep(page, valve)).toBe(valve.id);
    await page.locator('#interact').tap();
    await page.evaluate(() => window.__NULLROOM_TEST__.step(2));
  }
  const unlocked = await state(page);
  expect(unlocked.lateStage.valves.map(x => x.open)).toEqual([true, true]);
  expect(unlocked.platformGeometry[s.lateStage.gateIndex].structuralCollision).toBe(false);
  await gate(page, s.lateStage.exit);
  expect(await page.evaluate(() => JSON.parse(localStorage.getItem('nullroom_save_v1')))).toMatchObject({
    dark_ruins_level9_complete: true, dark_ruins_level10_unlocked: true, dark_ruins_level: 10
  });
});

test('observatory keeps the bridge safe under standing players and clears at stage 10', async ({ page }) => {
  const s = await open(page, 10);
  const outcome = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    const bridge = api.getFullState().lateStage.phasePlatforms.find(x => x.kind === 'sun');
    const geom = api.getFullState().platformGeometry[bridge.index];
    api.setPlayer({ x: geom.x + 13, y: geom.y - 18, vx: 0, vy: 0, inv: 999 });
    api.step(3);
    const standing = api.getFullState();
    api.step(190);
    const held = api.getFullState();
    api.setPlayer({x:24,y:137,vx:0,vy:0,on:false,standingPlatform:null}); api.step(2);
    const released = api.getFullState();
    return {bridge, standing:standing.player.standingPlatformIndex, held:held.platformGeometry[bridge.index].landingCollision, released:released.platformGeometry[bridge.index].landingCollision};
  });
  expect(outcome.standing).toBe(outcome.bridge.index);
  expect(outcome.held).toBe(true);
  expect(outcome.released).toBe(false);
  await gate(page, s.lateStage.exit);
  expect(await page.evaluate(() => JSON.parse(localStorage.getItem('nullroom_save_v1')))).toMatchObject({dark_ruins_level10_complete:true,dark_ruins_level:10});
});

test('aqueduct exit saves completion and unlocks the foundry', async ({ page }) => {
  const s = await open(page, 8);
  await gate(page, s.lateStage.exit);
  expect(await page.evaluate(() => JSON.parse(localStorage.getItem('nullroom_save_v1')))).toMatchObject({
    dark_ruins_level8_complete: true, dark_ruins_level9_unlocked: true, dark_ruins_level: 9
  });
});

test('all authored main routes and secret return loops fit ordinary jumping', async ({ page }) => {
  for (const level of [8, 9, 10]) {
    const s = await open(page, level);
    const route=s.lateStage.routeIndices.map(i=>s.platformGeometry[i]);
    const canJump=(from,to)=> {
      const rise=from.y-to.y, gap=Math.max(0,to.x-from.x-from.w,from.x-to.x-to.w);
      return rise<=46 && rise>=-62 && gap<=42;
    };
    for(let i=1;i<route.length;i++) {
      expect(canJump(route[i-1],route[i]), 'Lv'+level+' pad '+i+': '+JSON.stringify([route[i-1],route[i]])).toBe(true);
    }
    for(const room of s.lateStage.secretRooms){
      const end=s.platformGeometry[room.platformIndex];
      const branch=s.platformGeometry[room.platformIndex-1];
      expect([canJump(branch,end),canJump(end,branch)]).toEqual([true,true]);
      expect(route.some(p=>canJump(p,branch)&&canJump(branch,p))).toBe(true);
    }
    // Level 10's base route never requires standing on a timed star platform.
    expect(route.every(pl=>pl.role!=='observatory-phase')).toBe(true);
  }
});

test('the same-origin embed reports gate completion but does not modify authoritative host saves', async ({ page }) => {
  await page.route(base+'/late-fixture', route=>route.fulfill({contentType:'text/html',body:
    '<!doctype html><html><head><meta name="viewport" content="width=device-width, initial-scale=1"></head><style>body{margin:0}iframe{height:100vh;width:100%;border:0}</style></head><body>'+
    '<script>window.results=[];addEventListener("message",e=>window.results.push(e.data));localStorage.setItem("nullroom_save_v1",JSON.stringify({dark_ruins_level:8,priorFlag:true}));localStorage.setItem("nullroom_magic_skills",JSON.stringify(["fireball"]));</script>'+
    '<iframe src="'+path(8)+'"></iframe></body></html>'
  }));
  await page.goto(base+'/late-fixture');
  const frame=page.frames().find(child=>child!==page.mainFrame());
  await frame.locator('#startbtn').tap();
  const initial=await state(frame);
  await gate(frame,initial.lateStage.exit);
  await frame.locator('#restart').tap();
  await expect.poll(()=>page.evaluate(()=>window.results)).toEqual(expect.arrayContaining([
    {type:'dark-ruins-result',result:'won',level:8},{type:'nullroom-return-to-room'}
  ]));
  expect(await page.evaluate(()=>JSON.parse(localStorage.getItem('nullroom_save_v1')))).toEqual({dark_ruins_level:8,priorFlag:true});
});

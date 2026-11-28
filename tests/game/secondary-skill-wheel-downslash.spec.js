const { test, expect } = require('@playwright/test');
const BASE = 'http://127.0.0.1:4173';

test('主技能固定保留，三种及以上通用魔法可用轮盘选择副技能并分别触发', async ({ page }) => {
  // Fail at the specific stalled UI action instead of hiding it behind the suite's 30s test timeout.
  test.setTimeout(60_000);
  page.setDefaultTimeout(8_000);
  const errors = [];
  page.on('pageerror', e => errors.push(e.message));
  await page.goto(BASE + '/dark_ruins_v4.html?autotest=1');
  await page.locator('#startbtn').click();
  const setup = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setLevel(6);
    api.grantSkill('fireball'); // V4 测试从空技能库存开始，明确建立主技能
    for (const skill of ['rope', 'shield', 'rewind', 'roll', 'rage', 'crossbow']) api.grantSkill(skill);
    return api.getMagicInventory();
  });
  expect(setup.owned).toEqual(['fireball', 'rope', 'shield', 'rewind', 'roll', 'rage', 'crossbow']);
  expect(setup.primary).toBe('fireball');
  expect(setup.secondary).toBe('rope');
  expect(Object.keys(setup.states).sort()).toEqual(['crossbow', 'fireball', 'rage', 'rewind', 'roll', 'rope', 'shield']);

  await page.keyboard.press('q');
  await expect(page.locator('#secondaryWheel')).toHaveClass(/visible/);
  await page.keyboard.press('q');
  await expect(page.locator('#secondaryWheel')).not.toHaveClass(/visible/);
  await page.locator('#secondaryWheelOpen').click(); // touch-friendly selector button
  await expect(page.locator('#secondaryWheel')).toHaveClass(/visible/);
  await expect(page.locator('#secondaryWheel .wheel-option')).toHaveCount(6);

  await page.locator('#secondaryWheel .wheel-option').filter({ hasText: '盾牌' }).click();
  const afterSelect = await page.evaluate(() => window.__NULLROOM_TEST__.getMagicInventory());
  expect(afterSelect.primary).toBe('fireball');
  expect(afterSelect.secondary).toBe('shield');
  expect(afterSelect.owned).toEqual(['fireball', 'rope', 'shield', 'rewind', 'roll', 'rage', 'crossbow']);
  expect(await page.locator('#skill img').getAttribute('alt')).toBe('火球术');
  expect(await page.locator('#secondarySkill img').getAttribute('alt')).toBe('盾牌');

  await page.keyboard.down('f');
  const primaryCast = await page.evaluate(() => { const api = window.__NULLROOM_TEST__; api.autoStep(1); return api.getFullState(); });
  await page.keyboard.up('f');
  await page.evaluate(() => window.__NULLROOM_TEST__.autoStep(1));
  expect(primaryCast.magicType).toBe('fireball');
  expect(primaryCast.fireballCount).toBe(1);

  await page.keyboard.down('r');
  const secondaryCast = await page.evaluate(() => { const api = window.__NULLROOM_TEST__; api.autoStep(1); return api.getFullState(); });
  await page.keyboard.up('r');
  expect(secondaryCast.magicType).toBe('shield');
  expect(secondaryCast.shieldActive).toBe(true);
  expect((await page.evaluate(() => window.__NULLROOM_TEST__.getMagicInventory())).primary).toBe('fireball');
  expect(errors).toEqual([]);
});

test('空中下劈有专属动作与音效，击中地刺会反弹并获得一次弱跳', async ({ page }) => {
  await page.goto(BASE + '/dark_ruins_v4.html?autotest=1');
  await page.locator('#startbtn').click(); // user gesture initializes the real WebAudio output
  expect((await page.evaluate(() => window.__NULLROOM_TEST__.getAudioStatus())).initialized).toBe(true);
  await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setLevel(6);
    const hazard = api.getFullState().hazards[0];
    // First verify the airborne attack starts a visible down-slash animation away from hazards.
    api.setPlayer({ x: 420, y: 10, vx: 0, vy: 1, on: false, standingPlatform: null, inv: 0, atkCd: 0, downSlashTimer: 0 });
    api.autoInput({ downSlash: true });
    api.autoStep(1);
    api.autoInput({ downSlash: false });
    const animation = api.getFullState();
    if (animation.player.downSlashTimer <= 0) throw new Error('down-slash animation timer did not start');
    // Release the attack edge, then perform the same move directly onto the real V10 spike strip.
    api.autoStep(1);
    api.setPlayer({
      x: hazard.x + 2, y: hazard.y - 16, vx: 0, vy: 3,
      on: false, standingPlatform: null, ignorePlatform: null,
      inv: 0, atkCd: 0, downSlashTimer: 0, spikeBounceJumpAvailable: false
    });
    api.autoInput({ downSlash: true });
    api.autoStep(1);
    api.autoInput({ downSlash: false });
  });

  const hit = await page.evaluate(() => ({
    state: window.__NULLROOM_TEST__.getFullState(),
    sounds: window.__NULLROOM_TEST__.getSfxHistory().map(x => x.name)
  }));
  expect(hit.state.player.vy).toBeLessThan(0);
  expect(hit.state.player.spikeBounceJumpAvailable).toBe(true);
  expect(hit.sounds).toContain('downSlash');
  expect(hit.sounds).toContain('spikeBounce');

  const followUp = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.autoInput({ jump: true });
    api.autoStep(1);
    api.autoInput({ jump: false });
    return api.getFullState();
  });
  expect(followUp.player.spikeBounceJumpAvailable).toBe(false);
  expect(followUp.player.vy).toBeLessThan(0);
});


test('技能动作锁定期间切换失败不会污染副技能槽，动作结束后可正常切换', async ({ page }) => {
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  await page.goto(BASE + '/dark_ruins_v4.html?autotest=1');
  await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setLevel(6);
    api.grantSkill('fireball');
    api.grantSkill('rope');
    api.grantSkill('shield');
    api.grantSkill('rewind');
    api.chooseSecondaryMagic('shield');
    api.autoInput({ skill2: true });
    api.autoStep(1);
    api.autoRelease();
  });

  const locked = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    const before = api.getMagicInventory();
    const switched = api.chooseSecondaryMagic('rewind');
    const after = api.getMagicInventory();
    return {
      switched,
      beforeSecondary: before.secondary,
      afterSecondary: after.secondary,
      shieldActive: api.getFullState().shieldActive,
      primary: after.primary
    };
  });
  expect(locked.shieldActive).toBe(true);
  expect(locked.switched).toBe(false);
  expect(locked.afterSecondary).toBe(locked.beforeSecondary);
  expect(locked.afterSecondary).toBe('shield');
  expect(locked.primary).toBe('fireball');

  await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    for (let i = 0; i < 240 && api.getFullState().shieldActive; i++) api.autoStep(1);
  });
  const unlocked = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    const changed = api.chooseSecondaryMagic('rewind');
    return { changed, inventory: api.getMagicInventory(), shieldActive: api.getFullState().shieldActive };
  });
  expect(unlocked.shieldActive).toBe(false);
  expect(unlocked.changed).toBe(true);
  expect(unlocked.inventory.primary).toBe('fireball');
  expect(unlocked.inventory.secondary).toBe('rewind');
  expect(errors).toEqual([]);
});

test('下劈只命中主角正下方目标，不会沿用左右攻击的水平范围', async ({ page }) => {
  await page.goto(BASE + '/dark_ruins_v4.html?autotest=1');
  await page.locator('#startbtn').click();
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setLevel(6);
    api.setEnemy(0, {type:'trainingTarget',x:420,y:45,w:12,h:12,hp:5,alive:true,hit:0});
    api.setEnemy(1, {type:'trainingTarget',x:455,y:10,w:12,h:12,hp:5,alive:true,hit:0});
    api.setPlayer({x:420,y:10,vx:0,vy:.5,on:false,standingPlatform:null,inv:0,atkCd:0,face:1,downSlashTimer:0});
    api.autoInput({downSlash:true});
    api.autoStep(1);
    api.autoInput({downSlash:false});
    const enemies = api.getFullState().enemies;
    return {below:enemies[0],side:enemies[1]};
  });
  expect(result.below.hp).toBeLessThan(5);
  expect(result.side.hp).toBe(5);
});

test('触屏下劈按钮只在第六关空中下落时出现，点击触发向下攻击', async ({ page }) => {
  await page.goto(BASE + '/dark_ruins_v4.html?autotest=1');
  await page.locator('#startbtn').click();
  await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setLevel(6);
    api.setPlayer({x:420,y:10,vx:0,vy:1,on:false,standingPlatform:null,inv:0,atkCd:0,downSlashTimer:0});
    api.step(1);
  });
  const button = page.locator('#downSlashButton');
  await expect(button).toHaveClass(/visible/);
  // The deterministic autotest loop advances only on autoStep(); keep the
  // physical pointer press held across that frame so the down-press edge is observed.
  await button.dispatchEvent('pointerdown', { pointerId: 17, pointerType: 'touch', isPrimary: true });
  await page.evaluate(() => window.__NULLROOM_TEST__.autoStep(1));
  await button.dispatchEvent('pointerup', { pointerId: 17, pointerType: 'touch', isPrimary: true });
  const state = await page.evaluate(() => window.__NULLROOM_TEST__.getFullState());
  expect(state.player.downSlashTimer).toBeGreaterThan(0);
  // getFullState exposes movement axes, not the down-slash key; verify the
  // touch control released its pressed visual state after pointerup instead.
  await expect(button).not.toHaveClass(/active/);
  expect(state.player.wallClimbing).toBe(false);
});

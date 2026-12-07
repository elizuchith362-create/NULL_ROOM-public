const { test, expect } = require('@playwright/test');

const BASE = 'http://127.0.0.1:4173';
const GAME = '/DARK_RUINS_LEVEL6_V10_PLAYABLE_TEST.html?autotest=1';

async function bootLevelSix(page) {
  await page.addInitScript(() => {
    localStorage.setItem('nullroom_save_v1', JSON.stringify({
      kitchen_fridge_event_seen: true,
      dark_ruins_level5_unlocked: true,
      dark_ruins_level6_unlocked: true,
      dark_ruins_level: 6
    }));
    localStorage.setItem('nullroom_magic_skills', JSON.stringify(['fireball']));
    localStorage.setItem('nullroom_magic_skill', 'fireball');
    localStorage.setItem('nullroom_parkour_skill', 'doubleJump');
    localStorage.setItem('nullroom_level6_parkour_chosen', '1');
  });
  await page.goto(BASE + GAME);
  await page.evaluate(() => window.__NULLROOM_TEST__.startV10Level6());
}

test('V10 第六关：下落时可用独立 X 下劈，触屏键仅在可用时显示', async ({ page }) => {
  await bootLevelSix(page);

  const buttonStates = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    const button = document.getElementById('downSlashButton');
    api.setPlayer({
      x: 320, y: -300, vx: 0, vy: -8, jumpStartY: -300,
      on: false, standingPlatform: null, atkCd: 0, downSlashTimer: 0
    });
    api.autoStep(1);
    const whileRising = button?.classList.contains('visible') ?? false;

    api.setPlayer({ x: 320, y: -300, vx: 0, vy: 2, on: false, standingPlatform: null, atkCd: 0 });
    api.autoStep(1);
    const whileFalling = button?.classList.contains('visible') ?? false;
    return { whileRising, whileFalling };
  });

  expect(buttonStates).toEqual({ whileRising: false, whileFalling: true });

  const pos=await page.evaluate(()=>{
    const button=document.getElementById('downSlashButton');
    const rect=button.getBoundingClientRect();
    const touch=document.getElementById('touch');
    const actions=document.getElementById('actions').getBoundingClientRect();
    const parkour=document.getElementById('parkour').getBoundingClientRect();
    return {
      outsideActionRow:button.parentElement===touch,
      position:getComputedStyle(button).position,
      aboveActionRow:rect.bottom<=actions.top,
      verticalGap:actions.top-rect.bottom,
      alignedWithParkour:Math.abs(rect.right-parkour.right)<=2,
      visible:rect.width>0&&rect.height>0
    };
  });
  expect(pos.outsideActionRow).toBe(true);
  expect(pos.position).toBe('absolute');
  expect(pos.aboveActionRow).toBe(true);
  expect(pos.verticalGap).toBeGreaterThanOrEqual(0);
  expect(pos.verticalGap).toBeLessThan(120);
  expect(pos.alignedWithParkour).toBe(true);
  expect(pos.visible).toBe(true);

  await page.keyboard.down('x');
  await page.evaluate(() => window.__NULLROOM_TEST__.autoStep(1));
  const keyboardTimer = await page.evaluate(() => window.__NULLROOM_TEST__.getFullState().player.downSlashTimer);
  await page.keyboard.up('x');
  expect(keyboardTimer).toBeGreaterThan(0);

  await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setPlayer({
      x: 320, y: -300, vx: 0, vy: 2, jumpStartY: -400,
      on: false, standingPlatform: null, atkCd: 0, downSlashTimer: 0
    });
    api.autoStep(1);
  });
  const button = page.locator('#downSlashButton');
  await expect(button).toBeVisible();
  await button.dispatchEvent('pointerdown', { pointerId: 41, pointerType: 'touch', isPrimary: true });
  await page.evaluate(() => window.__NULLROOM_TEST__.autoStep(1));
  const touchTimer = await page.evaluate(() => window.__NULLROOM_TEST__.getFullState().player.downSlashTimer);
  await button.dispatchEvent('pointerup', { pointerId: 41, pointerType: 'touch', isPrimary: true });
  expect(touchTimer).toBeGreaterThan(0);
});

test('V10 跑酷三选一：三张像素图标以内嵌 SVG 实际绘制', async ({ page }) => {
  await page.goto(BASE+GAME);
  const data=await page.evaluate(()=>{
    const count=window.__NULLROOM_TEST__.showParkourSelectForTest();
    const icons=Array.from(document.querySelectorAll('#magicCardsContainer .magic-icon svg[data-pixel-icon="parkour"]')).map(svg=>{
      const rect=svg.getBoundingClientRect();
      const children=Array.from(svg.children);
      return {
        isSvg:svg.namespaceURI==='http://www.w3.org/2000/svg',
        shape:svg.getAttribute('shape-rendering'),
        rendering:getComputedStyle(svg).imageRendering,
        rectOnly:children.length>0&&children.every(node=>node.tagName.toLowerCase()==='rect'),
        width:rect.width,height:rect.height
      };
    });
    return {count,icons,remainingImages:document.querySelectorAll('#magicCardsContainer .magic-icon img').length};
  });
  expect(data.count).toBe(3);
  expect(data.icons).toHaveLength(3);
  expect(data.remainingImages).toBe(0);
  for(const icon of data.icons){
    expect(icon.isSvg).toBe(true);
    expect(icon.shape).toBe('crispEdges');
    expect(icon.rendering).toContain('pixelated');
    expect(icon.rectOnly).toBe(true);
    expect(icon.width).toBeGreaterThan(0);
    expect(icon.height).toBeGreaterThan(0);
  }
});

test('V10 绳索：长按逐渐收绳并登上真实平台', async ({ page }) => {
  await bootLevelSix(page);
  const result=await page.evaluate(()=>{
    const api=window.__NULLROOM_TEST__;
    if(!api.grantSkill('rope'))throw new Error('绳索技能未能装备');
    api.setPlayer({x:745,y:-100,vx:0,vy:0,launchVx:0,on:false,standingPlatform:null});
    const before=api.getFullState();
    api.autoInput({skill:true});
    api.autoStep(1);
    const launched=api.getFullState();
    api.autoStep(30);
    const reeling=api.getFullState();
    api.autoStep(500);
    const landed=api.getFullState();
    return {before,launched,reeling,landed};
  });
  expect(result.launched.ropeActive).toBe(true);
  expect(result.launched.ropeTargetPlatform).toBeTruthy();
  expect(result.launched.ropeTargetPlatform.y).toBeLessThan(-100);
  expect(result.launched.magicUses).toBe(result.before.magicUses-1);
  expect(result.reeling.ropeLength).toBeLessThan(result.launched.ropeLength);
  expect(result.landed.ropeActive).toBe(false);
  expect(result.landed.player.on).toBe(true);
  expect(result.landed.player.standingPlatformIndex).toBeGreaterThanOrEqual(0);
  expect(Math.abs(result.landed.player.y+result.landed.player.h-result.launched.ropeTargetPlatform.y)).toBeLessThanOrEqual(1);
});

test('V10 绳索：没有安全平台时保留自由荡绳，不会自动收紧', async ({ page }) => {
  await bootLevelSix(page);
  const result=await page.evaluate(()=>{
    const api=window.__NULLROOM_TEST__;
    if(!api.grantSkill('rope'))throw new Error('绳索技能未能装备');
    api.setPlayer({x:20,y:120,vx:0,vy:0,launchVx:0,on:false,standingPlatform:null});
    api.autoInput({skill:true});
    api.autoStep(1);
    const launched=api.getFullState();
    api.autoStep(240);
    const swinging=api.getFullState();
    return {launched,swinging};
  });
  expect(result.launched.ropeActive).toBe(true);
  expect(result.launched.ropeTargetPlatform).toBe(null);
  expect(result.swinging.ropeActive).toBe(true);
  expect(result.swinging.ropeTargetPlatform).toBe(null);
  expect(Math.abs(result.swinging.ropeLength-result.launched.ropeLength)).toBeLessThan(0.01);
});

test('V10 普通攻击：判定严格限制在 7x8 可见刀光内', async ({ page }) => {
  await page.goto(BASE+GAME);
  const result=await page.evaluate(()=>{
    const api=window.__NULLROOM_TEST__;api.startV10Level6();
    const state=api.getFullState(),index=state.enemies.findIndex(e=>e.alive&&e.type!=='ironOath');
    if(index<0)throw new Error('V10 第六关没有可用于近战判定测试的普通敌人目标');
    api.setPlayer({x:100,y:100,face:1,on:true,vy:0,atk:0,atkCd:0});
    api.setEnemy(index,{type:'normal',x:116,y:104,base:116,range:0,vx:0,hp:3,alive:true,hit:0});
    api.input('attack',true);api.autoStep(1);api.input('attack',false);
    const outsideHp=api.getFullState().enemies[index].hp;
    api.setPlayer({x:100,y:100,face:1,on:true,vy:0,atk:0,atkCd:0});
    api.setEnemy(index,{type:'normal',x:115,y:104,base:115,range:0,vx:0,hp:3,alive:true,hit:0});
    api.input('attack',true);api.autoStep(1);api.input('attack',false);
    return {outsideHp,insideHp:api.getFullState().enemies[index].hp};
  });
  expect(result.outsideHp).toBe(3);expect(result.insideHp).toBeLessThan(3);
});

test('V10 铁誓 Boss：玩家近战范围不扩张，Boss 额外受击框扩大 15px', async ({ page }) => {
  await bootLevelSix(page);
  const result=await page.evaluate(()=>{
    const api=window.__NULLROOM_TEST__;let boss=api.getBossState();
    api.setBossState({dir:1,state:'stagger',stateTimer:500,dashCooldown:999});
    api.setPlayer({x:boss.x-40,y:boss.y,face:1,on:true,vy:0,atk:0,atkCd:0});
    api.input('attack',true);api.autoStep(1);api.input('attack',false);
    const tooFarHp=api.getBossState().hp;
    boss=api.getBossState();
    api.setBossState({dir:1,state:'stagger',stateTimer:500,dashCooldown:999});
    api.setPlayer({x:boss.x-26,y:boss.y,face:1,on:true,vy:0,atk:0,atkCd:0});
    api.input('attack',true);api.autoStep(1);api.input('attack',false);
    return {tooFarHp,closeHp:api.getBossState().hp};
  });
  expect(result.tooFarHp).toBe(36);expect(result.closeHp).toBeLessThan(result.tooFarHp);
});

test('V10 下劈输入不能在上升时触发，也不能与普通攻击同时触发', async ({ page }) => {
  await bootLevelSix(page);
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setPlayer({
      x: 320, y: -300, vx: 0, vy: -8, jumpStartY: -300,
      on: false, standingPlatform: null, atkCd: 0, downSlashTimer: 0
    });
    api.autoInput({ downSlash: true });
    api.autoStep(1);
    const risingTimer = api.getFullState().player.downSlashTimer || 0;
    api.autoInput({ downSlash: false });
    api.autoStep(1);
    api.setPlayer({
      x: 320, y: -300, vx: 0, vy: 2, jumpStartY: -400,
      on: false, standingPlatform: null, atkCd: 0, downSlashTimer: 0
    });
    api.autoInput({ downSlash: true, attack: true });
    api.autoStep(1);
    const state = api.getFullState();
    return {
      risingTimer,
      fallingTimer: state.player.downSlashTimer || 0,
      input: state.input
    };
  });

  expect(result.risingTimer).toBe(0);
  expect(result.fallingTimer).toBeGreaterThan(0);
  expect(result.input.downSlash).toBe(true);
});

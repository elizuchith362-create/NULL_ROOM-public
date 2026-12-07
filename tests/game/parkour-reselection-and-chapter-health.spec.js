const { test, expect } = require('@playwright/test');
const BASE = 'http://127.0.0.1:4173';

async function chooseParkour(page, key='doubleJump') {
  await expect(page.locator('#magicPanel')).toBeVisible();
  await expect(page.locator('#magicPanel')).toHaveAttribute('data-mode', 'parkour');
  await expect(page.locator('#magicCardsContainer .magic-card')).toHaveCount(3);
  const icons=await page.locator('#magicCardsContainer .magic-icon svg[data-pixel-icon="parkour"]').evaluateAll(svgs=>svgs.map(svg=>{
    const rect=svg.getBoundingClientRect();
    return {
      isSvg:svg.namespaceURI==='http://www.w3.org/2000/svg',
      rendering:getComputedStyle(svg).imageRendering,
      crisp:svg.getAttribute('shape-rendering')==='crispEdges',
      rects:svg.children.length>0&&Array.from(svg.children).every(node=>node.tagName.toLowerCase()==='rect'),
      width:rect.width,height:rect.height
    };
  }));
  expect(icons).toHaveLength(3);
  for(const icon of icons){
    expect(icon.isSvg).toBe(true);
    expect(icon.rendering).toContain('pixelated');
    expect(icon.crisp).toBe(true);
    expect(icon.rects).toBe(true);
    expect(icon.width).toBeGreaterThan(0);
    expect(icon.height).toBeGreaterThan(0);
  }
  await page.locator('#magicCardsContainer .magic-card[data-magic="'+key+'"]').click();
  await page.locator('#confirmMagicBtn').click();
  await expect(page.locator('#magicPanel')).toBeHidden();
}

async function forceDeathAndRestart(page) {
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setPlayer({ hp: 0, inv: 0 });
    api.autoStep(1);
    return api.getFullState().state;
  });
  expect(result).toBe('dead');
  await page.locator('#restart').click();
  await expect(page.locator('#magicPanel')).toBeVisible();
  await expect(page.locator('#magicPanel')).toHaveAttribute('data-mode', 'parkour');
  const cleared = await page.evaluate(() => ({
    skill:window.__NULLROOM_TEST__.getFullState().parkourSkill,
    stored:localStorage.getItem('nullroom_parkour_skill'),
    chosen:localStorage.getItem('nullroom_level6_parkour_chosen')
  }));
  expect(cleared).toEqual({skill:'',stored:null,chosen:null});
}

test('正式 V4：第六关开局及连续死亡两次后都必须重新选择跑酷技能', async ({ page }) => {
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  await page.goto(BASE + '/dark_ruins_v4.html?autotest=1');
  await page.evaluate(() => {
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
  await page.locator('#startbtn').click();
  const entered = await page.evaluate(() => {
    const state = window.__NULLROOM_TEST__.getFullState();
    return { state: state.state, level: state.level, hp: state.player.hp, max: state.player.max };
  });
  expect(entered).toEqual({ state: 'parkour_select', level: 6, hp: 6, max: 6 });
  await chooseParkour(page,'doubleJump');
  await forceDeathAndRestart(page);
  await chooseParkour(page,'wings');
  await expect(page.locator('#parkour')).toBeVisible();
  await expect(page.locator('#parkour svg.parkour-control-icon')).toHaveCount(1);
  await expect(page.locator('#parkour .parkour-control-label')).toHaveText('翅膀');
  await forceDeathAndRestart(page);
  await chooseParkour(page,'wallClimb');
  expect(errors).toEqual([]);
});

test('V10 独立运行时：第六关连续死亡后仍重新选择跑酷技能', async ({ page }) => {
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  await page.goto(BASE + '/DARK_RUINS_LEVEL6_V10_PLAYABLE_TEST.html?autotest=1');
  await page.evaluate(() => {
    localStorage.setItem('nullroom_magic_skills', JSON.stringify(['fireball']));
    localStorage.setItem('nullroom_magic_skill', 'fireball');
    localStorage.setItem('nullroom_parkour_skill', 'wings');
    localStorage.setItem('nullroom_level6_parkour_chosen', '1');
  });
  await page.locator('#startbtn').click();
  await expect(page.locator('#magicPanel')).toBeVisible();
  await expect(page.locator('#magicPanel')).toHaveAttribute('data-mode', 'parkour');
  expect(await page.evaluate(() => localStorage.getItem('nullroom_parkour_skill'))).toBe(null);
  await chooseParkour(page,'wings');
  await expect(page.locator('#parkour')).toBeVisible();
  await expect(page.locator('#parkour svg.parkour-control-icon')).toHaveCount(1);
  await forceDeathAndRestart(page);
  await chooseParkour(page,'doubleJump');
  await forceDeathAndRestart(page);
  await chooseParkour(page,'wallClimb');
  expect(errors).toEqual([]);
});

test('V10 独立运行时：测试 API 确定性启动第六关地图', async ({ page }) => {
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  await page.goto(BASE + '/DARK_RUINS_LEVEL6_V10_PLAYABLE_TEST.html?autotest=1');
  await page.evaluate(() => {
    localStorage.setItem('nullroom_parkour_skill', 'doubleJump');
    localStorage.setItem('nullroom_magic_skills', JSON.stringify(['fireball']));
    localStorage.setItem('nullroom_magic_skill', 'fireball');
  });
  const state = await page.evaluate(() => window.__NULLROOM_TEST__.startV10Level6());
  expect(state).toMatchObject({
    state: 'play',
    level: 6,
    worldHeight: 2640,
    mapPlatformCount: 104
  });
  expect(state.player).toMatchObject({ hp: 6, max: 6, jumpsRemaining: 2 });
  expect(state.enemies.some(enemy => enemy.type === 'ironOath' && enemy.alive)).toBe(true);
  expect(errors).toEqual([]);
});

test('正式 V4：第三关至第六关生命值与生命上限均固定为6', async ({ page }) => {
  await page.goto(BASE + '/dark_ruins_v4.html?autotest=1');
  const levels = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    return [3, 4, 5, 6].map(level => {
      api.setLevel(level);
      const state = api.getFullState();
      return { level: state.level, hp: state.player.hp, max: state.player.max };
    });
  });
  expect(levels).toEqual([
    { level: 3, hp: 6, max: 6 },
    { level: 4, hp: 6, max: 6 },
    { level: 5, hp: 6, max: 6 },
    { level: 6, hp: 6, max: 6 }
  ]);
});

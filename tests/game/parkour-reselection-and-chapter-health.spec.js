const { test, expect } = require('@playwright/test');
const BASE = 'http://127.0.0.1:4173';

async function chooseFirstParkour(page) {
  await expect(page.locator('#magicPanel')).toBeVisible();
  await expect(page.locator('#magicPanel')).toHaveAttribute('data-mode', 'parkour');
  await expect(page.locator('#magicCardsContainer .magic-card')).toHaveCount(3);
  const icons=await page.locator('#magicCardsContainer .magic-icon img[data-pixel-icon="parkour"]').evaluateAll(images=>images.map(image=>{
    const src=image.getAttribute('src')||'';
    const svg=decodeURIComponent(src.slice(src.indexOf(',')+1));
    return {rendering:getComputedStyle(image).imageRendering,crisp:svg.includes('shape-rendering="crispEdges"'),rects:/<rect\s/.test(svg),smooth:/<(path|circle|ellipse|polygon)\b/.test(svg)};
  }));
  expect(icons).toHaveLength(3);
  for(const icon of icons){expect(icon.rendering).toContain('pixelated');expect(icon.crisp).toBe(true);expect(icon.rects).toBe(true);expect(icon.smooth).toBe(false);}
  await page.locator('#magicCardsContainer .magic-card').first().click();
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
}

test('正式 V4：第六关真实开局显示跑酷三选一，死亡重开再次选择', async ({ page }) => {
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
  await chooseFirstParkour(page);
  await forceDeathAndRestart(page);
  await chooseFirstParkour(page);
  expect(errors).toEqual([]);
});

test('V10 独立运行时：测试 API 确定性启动第六关地图，不模拟正式 V4 玩家选技界面', async ({ page }) => {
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

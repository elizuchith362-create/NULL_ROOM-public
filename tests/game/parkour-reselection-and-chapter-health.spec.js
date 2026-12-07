const { test, expect } = require('@playwright/test');
const BASE = 'http://127.0.0.1:4173';

async function seedLevelSixAndMagic(page, path) {
  await page.goto(BASE + path + '?autotest=1');
  await page.evaluate(() => {
    localStorage.setItem('nullroom_save_v1', JSON.stringify({
      dark_ruins_level6_unlocked: true,
      dark_ruins_level: 6
    }));
    localStorage.setItem('nullroom_magic_skills', JSON.stringify(['fireball']));
    localStorage.setItem('nullroom_magic_skill', 'fireball');
    localStorage.setItem('nullroom_parkour_skill', 'doubleJump');
    localStorage.setItem('nullroom_level6_parkour_chosen', '1');
  });
}

async function chooseFirstParkour(page) {
  await expect(page.locator('#magicPanel')).toBeVisible();
  await expect(page.locator('#magicPanel')).toHaveAttribute('data-mode', 'parkour');
  await expect(page.locator('#magicCardsContainer .magic-card')).toHaveCount(3);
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

test('V4 控制台跳到第六关后显示跑酷三选一，死亡重开再次选择', async ({ page }) => {
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  await page.goto(BASE + '/dark_ruins_v4.html?autotest=1');
  await page.evaluate(() => {
    localStorage.setItem('nullroom_save_v1', JSON.stringify({
      dark_ruins_level6_unlocked: true,
      dark_ruins_level: 6
    }));
    localStorage.setItem('nullroom_magic_skills', JSON.stringify(['fireball']));
    localStorage.setItem('nullroom_magic_skill', 'fireball');
    localStorage.removeItem('nullroom_parkour_skill');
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

test('V10 独立运行文件：即使本地存有旧技能，进入及死亡重开后仍必须重新三选一', async ({ page }) => {
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  await seedLevelSixAndMagic(page, '/DARK_RUINS_LEVEL6_V10_PLAYABLE_TEST.html');

  await page.locator('#startbtn').click();
  await chooseFirstParkour(page);
  const firstRun = await page.evaluate(() => {
    const state = window.__NULLROOM_TEST__.getFullState();
    return { level: state.level, hp: state.player.hp, max: state.player.max };
  });
  expect(firstRun).toEqual({ level: 6, hp: 6, max: 6 });

  await forceDeathAndRestart(page);
  await chooseFirstParkour(page);
  const secondRun = await page.evaluate(() => {
    const state = window.__NULLROOM_TEST__.getFullState();
    return { level: state.level, hp: state.player.hp, max: state.player.max };
  });
  expect(secondRun).toEqual({ level: 6, hp: 6, max: 6 });
  expect(errors).toEqual([]);
});

test('V4 第三关至第六关，生命值和生命上限均固定为6', async ({ page }) => {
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

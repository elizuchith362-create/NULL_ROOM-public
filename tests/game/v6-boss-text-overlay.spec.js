const { test, expect } = require('@playwright/test');
const BASE = 'http://127.0.0.1:4173';

async function assertBossTextLayers(page, path, bootScript) {
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  await page.goto(BASE + path + '?autotest=1');

  const boot = await page.evaluate(bootScript);
  expect(boot.bossAlive).toBe(true);
  expect(boot.bossHudInitiallyHidden).toBe(true);
  expect(boot.bossIntroStarted).toBe(true);

  // The HUD and announcement only appear once the real encounter intro begins.
  await expect(page.locator('#bossHud')).toBeVisible();
  await expect(page.locator('#bossAnnouncement')).toBeVisible();
  await expect(page.locator('#bossAnnouncementTitle')).toHaveText('THE IRON OATH');
  await expect(page.locator('#bossAnnouncementSubtitle')).toHaveText('守门狱卒 · 铁誓');

  const combat = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.autoStep(119); // Finish the 120-frame entrance sequence.
    api.setBossState({
      state: 'guard',
      phase: 2,
      bloodRageTimer: 0,
      bloodRageCooldown: 0,
      bloodRageUses: 0,
      bloodRageHpPaid: 0
    });
    const started = api.startBossBloodRage();
    api.autoStep(1);
    return { started, bossState: api.getBossState()?.state };
  });
  expect(combat.started).toBe(true);
  expect(combat.bossState).toBe('bloodrage_windup');

  await expect(page.locator('#bossHud')).toBeVisible();
  await expect(page.locator('#bossName')).toHaveText('IRON OATH');
  await expect(page.locator('#bossHpText')).toHaveText(/^生命 \d+\/\d+$/);
  await expect(page.locator('#bossWorldCue')).toBeVisible();
  await expect(page.locator('#bossWorldCue')).toHaveText('狂血蓄势');
  await expect(page.locator('.boss-damage-text')).toHaveText('血怒 -3');

  const textMetrics = await page.evaluate(() => ({
    bossNameSize: parseFloat(getComputedStyle(document.querySelector('#bossName')).fontSize),
    cueSize: parseFloat(getComputedStyle(document.querySelector('#bossWorldCue')).fontSize),
    damageSize: parseFloat(getComputedStyle(document.querySelector('.boss-damage-text')).fontSize),
    damageParent: document.querySelector('.boss-damage-text').parentElement.id
  }));
  expect(textMetrics.bossNameSize).toBeGreaterThanOrEqual(12);
  expect(textMetrics.cueSize).toBeGreaterThanOrEqual(10);
  expect(textMetrics.damageSize).toBeGreaterThanOrEqual(10);
  expect(textMetrics.damageParent).toBe('bossDamageLayer');
  expect(errors).toEqual([]);
}

test('正式第六关：铁誓 HUD 只在登场后显示，狂血提示与伤害反馈保持高清', async ({ page }) => {
  await assertBossTextLayers(page, '/dark_ruins_v4.html', () => {
    const api = window.__NULLROOM_TEST__;
    api.setLevel(6);
    const initialBoss = api.getBossState();
    const bossHudInitiallyHidden = getComputedStyle(document.querySelector('#bossHud')).display === 'none';
    const bossIntroStarted = api.triggerBossIntro();
    api.autoStep(1);
    return {
      bossAlive: !!initialBoss?.alive,
      bossHudInitiallyHidden,
      bossIntroStarted
    };
  });
});

test('V10 独立测试场：进入关卡时隐藏 BOSS HUD，触发登场后再显示高清文字层', async ({ page }) => {
  await assertBossTextLayers(page, '/DARK_RUINS_LEVEL6_V10_PLAYABLE_TEST.html', () => {
    const api = window.__NULLROOM_TEST__;
    api.startV10Level6();
    const initialBoss = api.getBossState();
    const bossHudInitiallyHidden = getComputedStyle(document.querySelector('#bossHud')).display === 'none';
    const bossIntroStarted = api.triggerBossIntro();
    api.autoStep(1);
    return {
      bossAlive: !!initialBoss?.alive,
      bossHudInitiallyHidden,
      bossIntroStarted
    };
  });
});

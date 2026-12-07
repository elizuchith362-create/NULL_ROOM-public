const { test, expect } = require('@playwright/test');
const BASE = 'http://127.0.0.1:4173';

async function assertBossTextLayers(page, path, bootScript) {
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  await page.goto(BASE + path + '?autotest=1');

  const boot = await page.evaluate(bootScript);
  expect(boot.bossAlive).toBe(true);
  expect(boot.bloodRageStarted).toBe(true);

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

  await page.evaluate(() => window.__NULLROOM_TEST__.triggerBossIntro());
  await expect(page.locator('#bossAnnouncement')).toBeVisible();
  await expect(page.locator('#bossAnnouncementTitle')).toHaveText('THE IRON OATH');
  await expect(page.locator('#bossAnnouncementSubtitle')).toHaveText('守门狱卒 · 铁誓');
  expect(errors).toEqual([]);
}

test('正式第六关：铁誓 HUD、狂血预警、伤害反馈和登场标题均使用高清文字层', async ({ page }) => {
  await assertBossTextLayers(page, '/dark_ruins_v4.html', () => {
    const api = window.__NULLROOM_TEST__;
    api.setLevel(6);
    const initialBoss = api.getBossState();
    api.setBossState({
      state: 'guard',
      phase: 2,
      bloodRageTimer: 0,
      bloodRageCooldown: 0,
      bloodRageUses: 0,
      bloodRageHpPaid: 0
    });
    return {
      bossAlive: !!initialBoss?.alive,
      bloodRageStarted: api.startBossBloodRage()
    };
  });
});

test('V10 独立测试场：BOSS 文本表现与正式第六关保持一致', async ({ page }) => {
  await assertBossTextLayers(page, '/DARK_RUINS_LEVEL6_V10_PLAYABLE_TEST.html', () => {
    const api = window.__NULLROOM_TEST__;
    api.startV10Level6();
    const initialBoss = api.getBossState();
    api.setBossState({
      state: 'guard',
      phase: 2,
      bloodRageTimer: 0,
      bloodRageCooldown: 0,
      bloodRageUses: 0,
      bloodRageHpPaid: 0
    });
    return {
      bossAlive: !!initialBoss?.alive,
      bloodRageStarted: api.startBossBloodRage()
    };
  });
});

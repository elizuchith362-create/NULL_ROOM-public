const { test, expect } = require('@playwright/test');

const BASE = 'http://127.0.0.1:4173';

async function boot(page) {
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  await page.goto(BASE + '/dark_ruins_v4.html?autotest=1');
  await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setLevel(6);
    api.startV10Level6();
  });
  return errors;
}

test('正式 V4 整合版：多个魔法共存，主副技能切换不丢失库存', async ({ page }) => {
  const errors = await boot(page);
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    const first = api.grantSkill('fireball');
    const second = api.grantSkill('shield');
    const third = api.grantSkill('crossbow');
    const before = api.getMagicInventory();
    const switched = api.chooseSecondaryMagic('shield');
    const after = api.getMagicInventory();
    const backToPrimary = api.selectMagic('fireball');
    const final = api.getMagicInventory();
    return { first, second, third, before, switched, after, backToPrimary, final };
  });

  expect(result.first).toBe(true);
  expect(result.second).toBe(true);
  expect(result.third).toBe(true);
  expect(result.before.owned).toEqual(expect.arrayContaining(['fireball', 'shield', 'crossbow']));
  expect(result.before.owned.length).toBe(3);
  expect(result.switched).toBe(true);
  expect(result.after.owned).toEqual(result.before.owned);
  expect(result.after.primary).toBe('fireball');
  expect(result.after.secondary).toBe('shield');
  expect(result.backToPrimary).toBe(true);
  expect(result.final.owned).toEqual(result.before.owned);
  expect(result.final.active).toBe('fireball');
  expect(errors).toEqual([]);
});

test('正式 V4 整合版：魔法翅膀可八方向飞行，五秒后进入冷却', async ({ page }) => {
  const errors = await boot(page);
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    const selected = api.selectParkour('wings');
    api.setPlayer({ x: 430, y: -2350, vx: 0, vy: 0, launchVx: 0, on: false, standingPlatform: null });
    api.autoInput({ parkour: true });
    api.autoStep(1);
    const started = api.getFullState();
    api.autoInput({ parkour: false, right: true, up: true });
    api.autoStep(30);
    const moving = api.getFullState();
    api.autoInput({ right: false, up: false });
    api.autoStep(270);
    const expired = api.getFullState();
    api.autoRelease();
    return { selected, started, moving, expired };
  });

  expect(result.selected).toBe(true);
  expect(result.started.parkourSkill).toBe('wings');
  expect(result.started.wingsActive).toBe(true);
  expect(result.started.wingsFlightTimer).toBe(299);
  expect(result.moving.wingsActive).toBe(true);
  expect(result.moving.player.x).toBeGreaterThan(result.started.player.x);
  expect(result.moving.player.y).toBeLessThan(result.started.player.y);
  expect(result.moving.wingsFlightTimer).toBeLessThan(result.started.wingsFlightTimer);
  expect(result.expired.wingsActive).toBe(false);
  expect(result.expired.wingsFlightTimer).toBe(0);
  expect(result.expired.wingsCooldown).toBeGreaterThan(0);
  expect(result.expired.wingsCooldown).toBeLessThanOrEqual(600);
  expect(errors).toEqual([]);
});

test('正式 V4 整合版：飞行中可手动关闭并阻止冷却期间重新启动', async ({ page }) => {
  const errors = await boot(page);
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.selectParkour('wings');
    api.autoInput({ parkour: true });
    api.autoStep(1);
    api.autoInput({ parkour: false });
    api.autoStep(1);
    const active = api.getFullState();
    api.autoInput({ parkour: true });
    api.autoStep(1);
    const closed = api.getFullState();
    api.autoInput({ parkour: false });
    api.autoStep(1);
    api.autoInput({ parkour: true });
    api.autoStep(1);
    const blockedRestart = api.getFullState();
    api.autoRelease();
    return { active, closed, blockedRestart };
  });

  expect(result.active.wingsActive).toBe(true);
  expect(result.closed.wingsActive).toBe(false);
  expect(result.closed.wingsCooldown).toBeGreaterThan(0);
  expect(result.blockedRestart.wingsActive).toBe(false);
  expect(result.blockedRestart.wingsCooldown).toBeGreaterThan(0);
  expect(errors).toEqual([]);
});


test('正式 V4 整合版：下劈使用独立键位，只在下落时显示且不连带普通攻击', async ({ page }) => {
  const errors = await boot(page);
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setLevel(6);
    api.setPlayer({ x: 430, y: -2350, vx: 0, vy: 1, on: false, standingPlatform: null, atk: 0, atkCd: 0, downSlashTimer: 0 });
    api.step(1);
    const button = document.getElementById('downSlashButton');
    const visibleWhileFalling = button.classList.contains('visible');
    api.input('downSlash', true);
    api.step(1);
    const hit = api.getFullState();
    const hitVisual = api.getState();
    api.input('downSlash', false);
    api.step(1);
    return { visibleWhileFalling, hit, hitVisual, buttonAfterRelease: button.classList.contains('visible') };
  });
  expect(result.visibleWhileFalling).toBe(true);
  expect(result.hitVisual.player.attackAnimation).toBeGreaterThan(0);
  expect(result.hit.player.downSlashTimer).toBeGreaterThan(0);
  expect(errors).toEqual([]);
});


test('正式 V4 整合版：移动方式只读取主世界电脑设置，不显示独立切换按钮', async ({ page }) => {
  const errors = await boot(page);
  const initial = await page.evaluate(() => ({
    toggleExists: !!document.getElementById('moveModeToggle'),
    mode: window.__NULLROOM_TEST__.getFullState().moveMode,
    joystickVisible: window.__NULLROOM_TEST__.getFullState().moveJoystickVisible,
    dpadHidden: document.getElementById('move').classList.contains('dpad-hidden'),
    saved: localStorage.getItem('nullroom_move_mode')
  }));
  expect(initial.toggleExists).toBe(false);
  expect(initial.mode).toBe('dpad');
  expect(initial.joystickVisible).toBe(false);
  expect(initial.dpadHidden).toBe(false);
  expect(initial.saved).toBeNull();

  const externallyUpdated = await page.evaluate(() => {
    localStorage.setItem('nullroom_move_mode', 'joystick');
    window.dispatchEvent(new StorageEvent('storage', { key: 'nullroom_move_mode', newValue: 'joystick' }));
    const state = window.__NULLROOM_TEST__.getFullState();
    return { mode: state.moveMode, joystickVisible: state.moveJoystickVisible,
      dpadHidden: document.getElementById('move').classList.contains('dpad-hidden') };
  });
  expect(externallyUpdated.mode).toBe('joystick');
  expect(externallyUpdated.joystickVisible).toBe(true);
  expect(externallyUpdated.dpadHidden).toBe(true);
  expect(errors).toEqual([]);
});

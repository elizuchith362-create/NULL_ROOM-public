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
      x: 320, y: -300, vx: 0, vy: -8,
      on: false, standingPlatform: null, atkCd: 0, downSlashTimer: 0
    });
    api.autoStep(1);
    const whileRising = button?.classList.contains('visible') ?? false;
    const risingState = api.getFullState();

    api.setPlayer({ x: 320, y: -300, vx: 0, vy: 2, on: false, standingPlatform: null, atkCd: 0 });
    api.autoStep(1);
    const whileFalling = button?.classList.contains('visible') ?? false;
    const fallingState = api.getFullState();
    return {
      whileRising, whileFalling,
      rising: { state: risingState.state, level: risingState.level, on: risingState.player.on, vy: risingState.player.vy, input: risingState.input },
      falling: { state: fallingState.state, level: fallingState.level, on: fallingState.player.on, vy: fallingState.player.vy, input: fallingState.input, downSlashTimer: fallingState.player.downSlashTimer }
    };
  });

  expect(buttonStates, JSON.stringify(buttonStates, null, 2)).toMatchObject({ whileRising: false, whileFalling: true });

  await page.keyboard.down('x');
  await page.evaluate(() => window.__NULLROOM_TEST__.autoStep(1));
  const keyboardTimer = await page.evaluate(() => window.__NULLROOM_TEST__.getFullState().player.downSlashTimer);
  await page.keyboard.up('x');
  expect(keyboardTimer).toBeGreaterThan(0);

  await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setPlayer({
      x: 320, y: -300, vx: 0, vy: 2,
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

test('V10 下劈输入不能在上升时触发，也不能与普通攻击同时触发', async ({ page }) => {
  await bootLevelSix(page);
  const result = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setPlayer({
      x: 320, y: -300, vx: 0, vy: -8,
      on: false, standingPlatform: null, atkCd: 0, downSlashTimer: 0
    });
    api.autoInput({ downSlash: true });
    api.autoStep(1);
    const risingTimer = api.getFullState().player.downSlashTimer || 0;
    api.autoInput({ downSlash: false });
    api.autoStep(1);
    api.setPlayer({
      x: 320, y: -300, vx: 0, vy: 2,
      on: false, standingPlatform: null, atkCd: 0, downSlashTimer: 0
    });
    api.autoInput({ downSlash: true, attack: true });
    api.autoStep(1);
    const state = api.getFullState();
    return {
      risingTimer,
      fallingTimer: state.player.downSlashTimer || 0,
      input: state.input,
      debug: { state: state.state, level: state.level, on: state.player.on, vy: state.player.vy, atkCd: state.player.atkCd, downSlashTimer: state.player.downSlashTimer, input: state.input }
    };
  });

  expect(result.risingTimer).toBe(0);
  expect(result.fallingTimer, JSON.stringify(result.debug, null, 2)).toBeGreaterThan(0);
  expect(result.input.downSlash).toBe(true);
});

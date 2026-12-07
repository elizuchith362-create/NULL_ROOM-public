const { test, expect } = require('@playwright/test');
const BASE = 'http://127.0.0.1:4173';

test('V4摇杆拖动能持续输入方向，松开后清除输入', async ({ page }) => {
  await page.goto(BASE + '/dark_ruins_v4.html?autotest=1');
  await page.locator('#startbtn').click();
  await page.evaluate(() => {
    window.__NULLROOM_TEST__.setLevel(4);
    window.__NULLROOM_TEST__.setMoveMode('joystick');
  });

  const joystick = page.locator('#moveJoystick');
  await expect(joystick).toHaveClass(/visible/);
  const box = await joystick.boundingBox();
  expect(box).not.toBeNull();
  const cx = box.x + box.width / 2;
  const cy = box.y + box.height / 2;

  // Dispatch a consistent pointer sequence with one pointer id. This keeps
  // the test focused on the joystick's pointer handlers rather than mouse
  // movement interpolation or browser-specific pointer capture behavior.
  const pointer = { pointerId: 23, pointerType: 'touch', isPrimary: true };
  await joystick.dispatchEvent('pointerdown', { ...pointer, clientX: cx, clientY: cy });
  await joystick.dispatchEvent('pointermove', { ...pointer, clientX: cx + box.width * 0.32, clientY: cy });
  await expect.poll(() => page.evaluate(() => window.__NULLROOM_TEST__.getFullState().input.right)).toBe(true);
  await expect.poll(() => page.evaluate(() => window.__NULLROOM_TEST__.getFullState().input.left)).toBe(false);

  await joystick.dispatchEvent('pointerup', { ...pointer, clientX: cx + box.width * 0.32, clientY: cy });
  await expect.poll(() => page.evaluate(() => {
    const input = window.__NULLROOM_TEST__.getFullState().input;
    return !input.left && !input.right && !input.up && !input.down;
  })).toBe(true);
});

test('V4第四关所有平台都有可见高度，第二段碎裂平台后的石台不会成为隐形实体', async ({ page }) => {
  await page.goto(BASE + '/dark_ruins_v4.html?autotest=1');
  const platforms = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setLevel(4);
    return api.getFullState().platformGeometry;
  });

  expect(platforms.length).toBeGreaterThan(0);
  for (const platform of platforms) {
    expect(Number.isFinite(platform.h), `平台 x=${platform.x}, y=${platform.y} 缺少高度`).toBe(true);
    expect(platform.h).toBeGreaterThan(0);
  }

  const stoneAfterFragile = platforms.find(p => p.x === 756 && p.y === 124);
  expect(stoneAfterFragile).toBeTruthy();
  expect(stoneAfterFragile.h).toBe(7);
});

test('从主世界返回小游戏时，同步刚切换的摇杆模式', async ({ page }) => {
  await page.goto(BASE + '/dark_ruins_v4.html?autotest=1');
  await page.evaluate(() => {
    localStorage.setItem('nullroom_move_mode', 'joystick');
    window.postMessage({type:'nullroom-game-active',active:true}, '*');
  });
  await expect.poll(() => page.evaluate(() => window.__NULLROOM_TEST__.getFullState().moveMode)).toBe('joystick');
  await expect(page.locator('#moveJoystick')).toHaveClass(/visible/);
  await expect(page.locator('#move')).toHaveClass(/dpad-hidden/);
});

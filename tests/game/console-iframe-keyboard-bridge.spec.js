const { test, expect } = require('@playwright/test');

test('主世界控制台获得焦点时，键盘输入会转发到小游戏并真实推动主角', async ({ page }) => {
  await page.goto('http://127.0.0.1:4173/index.html?autotest=1');

  const frame = page.locator('#gameFrame');
  await page.evaluate(() => {
    document.querySelector('#gameFrame').src = 'dark_ruins_v4.html?autotest=1';
  });
  await expect.poll(() => frame.evaluate(el => !!el.contentWindow.__NULLROOM_TEST__)).toBe(true);

  await page.evaluate(() => window.__NULLROOM_TEST__.setGameScreenForTest(true));
  await frame.evaluate(el => el.contentWindow.document.querySelector('#startbtn').click());
  await expect.poll(() => frame.evaluate(el => el.contentWindow.__NULLROOM_TEST__.getFullState().state)).toBe('play');

  // Keep keyboard focus in the main-world document, not inside the game iframe.
  await page.evaluate(() => {
    document.body.tabIndex = 0;
    document.body.focus();
  });
  expect(await page.evaluate(() => document.activeElement === document.body)).toBe(true);

  const before = await frame.evaluate(el => el.contentWindow.__NULLROOM_TEST__.getFullState());
  await page.keyboard.down('ArrowRight');

  // First prove that the parent-to-iframe bridge sets the game's real input state.
  await expect.poll(() => frame.evaluate(el =>
    el.contentWindow.__NULLROOM_TEST__.getFullState().input.right
  )).toBe(true);

  // Autotest mode intentionally pauses real-time requestAnimationFrame updates.
  // Advance deterministic simulation frames while the real forwarded key remains held.
  await frame.evaluate(el => el.contentWindow.__NULLROOM_TEST__.autoStep(60));

  const after = await frame.evaluate(el => el.contentWindow.__NULLROOM_TEST__.getFullState());
  expect(after.tick).toBeGreaterThanOrEqual(before.tick + 60);
  expect(after.player.x).toBeGreaterThan(before.player.x + 5);

  await page.keyboard.up('ArrowRight');
  await expect.poll(() => frame.evaluate(el =>
    el.contentWindow.__NULLROOM_TEST__.getFullState().input.right
  )).toBe(false);
});

test('主世界控制台转发 G 键时，翅膀技能可以重复按下与释放', async ({ page }) => {
  await page.goto('http://127.0.0.1:4173/index.html?autotest=1');

  const frame = page.locator('#gameFrame');
  await page.evaluate(() => {
    document.querySelector('#gameFrame').src = 'dark_ruins_v4.html?autotest=1';
  });
  await expect.poll(() => frame.evaluate(el => !!el.contentWindow.__NULLROOM_TEST__)).toBe(true);

  await page.evaluate(() => window.__NULLROOM_TEST__.setGameScreenForTest(true));
  await frame.evaluate(el => el.contentWindow.document.querySelector('#startbtn').click());
  await expect.poll(() => frame.evaluate(el => el.contentWindow.__NULLROOM_TEST__.getFullState().state)).toBe('play');
  await frame.evaluate(el => el.contentWindow.__NULLROOM_TEST__.selectParkour('wings'));

  await page.evaluate(() => {
    document.body.tabIndex = 0;
    document.body.focus();
  });
  expect(await page.evaluate(() => document.activeElement === document.body)).toBe(true);

  await page.keyboard.down('g');
  await frame.evaluate(el => el.contentWindow.__NULLROOM_TEST__.autoStep(1));
  expect(await frame.evaluate(el => el.contentWindow.__NULLROOM_TEST__.getFullState().wingsActive)).toBe(true);

  await page.keyboard.up('g');
  await frame.evaluate(el => el.contentWindow.__NULLROOM_TEST__.autoStep(1));

  await page.keyboard.down('g');
  await frame.evaluate(el => el.contentWindow.__NULLROOM_TEST__.autoStep(1));
  const toggledOff = await frame.evaluate(el => el.contentWindow.__NULLROOM_TEST__.getFullState());
  expect(toggledOff.wingsActive).toBe(false);
  expect(toggledOff.wingsCooldown).toBeGreaterThan(0);

  await page.keyboard.up('g');
});

test('离开主世界控制台时会清除全部持续按键状态', async ({ page }) => {
  await page.goto('http://127.0.0.1:4173/index.html?autotest=1');

  const frame = page.locator('#gameFrame');
  await page.evaluate(() => {
    document.querySelector('#gameFrame').src = 'dark_ruins_v4.html?autotest=1';
  });
  await expect.poll(() => frame.evaluate(el => !!el.contentWindow.__NULLROOM_TEST__)).toBe(true);
  await page.evaluate(() => window.__NULLROOM_TEST__.setGameScreenForTest(true));
  await frame.evaluate(el => el.contentWindow.document.querySelector('#startbtn').click());
  await expect.poll(() => frame.evaluate(el => el.contentWindow.__NULLROOM_TEST__.getFullState().state)).toBe('play');

  await frame.evaluate(el => el.contentWindow.__NULLROOM_TEST__.autoInput({
    left: true, right: true, up: true, down: true, jump: true,
    wallJump: true, attack: true, downSlash: true, interact: true,
    skill: true, skill2: true, parkour: true
  }));
  const held = await frame.evaluate(el => el.contentWindow.__NULLROOM_TEST__.getFullState().input);
  expect(Object.values(held).every(Boolean)).toBe(true);

  await page.evaluate(() => window.__NULLROOM_TEST__.setGameScreenForTest(false));
  await expect.poll(() => frame.evaluate(el => {
    const input = el.contentWindow.__NULLROOM_TEST__.getFullState().input;
    return Object.values(input).every(value => value === false);
  })).toBe(true);
});

test('主世界控制台键盘桥接在正常 RAF 游戏循环中也能真实移动角色', async ({ page }) => {
  await page.goto('http://127.0.0.1:4173/index.html?autotest=1');

  const frame = page.locator('#gameFrame');
  await page.evaluate(() => {
    document.querySelector('#gameFrame').src = 'dark_ruins_v4.html?autotest=1&realtime=1';
  });
  await expect.poll(() => frame.evaluate(el => !!el.contentWindow.__NULLROOM_TEST__)).toBe(true);

  await page.evaluate(() => window.__NULLROOM_TEST__.setGameScreenForTest(true));
  await frame.evaluate(el => el.contentWindow.document.querySelector('#startbtn').click());
  await expect.poll(() => frame.evaluate(el => el.contentWindow.__NULLROOM_TEST__.getFullState().state)).toBe('play');

  await page.evaluate(() => {
    document.body.tabIndex = 0;
    document.body.focus();
  });
  expect(await page.evaluate(() => document.activeElement === document.body)).toBe(true);

  const before = await frame.evaluate(el => el.contentWindow.__NULLROOM_TEST__.getFullState().player.x);
  await page.keyboard.down('ArrowRight');
  await expect.poll(() => frame.evaluate(el =>
    el.contentWindow.__NULLROOM_TEST__.getFullState().player.x
  ), { timeout: 5000 }).toBeGreaterThan(before + 5);

  await page.keyboard.up('ArrowRight');
  await expect.poll(() => frame.evaluate(el =>
    el.contentWindow.__NULLROOM_TEST__.getFullState().input.right
  )).toBe(false);
});

test('主世界控制台内的触控方向键能真实推动 iframe 小游戏角色', async ({ page }) => {
  await page.addInitScript(() => localStorage.setItem('nullroom_move_mode', 'dpad'));
  await page.goto('http://127.0.0.1:4173/index.html?autotest=1');
  const frame = page.locator('#gameFrame');
  await page.evaluate(() => {
    document.querySelector('#gameFrame').src = 'dark_ruins_v4.html?autotest=1';
  });
  await expect.poll(() => frame.evaluate(el => !!el.contentWindow.__NULLROOM_TEST__)).toBe(true);
  await page.evaluate(() => window.__NULLROOM_TEST__.setGameScreenForTest(true));
  await frame.evaluate(el => el.contentWindow.document.querySelector('#startbtn').click());
  await expect.poll(() => frame.evaluate(el => el.contentWindow.__NULLROOM_TEST__.getFullState().state)).toBe('play');

  const result = await frame.evaluate(el => {
    const win = el.contentWindow;
    const api = win.__NULLROOM_TEST__;
    const before = api.getFullState().player.x;
    const right = win.document.querySelector('#move [data-key="right"]');
    right.dispatchEvent(new PointerEvent('pointerdown', {
      bubbles: true, cancelable: true, pointerId: 41, pointerType: 'touch',
      isPrimary: true, button: 0, buttons: 1, clientX: 60, clientY: 60
    }));
    api.autoStep(60);
    const after = api.getFullState().player.x;
    right.dispatchEvent(new PointerEvent('pointerup', {
      bubbles: true, cancelable: true, pointerId: 41, pointerType: 'touch',
      isPrimary: true, button: 0, buttons: 0, clientX: 60, clientY: 60
    }));
    return { before, after, rightHeld: api.getFullState().input.right };
  });
  expect(result.after).toBeGreaterThan(result.before + 5);
  expect(result.rightHeld).toBe(false);
});

test('主世界控制台內的移動搖桿拖動能真實推動 iframe 小遊戲角色', async ({ page }) => {
  await page.addInitScript(() => localStorage.setItem('nullroom_move_mode', 'joystick'));
  await page.goto('http://127.0.0.1:4173/index.html?autotest=1');
  const frame = page.locator('#gameFrame');
  await page.evaluate(() => {
    document.querySelector('#gameFrame').src = 'dark_ruins_v4.html?autotest=1';
  });
  await expect.poll(() => frame.evaluate(el => !!el.contentWindow.__NULLROOM_TEST__)).toBe(true);
  await page.evaluate(() => window.__NULLROOM_TEST__.setGameScreenForTest(true));
  await frame.evaluate(el => el.contentWindow.document.querySelector('#startbtn').click());
  await expect.poll(() => frame.evaluate(el => el.contentWindow.__NULLROOM_TEST__.getFullState().state)).toBe('play');

  const result = await frame.evaluate(el => {
    const win = el.contentWindow;
    const api = win.__NULLROOM_TEST__;
    const joystick = win.document.querySelector('#moveJoystick');
    const box = joystick.getBoundingClientRect();
    const cx = box.left + box.width / 2, cy = box.top + box.height / 2;
    const before = api.getFullState().player.x;
    joystick.dispatchEvent(new PointerEvent('pointerdown', {
      bubbles: true, cancelable: true, pointerId: 42, pointerType: 'touch',
      isPrimary: true, button: 0, buttons: 1, clientX: cx, clientY: cy
    }));
    joystick.dispatchEvent(new PointerEvent('pointermove', {
      bubbles: true, cancelable: true, pointerId: 42, pointerType: 'touch',
      isPrimary: true, button: 0, buttons: 1, clientX: cx + 40, clientY: cy
    }));
    const held = api.getFullState().input.right;
    api.autoStep(60);
    const after = api.getFullState().player.x;
    joystick.dispatchEvent(new PointerEvent('pointerup', {
      bubbles: true, cancelable: true, pointerId: 42, pointerType: 'touch',
      isPrimary: true, button: 0, buttons: 0, clientX: cx + 40, clientY: cy
    }));
    return { before, after, held, released: api.getFullState().input.right === false };
  });
  expect(result.held).toBe(true);
  expect(result.after).toBeGreaterThan(result.before + 5);
  expect(result.released).toBe(true);
});

const { test, expect } = require('@playwright/test');
const BASE = 'http://127.0.0.1:4173';

test('第1至第5关地刺恢复贴地的6像素高度', async ({ page }) => {
  await page.goto(BASE + '/dark_ruins_v4.html?autotest=1');
  const results = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    return [1, 2, 3, 4, 5].map(level => {
      api.setLevel(level);
      const state = api.getFullState();
      return { level, spikes: state.spikeGeometry };
    });
  });
  for (const result of results) {
    expect(result.spikes.length, `第${result.level}关应保留地刺`).toBeGreaterThan(0);
    for (const spike of result.spikes) {
      expect(spike.height).toBe(6);
      expect(spike.top + spike.height).toBe(spike.groundY);
      expect(spike.top).toBe(145);
    }
  }
});

test('下劈仅第6关解锁，命中地刺后至少弹起三格', async ({ page }) => {
  await page.goto(BASE + '/dark_ruins_v4.html?autotest=1');
  const levelOne = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setLevel(1);
    return api.getFullState();
  });
  expect(levelOne.downSlashUnlocked).toBe(false);

  const levelSix = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setLevel(6);
    const state = api.getFullState();
    const spike = state.hazards[0];
    api.setPlayer({x:spike.x+2,y:spike.y-18,vy:4,on:false,atkCd:0,inv:0,downSlashTimer:0});
    api.input('downSlash',true);
    api.step(1);
    api.input('downSlash',false);
    return api.getFullState();
  });
  expect(levelSix.downSlashUnlocked).toBe(true);
  expect(levelSix.player.spikeBounceActive).toBe(true);
  expect(levelSix.player.vy).toBeLessThanOrEqual(-8.5);
});

test('第6关开局跑酷三选一仍正常显示', async ({ page }) => {
  await page.goto(BASE + '/dark_ruins_v4.html?autotest=1');
  const state = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setLevel(6);
    api.openParkourSelection();
    return api.getFullState();
  });
  expect(state.level).toBe(6);
  expect(state.state).toBe('parkour_select');
  expect(state.parkourSelectionMode).toBe('parkour');
  expect(state.parkourCardCount).toBe(3);
});

test('主世界电脑显示第六关入口与第三个摇杆选项', async ({ page }) => {
  await page.goto(BASE + '/index.html?autotest=1');
  await page.locator('#newGameBtn').click();
  await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setSave({
      dark_ruins_level5_complete: true,
      dark_ruins_level6_unlocked: true,
      dark_ruins_level: 6,
      dark_ruins_level5_unlocked: true,
      kitchen_fridge_event_seen: true
    });
    api.tryComputer();
  });
  const entry = page.locator('#actions button').filter({ hasText: '进入第六关' }).first();
  await expect(entry).toBeVisible();
  const buttons = page.locator('#actions button');
  await expect(buttons.filter({ hasText: '移动方式' })).toHaveCount(1);
  // The computer panel deliberately disables every option while its typewriter
  // text is playing. A real player can tap the text to reveal it immediately.
  await page.locator('#ptext').click();
  const moveModeOption = buttons.filter({ hasText: '移动方式' });
  await expect(moveModeOption).toBeEnabled();
  await moveModeOption.click();
  expect(await page.evaluate(() => localStorage.getItem('nullroom_move_mode'))).toBe('joystick');
  await entry.evaluate(el => el.click());
  const state = await page.evaluate(() => window.__NULLROOM_TEST__.getState());
  expect(state.gameScreen).toBe(true);
  expect(await page.locator('#gameFrame').getAttribute('src')).toContain('dark_ruins_v4.html');
});

test('时钟CG保留本地相对视频地址，并能检测播放到最后', async ({ page }) => {
  await page.goto(BASE + '/index.html?autotest=1');
  const result = await page.evaluate(() => {
    const video = document.querySelector('#clockCgVideo');
    let loads = 0;
    Object.defineProperty(video,'error',{configurable:true,value:null});
    Object.defineProperty(video,'networkState',{configurable:true,value:1});
    Object.defineProperty(video,'duration',{configurable:true,value:10});
    Object.defineProperty(video,'readyState',{configurable:true,value:4});
    let time = 0;
    Object.defineProperty(video,'currentTime',{configurable:true,get(){return time;},set(value){time=value;}});
    video.load = () => { loads++; };
    video.play = () => Promise.resolve();
    video.pause = () => {};
    let completed = false;
    const overlay = document.querySelector('#clockCg');
    // The production player now uses a direct <video src="..."> so there is no nested <source> node.
    const originalSource = video.getAttribute('src');
    // 通过真实事件入口触发播放，随后模拟 WebView 漏发 ended 的终点 timeupdate。
    window.__clockCgProbe = { get loads(){return loads;} };
    const api = window.__NULLROOM_TEST__;
    const finished = api.testClockCgEndFallback();
    return {loads, finished, completed:overlay.style.display==='none', originalSource};
  });
  expect(result.loads).toBeGreaterThan(0);
  expect(result.originalSource).toBe('clock_event_cg.mp4');
  expect(result.finished).toBe(true);
  expect(result.completed).toBe(true);
});


test('第三关时钟事件：完整对白、CG 播放到尾帧、后续对白与存档闭环', async ({ page }) => {
  await page.goto(BASE + '/index.html?autotest=1');
  await page.evaluate(() => {
    const video = document.querySelector('#clockCgVideo');
    let time = 0;
    Object.defineProperty(video, 'error', { configurable: true, value: null });
    Object.defineProperty(video, 'networkState', { configurable: true, value: 1 });
    Object.defineProperty(video, 'readyState', { configurable: true, value: 4 });
    Object.defineProperty(video, 'duration', { configurable: true, get: () => 10 });
    Object.defineProperty(video, 'currentTime', {
      configurable: true,
      get: () => time,
      set: value => { time = value; }
    });
    video.load = () => {};
    video.pause = () => {};
    // 用确定性的媒体结束事件模拟 WebView 播放到真实片长末尾；
    // playClockCG 仍走正式播放入口和 timeupdate 终点兜底。
    video.play = () => Promise.resolve();
    // Simulate the browser's native media completion event only after the
    // real CG overlay is visible. The independent timeupdate fallback is
    // covered by testClockCgEndFallback().
    window.__advanceClockCgToEndForTest = () => {
      time = 10;
      video.dispatchEvent(new Event('ended'));
    };
    window.__clockCgAssetReady = true;
  });

  const started = await page.evaluate(() => window.__NULLROOM_TEST__.startClockChapterEventForTest());
  expect(started).toBe(true);
  const next = page.locator('#actions button').first();
  await page.evaluate(() => document.querySelector('#actions button').click()); // 完成第一页打字
  await page.evaluate(() => document.querySelector('#actions button').click()); // 正式进入 CG
  await expect(page.locator('#clockCg')).toHaveCSS('display', 'flex', { timeout: 5000 });
  await page.evaluate(() => window.__advanceClockCgToEndForTest());
  await expect(page.locator('#clockCg')).toHaveCSS('display', 'none', { timeout: 5000 });
  await expect(page.locator('#panel')).toHaveCSS('display', 'block');

  // CG 结束后应回到第二段对白，依序推进剩余三段，不可跳过剧情或卡死。
  for (let i = 0; i < 4; i++) {
    await expect(next).toBeVisible();
    await page.evaluate(() => document.querySelector('#actions button').click()); // 完成当前段落打字
    await page.evaluate(() => document.querySelector('#actions button').click()); // 推进到下一段
  }
  await expect(next).toHaveText('关闭');
  const state = await page.evaluate(() => window.__NULLROOM_TEST__.getState());
  expect(state.save.clock_ch3_event_seen).toBe(true);
  expect(state.dialogueActive).toBe(false);
});

test('电脑选项必须等文字播放完毕才可点击，快速连点不会直接进入小游戏', async ({ page }) => {
  await page.goto(BASE + '/index.html?autotest=1');
  await page.locator('#newGameBtn').click();
  await page.evaluate(() => window.__NULLROOM_TEST__.tryComputer());

  const options = page.locator('#actions button');
  await expect(options.first()).toBeVisible();
  // 电脑正文仍在打字时，启动、移动方式和关闭选项全部锁定。
  await expect.poll(async () => options.count()).toBeGreaterThan(0);
  const initiallyDisabled = await options.evaluateAll(buttons => buttons.length > 0 && buttons.every(button => button.disabled));
  expect(initiallyDisabled).toBe(true);

  // 即使自动化再次触发电脑点击，也不能重建面板或提前启动游戏。
  await page.evaluate(() => window.__NULLROOM_TEST__.tryComputer());
  expect(await page.evaluate(() => window.__NULLROOM_TEST__.getState().gameScreen)).toBe(false);

  await expect.poll(async () => options.evaluateAll(buttons => buttons.every(button => !button.disabled)), { timeout: 10000 }).toBe(true);
  expect(await page.evaluate(() => window.__NULLROOM_TEST__.getState().gameScreen)).toBe(false);
  await options.first().click();
  expect(await page.evaluate(() => window.__NULLROOM_TEST__.getState().gameScreen)).toBe(true);
});

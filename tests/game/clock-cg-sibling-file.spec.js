const { test, expect } = require('@playwright/test');

test('主世界时钟 CG 从 index.html 同目录加载并可实际播放', async ({ page, request }) => {
  // 先验证视频资源确实与主程序一起由同一目录提供，而不是只检查 HTML 字符串。
  const response = await request.get('http://127.0.0.1:4173/clock_event_cg.mp4');
  expect(response.ok()).toBeTruthy();
  expect(response.headers()['content-type']).toContain('video/mp4');
  const bytes = await response.body();
  expect(bytes.length).toBeGreaterThan(10000);

  await page.goto('http://127.0.0.1:4173/index.html?autotest=1');
  const video = page.locator('#clockCgVideo');
  await expect(video).toHaveCount(1);
  const codecSupport = await video.evaluate(element => element.canPlayType('video/mp4; codecs="avc1.42C01F"'));
  expect(codecSupport, 'CI 的正式版 Chrome 必须支持该 MP4 的 H.264 编码，不能再静默跳过播放验证').not.toBe('');

  const result = await video.evaluate(async (element) => {
    const sourcePath = element.getAttribute('src');
    element.muted = true;
    element.preload = 'auto';

    await new Promise((resolve, reject) => {
      const timeout = setTimeout(() => reject(new Error(
        '视频元数据/可播放数据加载超时：' + (element.currentSrc || element.src)
      )), 15000);
      const ready = () => {
        clearTimeout(timeout);
        resolve();
      };
      element.addEventListener('canplay', ready, { once: true });
      element.addEventListener('error', () => {
        clearTimeout(timeout);
        reject(new Error('媒体错误码 ' + (element.error && element.error.code) +
          '，地址：' + (element.currentSrc || element.src)));
      }, { once: true });
      element.load();
    });

    await element.play();
    await new Promise((resolve, reject) => {
      const timeout = setTimeout(() => reject(new Error('视频未进入 playing 状态')), 5000);
      if (!element.paused) {
        clearTimeout(timeout);
        resolve();
        return;
      }
      element.addEventListener('playing', () => {
        clearTimeout(timeout);
        resolve();
      }, { once: true });
    });
    await new Promise(resolve => setTimeout(resolve, 300));

    const state = {
      sourcePath,
      currentSrc: element.currentSrc,
      duration: element.duration,
      currentTime: element.currentTime,
      readyState: element.readyState,
      errorCode: element.error ? element.error.code : 0
    };
    element.pause();
    return state;
  });

  expect(result.sourcePath).toBe('clock_event_cg.mp4');
  expect(result.currentSrc).toContain('/clock_event_cg.mp4');
  expect(result.duration).toBeGreaterThan(0);
  expect(result.currentTime).toBeGreaterThan(0);
  expect(result.readyState).toBeGreaterThanOrEqual(3);
  expect(result.errorCode).toBe(0);
});

test('主世界时钟 CG 在 file:// 本地文件模式下解析到同目录 MP4', async ({ page }) => {
  const fs = require('fs');
  const path = require('path');
  const { pathToFileURL } = require('url');
  const htmlPath = path.resolve(__dirname, '../../index.html');
  const mediaPath = path.resolve(__dirname, '../../clock_event_cg.mp4');
  expect(fs.existsSync(mediaPath)).toBeTruthy();

  await page.goto(pathToFileURL(htmlPath).href);
  const result = await page.locator('#clockCgVideo').evaluate(element => {
    element.load();
    return {
      baseURI: document.baseURI,
      sourceAttribute: element.getAttribute('src'),
      sourceURL: element.src,
      currentSrc: element.currentSrc
    };
  });

  expect(result.baseURI.startsWith('file:')).toBeTruthy();
  expect(result.sourceAttribute).toBe('clock_event_cg.mp4');
  expect(result.sourceURL.startsWith('file:')).toBeTruthy();
  expect(result.sourceURL).toContain('/clock_event_cg.mp4');
  expect(result.currentSrc.startsWith('file:')).toBeTruthy();
  expect(result.currentSrc).toContain('/clock_event_cg.mp4');
  expect(result.sourceAttribute).not.toContain('data:');
  expect(result.sourceURL).not.toContain('data:');
  const preload = await page.locator('#clockCgVideo').getAttribute('preload');
  expect(preload).toBe('none');
});

test('Android 本地文件读取受限时自动回退到内嵌 MP4', async ({ page }) => {
  await page.goto('http://127.0.0.1:4173/index.html?autotest=1');
  const fallbackActivated = await page.evaluate(() =>
    window.__NULLROOM_TEST__.testClockCgFileFallbackForTest()
  );
  expect(fallbackActivated).toBe(true);
});


test('第三关时钟 CG：用户手势内立即播放，并在缓冲、暂停和切后台后恢复', async ({ page }) => {
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  await page.goto('http://127.0.0.1:4173/index.html?autotest=1');
  await expect.poll(() => page.evaluate(() => !!window.__NULLROOM_TEST__)).toBe(true);

  await page.evaluate(() => {
    Object.defineProperty(HTMLMediaElement.prototype, 'readyState', {
      configurable: true,
      get() { return this.__mockReadyState ?? 0; }
    });
    Object.defineProperty(HTMLMediaElement.prototype, 'paused', {
      configurable: true,
      get() { return this.__mockPaused ?? true; }
    });
    Object.defineProperty(HTMLMediaElement.prototype, 'error', {
      configurable: true,
      get() { return null; }
    });
    Object.defineProperty(HTMLMediaElement.prototype, 'networkState', {
      configurable: true,
      get() { return 1; }
    });
    HTMLMediaElement.prototype.load = function () {};
    HTMLMediaElement.prototype.play = function () {
      this.__mockPlayCalls = (this.__mockPlayCalls || 0) + 1;
      this.__mockPaused = false;
      this.dispatchEvent(new Event('playing'));
      return Promise.resolve();
    };
    HTMLMediaElement.prototype.pause = function () {
      this.__mockPaused = true;
      this.dispatchEvent(new Event('pause'));
    };
    Object.defineProperty(document, 'hidden', {
      configurable: true,
      get() { return false; }
    });

    const video = document.querySelector('#clockCgVideo');
    video.__mockReadyState = 1;
    video.__mockPaused = true;
    window.__NULLROOM_TEST__.playClockCGForTest();
  });

  const initial = await page.evaluate(() => ({
    state: window.__NULLROOM_TEST__.getClockCGState(),
    playCalls: document.querySelector('#clockCgVideo').__mockPlayCalls || 0
  }));
  expect(initial.state.visible).toBe(true);
  expect(initial.state.src).toContain('clock_event_cg.mp4');
  expect(initial.state.src).toContain('_nr_clock_cg=');
  expect(initial.playCalls).toBe(1); // readyState 尚未就绪时，也必须在剧情点击手势内请求 play()

  await page.evaluate(() => {
    document.querySelector('#clockCgVideo').dispatchEvent(new Event('waiting'));
  });
  await expect(page.locator('#clockCgStatus')).toContainText('缓冲');

  await page.evaluate(() => {
    const video = document.querySelector('#clockCgVideo');
    video.__mockPaused = true;
    video.dispatchEvent(new Event('stalled'));
  });
  await expect.poll(() => page.evaluate(() => document.querySelector('#clockCgVideo').__mockPlayCalls || 0)).toBe(2);

  await page.evaluate(() => {
    const video = document.querySelector('#clockCgVideo');
    video.__mockPaused = true;
    video.dispatchEvent(new Event('pause'));
  });
  await expect.poll(() => page.evaluate(() => document.querySelector('#clockCgVideo').__mockPlayCalls || 0)).toBe(3);

  await page.evaluate(() => {
    const video = document.querySelector('#clockCgVideo');
    video.__mockPaused = true;
    video.dispatchEvent(new Event('canplay'));
  });
  await expect.poll(() => page.evaluate(() => document.querySelector('#clockCgVideo').__mockPlayCalls || 0)).toBe(4);

  await page.locator('#clockCg').click({ position: { x: 10, y: 10 } });
  expect((await page.evaluate(() => window.__NULLROOM_TEST__.getClockCGState())).visible).toBe(true);

  await page.evaluate(() => {
    document.querySelector('#clockCgVideo').dispatchEvent(new Event('ended'));
  });
  const finished = await page.evaluate(() => window.__NULLROOM_TEST__.getClockCGState());
  expect(finished.visible).toBe(false);
  expect(finished.completed).toBe(true);
  expect(errors).toEqual([]);
});

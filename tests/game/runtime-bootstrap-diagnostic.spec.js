const { test, expect } = require('@playwright/test');
const BASE = 'http://127.0.0.1:4173';

test('V4 游戏脚本在自动测试模式下必须完成初始化并暴露测试 API', async ({ page }) => {
  const pageErrors = [];
  const consoleErrors = [];
  page.on('pageerror', error => pageErrors.push(error.message));
  page.on('console', message => {
    if (message.type() === 'error') consoleErrors.push(message.text());
  });
  await page.goto(BASE + '/dark_ruins_v4.html?autotest=1');
  await page.waitForLoadState('load');
  const state = await page.evaluate(() => ({
    href: location.href,
    readyState: document.readyState,
    apiPresent: !!window.__NULLROOM_TEST__,
    apiKeys: window.__NULLROOM_TEST__ ? Object.keys(window.__NULLROOM_TEST__) : [],
    scripts: Array.from(document.scripts).map(s => ({src:s.src, type:s.type, ready:!!s.textContent})),
    title: document.title
  }));
  expect({state, pageErrors, consoleErrors}, 'V4 页面初始化诊断').toMatchObject({
    state: { apiPresent: true }
  });
});

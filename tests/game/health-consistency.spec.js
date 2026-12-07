const { test, expect } = require('@playwright/test');

test('生命值规则：第1至2关为5点，第3关起（含第6关）统一为6点', async ({ page }) => {
  await page.goto('http://127.0.0.1:4173/dark_ruins_v4.html?autotest=1');

  const results = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    return [1, 2, 3, 4, 5, 6].map(level => {
      api.setLevel(level);
      const state = api.getFullState();
      return { level, hp: state.player.hp, max: state.player.max };
    });
  });

  for (const result of results) {
    const expected = result.level >= 3 ? 6 : 5;
    expect(result.max, `第${result.level}关最大生命值`).toBe(expected);
    expect(result.hp, `第${result.level}关初始生命值`).toBe(expected);
  }
});

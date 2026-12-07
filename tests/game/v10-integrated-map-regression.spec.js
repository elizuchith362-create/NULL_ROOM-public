const { test, expect } = require('@playwright/test');
const fs = require('node:fs');
const path = require('node:path');

const root = path.join(__dirname, '..', '..');
const html = fs.readFileSync(path.join(root, 'dark_ruins_v4.html'), 'utf8');
const spec = JSON.parse(fs.readFileSync(
  path.join(root, 'DARK_RUINS_LEVEL6_MAP_V10_SECRET_EXPLORATION.json'),
  'utf8'
));

function readEmbeddedMap() {
  const match = html.match(/const V10_LEVEL6_MAP = JSON\.parse\(("(?:\\.|[^"\\])*")\);/);
  if (!match) throw new Error('dark_ruins_v4.html is missing its embedded V10_LEVEL6_MAP');
  return JSON.parse(JSON.parse(match[1]));
}

test('torch-baseline integrated map restores all canonical V10 platforms and decorations', () => {
  const embedded = readEmbeddedMap();

  for (const key of [
    'decorations', 'markers', 'hazards', 'pits',
    'arrowTraps', 'crushers', 'sections', 'enemies'
  ]) {
    expect(embedded[key], `embedded V10 ${key} must match the canonical map`).toEqual(spec[key]);
  }

  const expectedPlatforms = spec.platforms.map(({ x, y, w, h }) => ({ x, y, w, h }));

  expect(embedded.platforms).toHaveLength(105);
  expect(embedded.platforms.map(({ x, y, w, h }) => ({ x, y, w, h })))
    .toEqual(expectedPlatforms);
  expect(embedded.decorations).toHaveLength(124);
  expect(embedded.markers).toHaveLength(43);
  expect(embedded.hazards).toHaveLength(7);
  expect(embedded.arrowTraps).toHaveLength(6);
  expect(embedded.crushers).toHaveLength(4);

  const arena = embedded.platforms.find(p => p.role === 'boss-arena-floor');
  expect(arena).toMatchObject({ x: 620, y: -2260, w: 320, h: 48 });
  const archLedge = embedded.platforms.find(p => p.role === 'boss-arena-arch-ledge');
  expect(archLedge).toMatchObject({ x:710,y:-2265,w:140,h:8 });

  const topFloor = embedded.platforms.find(p => p.label === '五层观景室 · 顶层平台');
  expect(topFloor).toMatchObject({ x: 946, y: -2448, w: 132, h: 18 });
  expect(embedded.exit.y + embedded.exit.h).toBe(topFloor.y);
});

test('integrated level 6 runtime retains the real tower walls, five-floor tower structure and wide Boss arena floor', async ({ page }) => {
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  await page.goto('http://127.0.0.1:4173/dark_ruins_v4.html?autotest=1');
  const state = await page.evaluate(() => {
    const api = window.__NULLROOM_TEST__;
    api.setLevel(6);
    api.selectParkour('wallClimb');
    return api.getFullState();
  });

  // Climbing uses the two physical tower boundary walls, not five detached helper walls.
  expect(state.platforms.filter(p => p.role === 'tower-wall')).toHaveLength(2);
  expect(state.platforms.filter(p => p.role === 'tower-floor')).toHaveLength(6);
  expect(state.platforms.find(p => p.role === 'boss-arena-floor'))
    .toMatchObject({ x: 620, y: -2260, w: 320, h: 48 });
  expect(errors).toEqual([]);
});

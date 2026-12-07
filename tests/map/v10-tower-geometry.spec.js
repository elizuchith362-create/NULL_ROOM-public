const { test, expect } = require('@playwright/test');
const fs = require('node:fs');
const path = require('node:path');

const mapPath = path.join(
  __dirname,
  '..',
  '..',
  'DARK_RUINS_LEVEL6_MAP_V10_SECRET_EXPLORATION.json'
);
const map = JSON.parse(fs.readFileSync(mapPath, 'utf8'));

function horizontalOverlap(a, b) {
  return Math.min(a.x + a.w, b.x + b.w) - Math.max(a.x, b.x);
}

test.describe('DARK RUINS Level 6 V10 tower geometry preflight', () => {
  test('V10 map contains valid platform rectangles', () => {
    expect(map.level).toBe(6);
    expect(map.platforms).toHaveLength(104);

    for (const [index, platform] of map.platforms.entries()) {
      for (const key of ['x', 'y', 'w', 'h']) {
        expect(
          Number.isFinite(platform[key]),
          `platform ${index} has invalid ${key}`
        ).toBeTruthy();
      }
      expect(platform.w, `platform ${index} width`).toBeGreaterThan(0);
      expect(platform.h, `platform ${index} height`).toBeGreaterThan(0);
    }
  });

  test('tower entry and five main floors form an overlapping upward route', () => {
    const entry = map.platforms.find(p => p.label === '守望塔一层地面');
    const floors = map.platforms
      .filter(p => p.role === 'tower-floor' && p.label !== '守望塔一层地面' && /[一二三四五]层/.test(p.label || ''))
      .sort((a, b) => b.y - a.y);

    expect(entry, 'tower entry floor exists').toBeTruthy();
    expect(floors, 'five main tower floors exist').toHaveLength(5);

    const route = [entry, ...floors];
    const maxRiseFromBossTestPhysics = 68;
    const playerWidthFromBossTestPhysics = 10;

    for (let i = 0; i < route.length - 1; i++) {
      const lower = route[i];
      const upper = route[i + 1];
      const rise = lower.y - upper.y;
      const overlap = horizontalOverlap(lower, upper);

      expect(
        rise,
        `route segment ${i + 1} vertical rise should fit the 68px jump-height ceiling`
      ).toBeGreaterThan(0);
      expect(rise).toBeLessThanOrEqual(maxRiseFromBossTestPhysics);
      expect(
        overlap,
        `route segment ${i + 1} needs at least one player-width of horizontal overlap`
      ).toBeGreaterThanOrEqual(playerWidthFromBossTestPhysics);
    }
  });

  test('fixed exit meets the fifth-floor platform', () => {
    const topFloor = map.platforms.find(p => p.label === '五层观景室 · 顶层平台');

    expect(topFloor).toBeTruthy();
    expect(topFloor.h, '顶层出口下方必须有可见的实体地板厚度').toBeGreaterThanOrEqual(18);
    expect(map.exit).toEqual({ x: 1048, y: -2472, w: 18, h: 24 });
    expect(map.exit.y + map.exit.h).toBe(topFloor.y);
    expect(horizontalOverlap(topFloor, map.exit)).toBeGreaterThan(0);
  });
});

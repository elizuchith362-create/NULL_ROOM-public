const { test, expect } = require('@playwright/test');
const BASE = 'http://127.0.0.1:4173';

for (const runtime of ['V4', 'V10']) {
  test(runtime + '：铁誓冲刺结束后才启动 7 秒冷却，并在冷却期间恢复普通攻击', async ({ page }) => {
    const errors = [];
    page.on('pageerror', error => errors.push(error.message));
    const route = runtime === 'V10'
      ? '/DARK_RUINS_LEVEL6_V10_PLAYABLE_TEST.html?autotest=1'
      : '/dark_ruins_v4.html?autotest=1';
    await page.goto(BASE + route);

    const result = await page.evaluate(runtime => {
      const api = window.__NULLROOM_TEST__;
      if (runtime === 'V10') api.startV10Level6();
      else api.setLevel(6);

      if (!api.triggerBossIntro()) throw new Error('Boss 登场状态未能启动');
      api.step(121);

      const initial = api.getFullState();
      const floorIndex = initial.platformGeometry.findIndex(p => p.role === 'boss-arena-floor');
      if (floorIndex < 0) throw new Error('找不到命名竞技场地面');
      const floor = initial.platformGeometry[floorIndex];
      const bossX = floor.x + 100;
      const bossY = floor.y - 40;

      // 把玩家放在 Boss 近战范围内，强制结束一段短冲刺，检查之后是否切回普通攻击。
      api.placePlayerOnPlatformForAuditTest(floorIndex, bossX + 42);
      api.setBossState({
        x: bossX, y: bossY, dir: 1, state: 'dash', stateTimer: 0,
        dashMinX: floor.x + 18, dashMaxX: floor.x + floor.w - 56,
        dashDistance: 1, dashTravelled: 0, dashSpeed: 4,
        dashCooldown: 0, cooldown: 0, attackHit: false,
        dashBounces: 0, dashHitPlayer: false, staggerReason: ''
      });

      api.step(1);
      const immediatelyAfterDash = api.getBossState();
      api.step(19);
      const duringDashCooldown = api.getBossState();

      return {
        immediatelyAfterDash,
        duringDashCooldown,
        floor: { x: floor.x, w: floor.w },
        errors: api.getErrors()
      };
    }, runtime);

    expect(result.immediatelyAfterDash.state).toBe('stagger');
    expect(result.immediatelyAfterDash.dashCooldown).toBe(420);
    expect(result.immediatelyAfterDash.stateTimer).toBeLessThanOrEqual(18);
    expect(result.duringDashCooldown.dashCooldown).toBeGreaterThan(0);
    expect(result.duringDashCooldown.dashCooldown).toBeLessThan(420);
    expect(['shield_windup', 'hammer_windup']).toContain(result.duringDashCooldown.state);
    expect(result.errors.playerExists).toBe(true);
    expect(errors).toEqual([]);
  });
}

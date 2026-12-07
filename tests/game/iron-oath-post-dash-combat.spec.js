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

      const platforms = api.getPlatformAuditForTest();
      const floorIndex = platforms.findIndex(p => p.role === 'boss-arena-floor');
      if (floorIndex < 0) throw new Error('找不到命名竞技场地面');
      const floor = platforms[floorIndex];
      const bossX = floor.x + 100;
      const bossY = floor.y - 40;

      // 玩家先放在冲刺距离以内但超出近战距离：冷却期间 Boss 必须继续追击。
      api.placePlayerOnPlatformForAuditTest(floorIndex, bossX + 130);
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

      // 再把玩家放到贴身距离：Boss 应停止追击并开始普通盾击／重锤前摇。
      api.placePlayerOnPlatformForAuditTest(floorIndex, duringDashCooldown.x + 42);
      api.step(1);
      const afterChaseAttack = api.getBossState();

      return {
        immediatelyAfterDash,
        duringDashCooldown,
        afterChaseAttack,
        errors: api.getErrors()
      };
    }, runtime);

    expect(result.immediatelyAfterDash.state).toBe('stagger');
    expect(result.immediatelyAfterDash.dashCooldown).toBe(420);
    expect(result.immediatelyAfterDash.stateTimer).toBeLessThanOrEqual(18);
    expect(result.duringDashCooldown.dashCooldown).toBeGreaterThan(0);
    expect(result.duringDashCooldown.dashCooldown).toBeLessThan(420);
    expect(result.duringDashCooldown.state).toBe('approach');
    expect(result.duringDashCooldown.x).toBeGreaterThan(result.immediatelyAfterDash.x);
    expect(['shield_windup', 'hammer_windup']).toContain(result.afterChaseAttack.state);
    expect(result.afterChaseAttack.dashCooldown).toBeGreaterThan(0);
    expect(result.errors.playerExists).toBe(true);
    expect(errors).toEqual([]);
  });
}

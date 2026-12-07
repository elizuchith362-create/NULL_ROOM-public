const { test, expect } = require('@playwright/test');

const BASE = 'http://127.0.0.1:4173';

for (const runtime of ['V4', 'V10']) {
  test(runtime + '：第六关终点门必须等到铁誓被真正击败后才解锁', async ({ page }) => {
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

      // A living Boss must keep both the interaction and direct action locked.
      if (!api.triggerBossIntro()) throw new Error('Boss 登场状态未能启动');
      api.step(120);
      const lockedBefore = api.canUseExitForTest();
      const earlyActivation = api.activateExit();
      const stateAfterEarlyAttempt = api.getFullState().state;

      // Kill the actual Iron Oath through the test API, then advance the
      // real update that starts the post-battle aftermath and removes arena lock.
      if (!api.triggerBossReward()) throw new Error('铁誓未能进入死亡状态');
      api.step(1);

      const full = api.getFullState();
      const boss = full.boss || (full.enemies || []).find(enemy => enemy.type === 'ironOath');
      return {
        lockedBefore,
        earlyActivation,
        stateAfterEarlyAttempt,
        bossAlive: boss?.alive ?? false,
        bossHp: boss?.hp ?? null,
        bossIntroPlayed: full.bossIntroPlayed,
        bossRewardStarted: full.bossRewardStarted,
        bossArenaLocked: full.bossArenaLocked,
        aftermathState: full.state,
        unlockedAfterActualKill: api.canUseExitForTest()
      };
    }, runtime);

    expect(result.lockedBefore).toBe(false);
    expect(result.earlyActivation).toBe(false);
    expect(result.stateAfterEarlyAttempt).toBe('play');
    expect(result.bossAlive).toBe(false);
    expect(result.bossHp).toBe(0);
    expect(result.bossIntroPlayed).toBe(true);
    expect(result.bossRewardStarted).toBe(true);
    expect(result.bossArenaLocked).toBe(false);
    expect(result.aftermathState).toBe('boss_aftermath');
    expect(result.unlockedAfterActualKill).toBe(true);
    expect(errors).toEqual([]);
  });
}

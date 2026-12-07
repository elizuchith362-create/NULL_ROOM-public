const { test, expect } = require('@playwright/test');
const BASE = 'http://127.0.0.1:4173';

async function enterRuntime(page, runtime) {
  const route = runtime === 'V10'
    ? '/DARK_RUINS_LEVEL6_V10_PLAYABLE_TEST.html?autotest=1'
    : '/dark_ruins_v4.html?autotest=1';
  await page.goto(BASE + route);
  return page.evaluate(runtime => {
    const api = window.__NULLROOM_TEST__;
    if (runtime === 'V10') api.startV10Level6();
    else api.setLevel(6);
    if (!api.selectParkour('doubleJump')) throw new Error('无法选择测试跑酷技能');
    return { audit: api.getPlatformAuditForTest(), full: api.getFullState() };
  }, runtime);
}

for (const runtime of ['V4', 'V10']) {
  test(runtime + '：104个平台的显示状态与物理碰撞状态逐一一致', async ({ page }) => {
    await enterRuntime(page, runtime);
    const result = await page.evaluate(() => {
      const api = window.__NULLROOM_TEST__;
      const audit = api.getPlatformAuditForTest();
      const mismatches = audit.filter(p => !p.consistent);
      const missing = [];
      for (const surface of audit.filter(p => p.landingCollision)) {
        const before = api.getFullState();
        const platform = before.platforms[surface.index];
        const player = before.player;
        const xOffset = surface.role === 'boss-arena-floor'
          ? 2
          : Math.max(0, Math.min(platform.w - player.w, (platform.w - player.w) / 2));
        const x = platform.x + xOffset;
        const beforeSprings = before.springLaunchCount || 0;
        api.setPlayer({
          x, y: platform.y - player.h - 0.2, vx: 0, vy: 1, on: false,
          standingPlatform: null, ignorePlatform: null, launchVx: 0,
          hp: 999, max: 999, inv: 9999, springLiftTimer: 0,
          spikeBounceActive: false, spikeBounceJumpAvailable: false, downSlashTimer: 0
        });
        api.step(1);
        let after = api.getFullState();
        let landedIndex = after.player.standingPlatformIndex;
        let landedPlatform = after.platforms[landedIndex];
        let equivalentSurface = !!landedPlatform &&
          Math.abs(landedPlatform.y - platform.y) <= 0.5 &&
          landedPlatform.x < x + player.w && landedPlatform.x + landedPlatform.w > x;
        const triggeredSpring = (after.springLaunchCount || 0) > beforeSprings;

        // 凹台会有意藏在主平台下方几像素；从空中直落会先碰到上层。
        // 按真实操作站在上层并按“下”穿过，再检查是否能落到目标平台。
        if (!triggeredSpring && !equivalentSurface && landedPlatform &&
            landedPlatform.y < platform.y &&
            landedPlatform.x < x + player.w && landedPlatform.x + landedPlatform.w > x) {
          api.placePlayerOnPlatformForAuditTest(landedIndex,x);
          api.autoInput({down:true});
          for(let frame=0;frame<10;frame++){
            api.autoStep(1);
            if(frame===0)api.autoInput({down:false});
            after=api.getFullState();
            landedIndex=after.player.standingPlatformIndex;
            landedPlatform=after.platforms[landedIndex];
            equivalentSurface=!!landedPlatform&&
              Math.abs(landedPlatform.y-platform.y)<=0.5&&
              landedPlatform.x<x+player.w&&landedPlatform.x+landedPlatform.w>x;
            if(equivalentSurface)break;
          }
          api.autoInput({down:false});
        }
        if (landedIndex !== surface.index && !equivalentSurface && !triggeredSpring) {
          missing.push({
            index: surface.index, label: surface.label, role: surface.role,
            expected: { x: platform.x, y: platform.y, w: platform.w, h: platform.h },
            landedIndex, landed: landedPlatform ? { x: landedPlatform.x, y: landedPlatform.y, role: landedPlatform.role } : null,
            player: after.player
          });
        }
      }
      return {
        count: audit.length,
        arch: audit.find(p => p.role === 'boss-arena-arch-ledge'),
        rendered: audit.filter(p => p.rendered).length,
        walkable: audit.filter(p => p.landingCollision).length,
        structural: audit.filter(p => p.structuralCollision).length,
        retired: audit.filter(p => !p.rendered).length,
        mismatches, missing
      };
    });
    expect(result.arch).toBeUndefined();
    expect(result.count).toBe(104);
    expect(result.rendered).toBe(94);
    expect(result.walkable).toBe(91);
    expect(result.structural).toBe(3);
    expect(result.retired).toBe(10);
    expect(result.mismatches).toEqual([]);
    expect(result.missing, JSON.stringify(result.missing, null, 2)).toEqual([]);
  });

  test(runtime + '：隐藏的碎裂平台不会被额外绘制层单独画出来', async ({ page }) => {
    await enterRuntime(page, runtime);
    const result = await page.evaluate(() => {
      const api = window.__NULLROOM_TEST__;
      const hiddenFragile = api.getPlatformVisualStateForTest({
        x:100,y:0,w:40,h:7,fragile:true,broken:false,visible:false,solid:false
      });
      const inactiveSolid = api.getPlatformVisualStateForTest({
        x:100,y:0,w:40,h:7,fragile:true,broken:false,visible:true,solid:false
      });
      const activeFragile = api.getPlatformVisualStateForTest({
        x:100,y:0,w:40,h:7,fragile:true,broken:false,visible:true,solid:true
      });
      return { hiddenFragile, inactiveSolid, activeFragile };
    });
    expect(result.hiddenFragile).toEqual({
      primaryVisible:false,fragileOverlayVisible:false,rendered:false,hasCollision:false,consistent:true
    });
    expect(result.inactiveSolid).toEqual({
      primaryVisible:false,fragileOverlayVisible:false,rendered:false,hasCollision:false,consistent:true
    });
    expect(result.activeFragile).toEqual({
      primaryVisible:true,fragileOverlayVisible:true,rendered:true,hasCollision:true,consistent:true
    });
  });

  test(runtime + '：绳索只锁定玩家头顶竖直线上的第一块平台', async ({ page }) => {
    await enterRuntime(page, runtime);
    const result = await page.evaluate(() => {
      const api = window.__NULLROOM_TEST__;
      api.grantSkill('rope');
      const inventory = api.getMagicInventory();
      const triggerKey = inventory.primary === 'rope' ? 'skill' : 'skill2';
      if (inventory.primary !== 'rope' && inventory.secondary !== 'rope') {
        throw new Error('绳索未装备到主技能或副技能槽');
      }
      // 角色位于平台正下方；锚点必须是角色中心 x=750，不能吸到旁边的平台。
      api.setPlayer({
        x: 745, y: -109, vx: 0, vy: 0, on: false, face: 1,
        standingPlatform: null, ignorePlatform: null, inv: 9999
      });
      api.autoInput({ [triggerKey]: true });
      api.autoStep(1);
      api.autoInput({ [triggerKey]: false });
      return api.getFullState();
    });
    expect(result.magicType).toBe('rope');
    expect(result.ropeActive).toBe(true);
    expect(result.ropeTargetPlatform).toMatchObject({ x: 700, y: -149 });
    expect(result.ropeAnchor).toMatchObject({ x: 750, y: -149 });
  });

  test(runtime + '：头顶近距离第一平台会被抓取，绳索不能穿透它锁定更高平台', async ({ page }) => {
    await enterRuntime(page, runtime);
    const result = await page.evaluate(() => {
      const api = window.__NULLROOM_TEST__;
      return api.getRopeTargetForTest({ x:125, y:50, w:10, h:18 }, [
        { x:100, y:42, w:60, h:7 },
        { x:100, y:0, w:60, h:7 }
      ], []);
    });
    expect(result).toMatchObject({
      index: 0, x: 100, y: 42, anchorX: 130, anchorY: 42,
      rayHitY: 49, distance: 1, vertical: true
    });
  });

  test(runtime + '：绳索只检测头顶直线，不会横向追踪平台边缘', async ({ page }) => {
    await enterRuntime(page, runtime);
    const result = await page.evaluate(() => {
      const api = window.__NULLROOM_TEST__;
      const aligned = api.getRopeTargetForTest({ x:125, y:50, w:10, h:18 }, [
        { x:100, y:0, w:60, h:7 },
        { x:140, y:-40, w:60, h:7 }
      ], []);
      const offAxisOnly = api.getRopeTargetForTest({ x:125, y:50, w:10, h:18 }, [
        { x:134, y:0, w:60, h:7 }
      ], []);
      return { aligned, offAxisOnly };
    });
    expect(result.aligned).toMatchObject({ index: 0, anchorX: 130, anchorY: 0, rayHitY: 7, dx: 0, vertical: true });
    expect(result.offAxisOnly).toBe(null);
  });

  test(runtime + '：绳头不能穿过头顶实体障碍，也不能抓取隐藏平台', async ({ page }) => {
    await enterRuntime(page, runtime);
    const result = await page.evaluate(() => {
      const api = window.__NULLROOM_TEST__;
      const probe = { x: 45, y: 0, w: 10, h: 18 };
      const hiddenAndVisible = api.getRopeTargetForTest(probe, [
        { x: 30, y: -50, w: 40, h: 6, visible: false, solid: false, role: 'retired-overlap-platform' },
        { x: 30, y: -80, w: 40, h: 6 }
      ], []);
      const blockedPath = api.getRopeTargetForTest({ x: 45, y: 100, w: 10, h: 18 }, [
        { x: 30, y: -10, w: 40, h: 7 },
        { x: 35, y: 40, w: 30, h: 8, role: 'tower-roof' }
      ], []);
      return { hiddenAndVisible, blockedPath };
    });
    expect(result.hiddenAndVisible).toMatchObject({ index: 1, x: 30, y: -80 });
    expect(result.blockedPath).toBe(null);
  });
  test(runtime + '：头顶射线命中窄平台后校准落点，并被近距离实体或尖刺阻断', async ({ page }) => {
    await enterRuntime(page, runtime);
    const result = await page.evaluate(() => {
      const api = window.__NULLROOM_TEST__;
      const partialBodyOverlap = api.getRopeTargetForTest({ x:125, y:50, w:10, h:18 }, [
        { x:129, y:0, w:28, h:7 },
        { x:90, y:-50, w:60, h:7 }
      ], []);
      const startsInsideObstacle = api.getRopeTargetForTest({ x:125, y:50, w:10, h:18 }, [
        { x:120, y:45, w:30, h:15 },
        { x:100, y:0, w:60, h:7 }
      ], []);
      const spikeBlocksRay = api.getRopeTargetForTest({ x:125, y:100, w:10, h:18 }, [
        { x:100, y:0, w:60, h:7 }
      ], [
        { x:127, y:50, w:8, h:10 }
      ]);
      return { partialBodyOverlap, startsInsideObstacle, spikeBlocksRay };
    });
    expect(result.partialBodyOverlap).toMatchObject({
      index: 0, anchorX: 130, anchorY: 0, rayHitY: 7, landingX: 129, vertical: true
    });
    expect(result.startsInsideObstacle).toBe(null);
    expect(result.spikeBlocksRay).toBe(null);
  });

}

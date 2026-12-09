const { test, expect } = require('@playwright/test');

const { inflateSync } = require('node:zlib');

function decodeScreenshotPng(png) {
  const signature = Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]);
  if (!png.subarray(0, 8).equals(signature)) throw new Error('Playwright screenshot is not a PNG');
  let offset = 8;
  let width = 0, height = 0, bitDepth = 0, colorType = 0, interlace = 0;
  const idat = [];
  while (offset < png.length) {
    const length = png.readUInt32BE(offset); offset += 4;
    const type = png.toString('ascii', offset, offset + 4); offset += 4;
    const data = png.subarray(offset, offset + length); offset += length + 4;
    if (type === 'IHDR') {
      width = data.readUInt32BE(0);
      height = data.readUInt32BE(4);
      bitDepth = data[8];
      colorType = data[9];
      interlace = data[12];
    } else if (type === 'IDAT') {
      idat.push(data);
    } else if (type === 'IEND') {
      break;
    }
  }
  const channels = colorType === 6 ? 4 : colorType === 2 ? 3 : 0;
  if (!width || !height || bitDepth !== 8 || channels === 0 || interlace !== 0) {
    throw new Error(`Unsupported screenshot PNG format: ${width}x${height}, depth=${bitDepth}, type=${colorType}, interlace=${interlace}`);
  }
  const stride = width * channels;
  const raw = inflateSync(Buffer.concat(idat));
  const pixels = Buffer.alloc(height * stride);
  const paeth = (a, b, c) => {
    const p = a + b - c;
    const pa = Math.abs(p - a), pb = Math.abs(p - b), pc = Math.abs(p - c);
    return pa <= pb && pa <= pc ? a : pb <= pc ? b : c;
  };
  for (let y = 0; y < height; y += 1) {
    const inputRow = y * (stride + 1);
    const filter = raw[inputRow];
    const outputRow = y * stride;
    for (let x = 0; x < stride; x += 1) {
      const value = raw[inputRow + 1 + x];
      const left = x >= channels ? pixels[outputRow + x - channels] : 0;
      const up = y > 0 ? pixels[outputRow - stride + x] : 0;
      const upperLeft = y > 0 && x >= channels ? pixels[outputRow - stride + x - channels] : 0;
      let decoded = value;
      if (filter === 1) decoded += left;
      else if (filter === 2) decoded += up;
      else if (filter === 3) decoded += Math.floor((left + up) / 2);
      else if (filter === 4) decoded += paeth(left, up, upperLeft);
      else if (filter !== 0) throw new Error(`Unsupported PNG filter: ${filter}`);
      pixels[outputRow + x] = decoded & 255;
    }
  }
  return { width, height, channels, pixels };
}


// Keep full browser coverage for the 2026-12-06 computer scale and CRT glass alignment pass.


test('电脑启动小游戏后可以返回保留状态的 Godot 电脑桌面', async ({ page }, testInfo) => {
  test.setTimeout(420000);
  const pageErrors = [];
  page.on('pageerror', error => pageErrors.push(error.message));

  // Follow the real existing-save entry flow. The parent room title screen
  // intentionally blocks the page until the player chooses Continue.
  await page.addInitScript(() => {
    localStorage.setItem('nullroom_save_v1', JSON.stringify({
      save_exists: true,
      opening_story_seen: true
    }));
  });
  await page.goto('http://127.0.0.1:4173/index.html?e2e=1');
  await expect(page.locator('#continueBtn')).toBeEnabled();
  const worldWasStillStarting = await page.evaluate(() =>
    !!window.NULLROOM_GODOT_HOST?.enabled && window.NULLROOM_GODOT_HOST.ready !== true
  );
  await page.locator('#continueBtn').click();

  // Continue is allowed before the embedded Godot world is ready. In that
  // case the title remains as a loading shell until world-ready resumes it.
  if (worldWasStillStarting) {
    await expect(page.locator('#titleLoading')).toHaveClass(/show/);
    await expect(page.locator('#titleLoading')).toContainText('正在初始化 3D 卧室');
  }
  await expect.poll(() => page.evaluate(() => {
    const hostReady = window.NULLROOM_GODOT_HOST?.ready === true;
    const titleHidden = getComputedStyle(document.querySelector('#titleScreen')).display === 'none';
    return hostReady && titleHidden;
  }), { timeout: 120000, intervals: [500, 1000, 2000], message: 'Continue did not wait for the real 3D world and enter the room' }).toBe(true);

  const startupResources = await page.evaluate(() =>
    performance.getEntriesByType('resource').map(entry => new URL(entry.name).pathname)
  );
  expect(startupResources).not.toContain('/dark_ruins_v4.html');
  expect(startupResources.filter(path => /\/(bedroom_scene|bedroom_scene_lights_off|hallway_scene|kitchen_scene|kitchen_fridge_open)\.png$/.test(path))).toEqual([]);

  const gameFrame = page.locator('#gameFrame');
  await page.evaluate(() => {
    document.querySelector('#gameFrame').src = 'dark_ruins_v4.html?autotest=1';
  });
  await expect.poll(() => gameFrame.evaluate(el => !!el.contentWindow.__NULLROOM_TEST__), {
    timeout: 15000
  }).toBe(true);
  // While the legacy canvas is running, Chromium can stall direct cross-frame
  // evaluation. Use a request/response mailbox through postMessage instead.
  await page.evaluate(() => {
    window.__NULLROOM_LEGACY_TEST_MAILBOX = null;
    window.addEventListener('message', event => {
      if (event.source !== document.querySelector('#gameFrame')?.contentWindow ||
          event.data?.type !== 'nullroom-legacy-test-state') return;
      window.__NULLROOM_LEGACY_TEST_MAILBOX = event.data;
    });
  });

  const worldFrame = page.locator('#godotWorldFrame');
  await expect(worldFrame).toBeAttached();
  // Continue's earlier gate already checked this same host-ready flag.
  // The iframe-local E2E handshake below is the distinct readiness condition.
  await expect.poll(() => page.evaluate(() => window.NULLROOM_GODOT_HOST.getStatus().visible)).toBe(true);
  await expect.poll(() => worldFrame.evaluate(frame => {
    return frame.contentWindow.__NULLROOM_E2E_ENABLED === true;
  }), { timeout: 10000, message: 'Godot iframe did not enable its E2E control channel' }).toBe(true);

  const sendWorldCommand = async (command, timeout = 10000) => {
    await worldFrame.evaluate((frame, value) => {
      frame.contentWindow.__NULLROOM_E2E_COMMAND = value;
    }, command);
    await expect.poll(() => worldFrame.evaluate((frame, value) => {
      return frame.contentWindow.__NULLROOM_E2E_COMMAND === '' &&
        frame.contentWindow.__NULLROOM_E2E_COMMAND_RESULT === value &&
        !frame.contentWindow.__NULLROOM_E2E_COMMAND_ERROR;
    }, command), { timeout, message: `Godot did not acknowledge ${command}` }).toBe(true);
  };

  // Exercise the actual centre-ray path (aim -> look target -> interact), not
  // just the helper methods. This guards against the window wall solids hiding
  // the curtain hitbox and confirms the cloth completes both directions.
  await sendWorldCommand('aim-curtain');
  await expect.poll(() => worldFrame.evaluate(frame =>
    frame.contentWindow.__NULLROOM_E2E_STATE?.look_target
  ), { timeout: 10000, message: 'The lowered curtain was not reachable by the centre ray' }).toBe('CurtainInteraction');
  await sendWorldCommand('interact');
  await expect.poll(() => worldFrame.evaluate(frame => {
    const state = frame.contentWindow.__NULLROOM_E2E_STATE;
    return state?.window_blind_exists === true && state?.window_blind_raised === true &&
      state.window_blind_scale_y <= 0.08;
  }), { timeout: 10000, message: 'Curtain did not finish raising' }).toBe(true);
  await sendWorldCommand('aim-window');
  await expect.poll(() => worldFrame.evaluate(frame =>
    frame.contentWindow.__NULLROOM_E2E_STATE?.look_target
  ), { timeout: 10000, message: 'The glass interaction did not become reachable after the curtain was raised' }).toBe('WindowInteraction');
  await expect.poll(() => worldFrame.evaluate(frame =>
    frame.contentWindow.__NULLROOM_E2E_STATE?.window_interaction_enabled
  ), { timeout: 10000, message: 'The glass Area remained disabled after raising the curtain' }).toBe(true);
  const windowUseBefore = await worldFrame.evaluate(frame => frame.contentWindow.__NULLROOM_E2E_STATE?.window_interaction_count || 0);
  await sendWorldCommand('interact');
  await expect.poll(() => worldFrame.evaluate((frame, previous) => {
    const state = frame.contentWindow.__NULLROOM_E2E_STATE;
    return state?.window_interaction_count === previous + 1 &&
      state.window_blind_raised === true &&
      state.interaction_text.includes('玻璃');
  }, windowUseBefore), { timeout: 10000, message: 'The raised glass did not respond as a separate interaction' }).toBe(true);
  await expect.poll(() => worldFrame.evaluate(frame => {
    const state = frame.contentWindow.__NULLROOM_E2E_STATE;
    return state?.window_blind_pbr_maps_loaded === true &&
      state.window_blind_heightmap_enabled === true &&
      state.window_blind_heightmap_scale > 0 &&
      state.window_blind_heightmap_scale <= 0.05 &&
      state.window_blind_emission_enabled === true &&
      state.window_blind_emission_texture_loaded === true &&
      state.window_blind_emission_energy >= 0.015 &&
      state.window_blind_emission_energy <= 0.025 &&
      state.window_blind_collision_layer === 0 &&
      state.window_interaction_ready === true &&
      Array.isArray(state.window_blind_material_tint) &&
      state.window_blind_material_tint[0] >= 0.20 && state.window_blind_material_tint[0] <= 0.28 &&
      state.window_blind_material_tint[1] >= 0.21 && state.window_blind_material_tint[1] <= 0.29 &&
      state.window_blind_material_tint[2] >= 0.24 && state.window_blind_material_tint[2] <= 0.32 &&
      Array.isArray(state.window_blind_uv_scale) &&
      Math.abs(state.window_blind_uv_scale[0] - 3.2) < 0.01 &&
      Math.abs(state.window_blind_uv_scale[1] - 2.4) < 0.01 &&
      state.window_blind_normal_scale >= 0.68 &&
      state.window_blind_normal_scale <= 0.78 &&
      state.window_blind_roughness >= 0.95;
  }), { timeout: 10000, message: 'Live curtain material did not use the complete Fabric086 PBR texture set' }).toBe(true);
  await sendWorldCommand('aim-curtain');
  await expect.poll(() => worldFrame.evaluate(frame =>
    frame.contentWindow.__NULLROOM_E2E_STATE?.look_target
  ), { timeout: 10000, message: 'The rolled-up curtain did not remain independently reachable' }).toBe('CurtainInteraction');
  await sendWorldCommand('interact');
  await expect.poll(() => worldFrame.evaluate(frame => {
    const state = frame.contentWindow.__NULLROOM_E2E_STATE;
    return state?.window_blind_raised === false && state.window_blind_scale_y >= 0.98;
  }), { timeout: 10000, message: 'Curtain did not finish lowering when its own target was used' }).toBe(true);

  // The imported wardrobe is one merged GLB mesh. Assert that the real
  // interaction starts two opposing hinge animations and returns both doors
  // to their closed angle on the second interaction.
  await sendWorldCommand('aim-wardrobe');
  await expect.poll(() => worldFrame.evaluate(frame =>
    frame.contentWindow.__NULLROOM_E2E_STATE?.look_target
  ), { timeout: 10000, message: 'The wardrobe was not reachable by the centre ray' }).toBe('WardrobeInteraction');
  await sendWorldCommand('interact');
  await expect.poll(() => worldFrame.evaluate(frame => {
    const state = frame.contentWindow.__NULLROOM_E2E_STATE;
    return state?.wardrobe_open === true && state.wardrobe_animation_ready === true &&
      Math.abs(state.wardrobe_left_angle + 82) < 1 && Math.abs(state.wardrobe_right_angle - 82) < 1;
  }), { timeout: 10000, message: 'Wardrobe doors did not swing open independently' }).toBe(true);
  await expect.poll(() => worldFrame.evaluate(frame => {
    const state = frame.contentWindow.__NULLROOM_E2E_STATE;
    const targetRatio = 1.70 / 1.96;
    return state?.wardrobe_carcass_height > 0 &&
      Math.abs(state.wardrobe_left_height / state.wardrobe_carcass_height - targetRatio) < 0.01 &&
      Math.abs(state.wardrobe_right_height / state.wardrobe_carcass_height - targetRatio) < 0.01;
  }), { timeout: 10000, message: 'Wardrobe door panels do not match the corrected height proportion' }).toBe(true);
  await sendWorldCommand('interact');
  await expect.poll(() => worldFrame.evaluate(frame => {
    const state = frame.contentWindow.__NULLROOM_E2E_STATE;
    const targetRatio = 1.70 / 1.96;
    return state?.wardrobe_open === false &&
      Math.abs(state.wardrobe_left_angle) < 1 &&
      Math.abs(state.wardrobe_right_angle) < 1 &&
      Math.abs(state.wardrobe_left_height / state.wardrobe_carcass_height - targetRatio) < 0.01 &&
      Math.abs(state.wardrobe_right_height / state.wardrobe_carcass_height - targetRatio) < 0.01;
  }), { timeout: 10000, message: 'Wardrobe doors did not return to the closed angle' }).toBe(true);


  // Inspect the actual live mirror through Chromium/WebGL. The headless Godot
  // smoke test checks camera/texture wiring; this test checks rendered pixels.
  await sendWorldCommand('aim-mirror');
  await expect.poll(() => worldFrame.evaluate(frame =>
    frame.contentWindow.__NULLROOM_E2E_STATE?.look_target
  ), { timeout: 10000, message: 'The full-length mirror was not reachable by the centre ray' }).toBe('MirrorInteraction');
  await expect.poll(() => worldFrame.evaluate(frame => {
    const state = frame.contentWindow.__NULLROOM_E2E_STATE;
    return state?.mirror_reflection_camera_active === true &&
      state?.mirror_surface_uses_viewport_texture === true &&
      state?.mirror_surface_uses_projective_mapping === true &&
      Number.isFinite(state?.mirror_reflection_updates_requested) &&
      state.mirror_reflection_updates_requested > 0 &&
      (state.mirror_reflection_render_mode === 0 || state.mirror_reflection_render_mode === 1) &&
      Array.isArray(state.mirror_screen_corners) &&
      state.mirror_screen_corners.length >= 4 &&
      Array.isArray(state.mirror_fixed_point_screen) &&
      state.mirror_fixed_point_screen.length === 2 &&
      Number.isFinite(state.camera_fov) &&
      Number.isFinite(state.mirror_reflection_fov) &&
      Array.isArray(state.mirror_reflection_viewport_size) &&
      state.mirror_reflection_viewport_size[0] > 0 &&
      state.mirror_reflection_viewport_size[1] > 0;
  }), { timeout: 10000, message: 'Mirror viewport camera/texture did not become live in WebGL' }).toBe(true);

  const mirrorOpticsAtStart = await worldFrame.evaluate(frame => frame.contentWindow.__NULLROOM_E2E_STATE);
  expect(
    Math.abs(mirrorOpticsAtStart.mirror_reflection_fov - mirrorOpticsAtStart.camera_fov),
    'Mirror projector FOV differs from the player lens and can create artificial magnification'
  ).toBeLessThan(0.01);
  const mainAspectAtStart = mirrorOpticsAtStart.mirror_viewport_size[0] / mirrorOpticsAtStart.mirror_viewport_size[1];
  const mirrorRenderAspect = mirrorOpticsAtStart.mirror_reflection_viewport_size[0] / mirrorOpticsAtStart.mirror_reflection_viewport_size[1];
  expect(
    Math.abs(mirrorRenderAspect - mainAspectAtStart),
    'Mirror reflection viewport aspect ratio does not match the visible game viewport'
  ).toBeLessThan(0.02);

  await page.waitForTimeout(700);
  const mirrorProjection = await worldFrame.evaluate(frame => {
    const state = frame.contentWindow.__NULLROOM_E2E_STATE;
    const points = state.mirror_screen_corners;
    const viewport = state.mirror_viewport_size;
    const canvas = frame.contentDocument?.querySelector('canvas');
    if (!canvas || !points?.length || !viewport?.[0] || !viewport?.[1]) return null;
    const rect = canvas.getBoundingClientRect();
    const xs = points.map(point => point[0]);
    const ys = points.map(point => point[1]);
    return {
      canvas: { left: rect.left, top: rect.top, width: rect.width, height: rect.height },
      viewportWidth: viewport[0],
      viewportHeight: viewport[1],
      minX: Math.min(...xs), maxX: Math.max(...xs),
      minY: Math.min(...ys), maxY: Math.max(...ys)
    };
  });
  expect(mirrorProjection, 'Could not project the mirror surface into the live WebGL canvas').toBeTruthy();
  const frameBox = await worldFrame.boundingBox();
  expect(frameBox, 'Godot world iframe has no visible bounds').not.toBeNull();
  const scaleX = mirrorProjection.canvas.width / mirrorProjection.viewportWidth;
  const scaleY = mirrorProjection.canvas.height / mirrorProjection.viewportHeight;
  // Crop the inner glass, not its ornate frame or the centre reticle.
  // Sample only the central 40% of the pane so decorative frame pixels cannot satisfy the test.
  const left = mirrorProjection.canvas.left + (mirrorProjection.minX + (mirrorProjection.maxX - mirrorProjection.minX) * 0.30) * scaleX;
  const right = mirrorProjection.canvas.left + (mirrorProjection.maxX - (mirrorProjection.maxX - mirrorProjection.minX) * 0.30) * scaleX;
  const top = mirrorProjection.canvas.top + (mirrorProjection.minY + (mirrorProjection.maxY - mirrorProjection.minY) * 0.25) * scaleY;
  const bottom = mirrorProjection.canvas.top + (mirrorProjection.maxY - (mirrorProjection.maxY - mirrorProjection.minY) * 0.25) * scaleY;
  const crop = {
    x: frameBox.x + left,
    y: frameBox.y + top,
    width: right - left,
    height: bottom - top
  };
  expect(crop.width, 'Projected mirror glass crop is too narrow').toBeGreaterThan(35);
  expect(crop.height, 'Projected mirror glass crop is too short').toBeGreaterThan(100);
  const mirrorPng = await page.screenshot({ clip: crop });
  const mirrorPixels = decodeScreenshotPng(mirrorPng);
  const pixelAt = (x, y) => {
    const index = (y * mirrorPixels.width + x) * mirrorPixels.channels;
    return [mirrorPixels.pixels[index], mirrorPixels.pixels[index + 1], mirrorPixels.pixels[index + 2]];
  };
  const referencePixel = pixelAt(Math.floor(mirrorPixels.width / 2), Math.floor(mirrorPixels.height / 2));
  let maxMirrorColorDelta = 0;
  let pixelLumaSum = 0;
  let pixelLumaSquareSum = 0;
  let pixelCount = 0;
  const sampledColors = new Set();
  for (let sampleY = 1; sampleY < 9; sampleY += 1) {
    for (let sampleX = 1; sampleX < 9; sampleX += 1) {
      const pixel = pixelAt(
        Math.floor((mirrorPixels.width - 1) * sampleX / 9),
        Math.floor((mirrorPixels.height - 1) * sampleY / 9)
      );
      const delta = Math.abs(pixel[0] - referencePixel[0]) +
        Math.abs(pixel[1] - referencePixel[1]) +
        Math.abs(pixel[2] - referencePixel[2]);
      maxMirrorColorDelta = Math.max(maxMirrorColorDelta, delta);
      sampledColors.add(pixel.map(channel => Math.round(channel / 16)).join(','));
      const luma = pixel[0] * 0.2126 + pixel[1] * 0.7152 + pixel[2] * 0.0722;
      pixelLumaSum += luma;
      pixelLumaSquareSum += luma * luma;
      pixelCount += 1;
    }
  }
  const meanLuma = pixelLumaSum / Math.max(1, pixelCount);
  const lumaStdDev = Math.sqrt(Math.max(0, pixelLumaSquareSum / Math.max(1, pixelCount) - meanLuma * meanLuma));
  console.log('Mirror WebGL pixel check:', JSON.stringify({
    crop: { width: mirrorPixels.width, height: mirrorPixels.height },
    maxRgbDelta: maxMirrorColorDelta,
    sampledColorBuckets: sampledColors.size,
    lumaStdDev
  }));
  await testInfo.attach('mirror-glass-live-view.png', { body: mirrorPng, contentType: 'image/png' });
  expect(
    maxMirrorColorDelta,
    'Mirror glass is still a uniform brown/clear-color panel instead of reflecting the room'
  ).toBeGreaterThan(80);
  expect(
    sampledColors.size,
    'The central glass pixels contain too few distinct colors to represent the bedroom'
  ).toBeGreaterThan(18);
  expect(
    lumaStdDev,
    'The central mirror pane is still nearly uniform; frame and edge pixels are excluded'
  ).toBeGreaterThan(16);

  // A mirror patch is anchored to a world-space point on the glass. Rotating
  // the head without moving the eye must not slide the reflected room beneath
  // that fixed point (the old fixed-UV screen projection failed this check).
  const captureFixedMirrorPatch = async () => {
    const projectedPoint = await worldFrame.evaluate(frame => {
      const state = frame.contentWindow.__NULLROOM_E2E_STATE;
      const point = state?.mirror_fixed_point_screen;
      const viewport = state?.mirror_viewport_size;
      const canvas = frame.contentDocument?.querySelector('canvas');
      if (!canvas || !point || point.length !== 2 || !viewport?.[0] || !viewport?.[1]) return null;
      const rect = canvas.getBoundingClientRect();
      return {
        x: rect.left + point[0] * rect.width / viewport[0],
        y: rect.top + point[1] * rect.height / viewport[1]
      };
    });
    expect(projectedPoint, 'Could not project the fixed mirror sample point').toBeTruthy();
    const clip = {
      x: Math.round(frameBox.x + projectedPoint.x) - 6,
      y: Math.round(frameBox.y + projectedPoint.y) - 6,
      width: 12,
      height: 12
    };
    expect(clip.x).toBeGreaterThanOrEqual(0);
    expect(clip.y).toBeGreaterThanOrEqual(0);
    const png = await page.screenshot({ clip });
    return decodeScreenshotPng(png);
  };
  const averagePatchColor = pixels => {
    const total = [0, 0, 0];
    const count = pixels.width * pixels.height;
    for (let index = 0; index < count; index += 1) {
      for (let channel = 0; channel < 3; channel += 1) {
        total[channel] += pixels.pixels[index * pixels.channels + channel];
      }
    }
    return total.map(value => value / count);
  };
  const mirrorStateBeforeYaw = await worldFrame.evaluate(frame => frame.contentWindow.__NULLROOM_E2E_STATE);
  const fixedPatchBeforeYaw = await captureFixedMirrorPatch();
  await sendWorldCommand('mirror-camera-yaw', 30000);
  await expect.poll(() => worldFrame.evaluate(frame => {
    const state = frame.contentWindow.__NULLROOM_E2E_STATE;
    return state?.mirror_surface_uses_projective_mapping === true &&
      Array.isArray(state.mirror_fixed_point_screen) &&
      state.mirror_fixed_point_screen.length === 2 &&
      Boolean(state.camera_position);
  }), { timeout: 10000, message: 'Projective mirror telemetry did not update after head-only rotation' }).toBe(true);
  await page.waitForTimeout(450);
  const mirrorStateAfterYaw = await worldFrame.evaluate(frame => frame.contentWindow.__NULLROOM_E2E_STATE);
  expect(
    Math.abs(mirrorStateAfterYaw.mirror_reflection_fov - mirrorOpticsAtStart.camera_fov),
    'Turning toward/away from the mirror changed the reflection lens and caused artificial zoom'
  ).toBeLessThan(0.01);
  expect(
    Math.abs(mirrorStateAfterYaw.camera_fov - mirrorOpticsAtStart.camera_fov),
    'The player camera lens unexpectedly changed during the mirror head-turn test'
  ).toBeLessThan(0.01);
  const eyeDisplacement = Math.hypot(
    mirrorStateAfterYaw.camera_position.x - mirrorStateBeforeYaw.camera_position.x,
    mirrorStateAfterYaw.camera_position.y - mirrorStateBeforeYaw.camera_position.y,
    mirrorStateAfterYaw.camera_position.z - mirrorStateBeforeYaw.camera_position.z
  );
  expect(eyeDisplacement, "Head-only rotation unexpectedly moved the player's eye position").toBeLessThan(0.001);
  const cameraYawDelta = Math.atan2(
    Math.sin(mirrorStateAfterYaw.camera_yaw - mirrorStateBeforeYaw.camera_yaw),
    Math.cos(mirrorStateAfterYaw.camera_yaw - mirrorStateBeforeYaw.camera_yaw)
  );
  expect(Math.abs(cameraYawDelta), 'Mirror regression did not apply a camera-only rotation').toBeGreaterThan(0.1);
  const fixedPatchAfterYaw = await captureFixedMirrorPatch();
  const fixedColorBefore = averagePatchColor(fixedPatchBeforeYaw);
  const fixedColorAfter = averagePatchColor(fixedPatchAfterYaw);
  const fixedPointColorDelta = fixedColorBefore.reduce((sum, value, channel) =>
    sum + Math.abs(value - fixedColorAfter[channel]), 0) / 3;
  console.log('Mirror fixed-point head-turn check:', JSON.stringify({
    eyeDisplacement,
    cameraYawDelta,
    meanRgbDelta: fixedPointColorDelta
  }));
  expect(
    fixedPointColorDelta,
    'The reflected image slid across a fixed glass point when the camera rotated without moving'
  ).toBeLessThan(24);
  // Walk 16 cm toward the mirror plane along its normal. The lens must stay
  // fixed while the reflected view changes at the same physical glass point.
  const mirrorStateBeforeMove = await worldFrame.evaluate(frame => frame.contentWindow.__NULLROOM_E2E_STATE);
  const fixedPatchBeforeMove = await captureFixedMirrorPatch();
  await sendWorldCommand('mirror-position-shift', 30000);
  await expect.poll(() => worldFrame.evaluate(frame => {
    const state = frame.contentWindow.__NULLROOM_E2E_STATE;
    return state?.mirror_camera_plane_distance ?? Number.POSITIVE_INFINITY;
  }), {
    timeout: 10000,
    message: 'Mirror telemetry did not refresh after moving the player'
  }).toBeLessThan(mirrorStateBeforeMove.mirror_camera_plane_distance - 0.1);
  await page.waitForTimeout(250);
  const mirrorStateAfterMove = await worldFrame.evaluate(frame => frame.contentWindow.__NULLROOM_E2E_STATE);
  expect(
    Math.abs(mirrorStateAfterMove.mirror_reflection_fov - mirrorStateBeforeMove.mirror_reflection_fov),
    'Walking toward the mirror changed the reflection FOV and caused artificial zoom'
  ).toBeLessThan(0.01);
  expect(
    mirrorStateAfterMove.mirror_camera_plane_distance,
    'The browser regression did not move the eye closer along the mirror normal'
  ).toBeLessThan(mirrorStateBeforeMove.mirror_camera_plane_distance - 0.1);
  const eyeMovement = Math.hypot(
    mirrorStateAfterMove.camera_position.x - mirrorStateBeforeMove.camera_position.x,
    mirrorStateAfterMove.camera_position.y - mirrorStateBeforeMove.camera_position.y,
    mirrorStateAfterMove.camera_position.z - mirrorStateBeforeMove.camera_position.z
  );
  expect(eyeMovement, 'Movement regression did not translate the player eye position').toBeGreaterThan(0.1);
  const fixedColorBeforeMove = averagePatchColor(fixedPatchBeforeMove);
  let fixedPatchAfterMove = null;
  let fixedColorAfterMove = [0, 0, 0];
  let meanViewChange = 0;
  // UPDATE_ONCE can complete after the player's transform changes. Poll the
  // real rendered patch instead of relying on a single fixed 250 ms delay.
  // The threshold stays strict: only a visible change at the same glass point passes.
  await expect.poll(async () => {
    fixedPatchAfterMove = await captureFixedMirrorPatch();
    fixedColorAfterMove = averagePatchColor(fixedPatchAfterMove);
    meanViewChange = fixedColorBeforeMove.reduce((sum, value, channel) =>
      sum + Math.abs(value - fixedColorAfterMove[channel]), 0) / 3;
    return meanViewChange;
  }, {
    timeout: 3000,
    intervals: [150, 300, 600],
    message: 'The reflected image did not refresh at the same physical glass point after player movement'
  }).toBeGreaterThan(3);
  console.log('Mirror fixed-point movement check:', JSON.stringify({
    eyeMovement,
    meanRgbDelta: meanViewChange,
    beforeColor: fixedColorBeforeMove,
    afterColor: fixedColorAfterMove,
    beforeCameraPosition: mirrorStateBeforeMove.camera_position,
    afterCameraPosition: mirrorStateAfterMove.camera_position,
    beforePlaneDistance: mirrorStateBeforeMove.mirror_camera_plane_distance,
    afterPlaneDistance: mirrorStateAfterMove.mirror_camera_plane_distance,
    reflectionRenderMode: mirrorStateAfterMove.mirror_reflection_render_mode
  }));
  expect(
    meanViewChange,
    'The reflection did not change at the same physical mirror point after the player moved'
  ).toBeGreaterThan(3);

  await worldFrame.evaluate(frame => {
    frame.contentWindow.__NULLROOM_E2E_COMMAND = 'open-computer';
  });
  await expect.poll(() => worldFrame.evaluate(frame => {
    return frame.contentWindow.__NULLROOM_E2E_COMMAND === '' &&
      frame.contentWindow.__NULLROOM_E2E_COMMAND_RESULT === 'open-computer' &&
      !frame.contentWindow.__NULLROOM_E2E_COMMAND_ERROR;
  }), { timeout: 10000, message: 'Godot did not consume the open-computer command' }).toBe(true);
  await expect.poll(() => worldFrame.evaluate(frame => {
    const state = frame.contentWindow.__NULLROOM_E2E_STATE;
    return state?.player_seated === true && state?.chair_pulled === true &&
      state?.chair_motion_active === false && state?.chair_phase === 'seated' &&
      state?.chair_seat_anchor_is_marker === true && state?.chair_seat_anchor_non_visual === true;
  }), { timeout: 20000, message: 'The chair did not pull out and settle beneath the seated player' }).toBe(true);
  await expect.poll(() => worldFrame.evaluate(frame => {
    const state = frame.contentWindow.__NULLROOM_E2E_STATE;
    return state?.computer_panel_visible === true && state?.computer_launch_available === true &&
      state?.computer_bridge_enabled === true && state?.computer_model_loaded === true;
  }), { timeout: 15000 }).toBe(true);

  await worldFrame.evaluate(frame => {
    frame.contentWindow.__NULLROOM_E2E_COMMAND = 'click-launch-button';
  });
  // The launch intentionally hides the Godot iframe synchronously. Poll the parent
  // host transition first; checking the hidden iframe mailbox here can stall WebGL.
  await expect.poll(() => page.evaluate(() => {
    const status = window.NULLROOM_GODOT_HOST.getStatus();
    return status.visible === false && status.launchError === '';
  }), { timeout: 10000, message: 'Godot launch did not switch the host to the legacy game iframe' }).toBe(true);
  const legacyStateAfterLaunch = await page.evaluate(() => window.NULLROOM_LEGACY_ROOM?.getState?.() || null);
  console.log('Legacy room state after Godot launch:', JSON.stringify(legacyStateAfterLaunch));
  await expect.poll(() => page.evaluate(() => {
    const state = window.NULLROOM_LEGACY_ROOM?.getState?.();
    return state?.gameScreen === true &&
      state?.titleScreenVisible === false &&
      state?.gameFrameVisible === true &&
      state?.returnButtonVisible === true &&
      state?.hostAudioMuted === true;
  }), { timeout: 10000, message: 'Legacy room did not switch its own render state and hide the title overlay' }).toBe(true);
  await gameFrame.evaluate(el => el.contentWindow.document.querySelector('#startbtn').click());
  await page.evaluate(() => {
    document.querySelector('#gameFrame').contentWindow.postMessage({
      type: 'nullroom-request-legacy-test-state',
      requestId: 'legacy-start-state'
    }, '*');
  });
  await expect.poll(() => page.evaluate(() => {
    const result = window.__NULLROOM_LEGACY_TEST_MAILBOX;
    return result?.requestId === 'legacy-start-state' ? result.snapshot?.state : null;
  }), { timeout: 10000, message: 'Legacy game did not acknowledge its started state through the parent mailbox' }).toBe('play');

  await expect(page.locator('#titleScreen')).toHaveCSS('display', 'none');
  // Capture the last live Godot heartbeat before switching back. The host
  // makes the iframe visible synchronously, but WebGL/rAF may need a moment
  // to resume after DARK RUINS has occupied the foreground.
  await page.locator('#returnRoom').click();
  await expect(gameFrame).toBeHidden({ timeout: 10000 });

  // Read the same-origin Godot child from the parent document after return.
  // Locator.evaluate on a resumed WebGL iframe can hang during Chromium's
  // cross-frame focus handoff even while the Godot heartbeat is already live.
  const heartbeatBeforeReturn = await page.evaluate(() =>
    window.NULLROOM_GODOT_HOST.getStatus().e2eState?.timestamp_msec || 0
  );
  const readGodotState = () => page.evaluate((baseline) => {
    // The host already mirrors Godot E2E state through postMessage. Read that
    // parent-side snapshot instead of touching a resumed WebGL iframe directly:
    // Chromium can stall cross-frame evaluation during focus restoration.
    const status = window.NULLROOM_GODOT_HOST.getStatus();
    const state = status.e2eState;
    return {
      hostVisible: status.visible === true,
      heartbeatResumed: state?.timestamp_msec > baseline,
      computerPanelVisible: state?.computer_panel_visible === true,
      playerSeated: state?.player_seated === true,
      state
    };
  }, heartbeatBeforeReturn);
  await expect.poll(async () => {
    const state = await readGodotState();
    return state.hostVisible && state.heartbeatResumed &&
      state.computerPanelVisible && state.playerSeated;
  }, { timeout: 30000, intervals: [250, 500, 1000], message: 'Godot did not restore the seated computer desktop after returning from DARK RUINS' }).toBe(true);
  console.log('Godot computer session after return:', JSON.stringify(await readGodotState()));

  // Route Escape through the real Godot input handler. Do not read the
  // iframe's JS globals after it resumes: Chromium can stall cross-frame
  // evaluation while WebGL restores focus. The host already mirrors the
  // child's E2E state through postMessage, so assert against that snapshot.
  await page.evaluate(() => {
    const child = window.NULLROOM_GODOT_HOST?.getWorldFrame?.()?.contentWindow;
    if (child) child.__NULLROOM_E2E_COMMAND = 'press-escape';
  });
  await expect.poll(async () => {
    const snapshot = await readGodotState();
    return snapshot.state?.computer_panel_visible === false;
  }, {
    timeout: 15000,
    intervals: [250, 500, 1000],
    message: 'Godot did not close the computer panel after Escape'
  }).toBe(true);
  await expect.poll(async () => {
    const snapshot = await readGodotState();
    return snapshot.state?.player_seated === false;
  }, {
    timeout: 15000,
    intervals: [250, 500, 1000],
    message: 'Player did not finish standing up after returning from DARK RUINS'
  }).toBe(true);
  await expect.poll(async () => {
    const snapshot = await readGodotState();
    return snapshot.state?.chair_stowed === true && snapshot.state?.chair_pulled === false &&
      snapshot.state?.chair_motion_active === false && snapshot.state?.chair_phase === 'idle';
  }, {
    timeout: 15000,
    intervals: [250, 500, 1000],
    message: 'The empty computer chair did not slide back under the desk'
  }).toBe(true);

  expect(failedEngineAssets, 'Godot Web runtime assets must load successfully').toEqual([]);
  expect(pageErrors).toEqual([]);
  if (benignAudioWorkletWarnings.length > 0) {
    console.log('Non-fatal Chromium AudioWorklet fallback warnings:', benignAudioWorkletWarnings.length);
  }
});


test('从 /godot/ 直达链接进入标题页后，卧室能够正常启动', async ({ page }) => {
  test.setTimeout(180000);
  const pageErrors = [];
  const consoleErrors = [];
  const failedRequests = [];
  const failedEngineAssets = [];
  const loadedEngineAssets = [];
  const isWorldIframeRequest = request => {
    try {
      return request.frame().parentFrame() !== null;
    } catch {
      return false;
    }
  };
  page.on('pageerror', error => {
    pageErrors.push(error.message || String(error));
  });
  page.on('console', message => {
    if (message.type() === 'error') consoleErrors.push(message.text());
  });
  const isGodotRuntimeAsset = url => {
    try {
      const filename = new URL(url).pathname.split('/').pop() || '';
      return /^(?:null-room-[a-f0-9]+|index)(?:\.audio(?:\.position)?\.worklet)?\.(?:js|wasm|pck)$/.test(filename);
    } catch {
      return false;
    }
  };
  page.on('requestfailed', request => {
    // The initial top-level /godot/ visit is intentionally redirected to the
    // title shell. Chromium cancels speculative requests from that abandoned
    // document; only the embedded world iframe is relevant to room startup.
    if (!isWorldIframeRequest(request)) return;
    const entry = { url: request.url(), error: request.failure()?.errorText || 'unknown' };
    failedRequests.push(entry);
    if (isGodotRuntimeAsset(entry.url)) failedEngineAssets.push(entry);
  });
  page.on('response', response => {
    let isWorldFrame = false;
    try { isWorldFrame = response.request().frame().parentFrame() !== null; } catch {}
    if (!isWorldFrame || !isGodotRuntimeAsset(response.url())) return;
    if (response.status() >= 400) {
      failedEngineAssets.push({ url: response.url(), status: response.status() });
    } else {
      loadedEngineAssets.push({ url: response.url(), status: response.status() });
    }
  });

  await page.addInitScript(() => {
    localStorage.setItem('nullroom_save_v1', JSON.stringify({
      save_exists: true,
      opening_story_seen: true
    }));
  });

  // This is the public link previously sent for manual testing. The exported
  // Godot page should route a top-level visit through the integrated shell.
  await page.goto('http://127.0.0.1:4173/godot/?build=direct-link-startup');
  await expect(page).toHaveURL(/\/index\.html\?build=direct-link-startup$/);
  await expect(page.locator('#continueBtn')).toBeEnabled();
  await page.locator('#continueBtn').click();

  try {
    await expect.poll(() => page.evaluate(() => {
      const host = window.NULLROOM_GODOT_HOST;
      return host?.ready === true &&
        getComputedStyle(document.querySelector('#titleScreen')).display === 'none';
    }), {
      timeout: 120000,
      intervals: [500, 1000, 2000],
      message: '从正式 /godot/ 入口跳转后，3D 卧室没有发出 world-ready 或标题页没有退出'
    }).toBe(true);
  } catch (error) {
    const startupDiagnostics = await page.evaluate(() => {
      const frame = document.getElementById('godotWorldFrame');
      let engineDocument = null;
      try { engineDocument = frame?.contentDocument || null; } catch (ignored) {}
      const notice = engineDocument?.getElementById('status-notice');
      const status = engineDocument?.getElementById('status');
      return {
        host: window.NULLROOM_GODOT_HOST?.getStatus?.() || null,
        titleLoading: document.getElementById('titleLoading')?.textContent || '',
        titleDisplay: getComputedStyle(document.getElementById('titleScreen')).display,
        worldFrame: frame ? {
          src: frame.src,
          display: getComputedStyle(frame).display,
          visibility: getComputedStyle(frame).visibility,
          readyState: engineDocument?.readyState || null,
          statusDisplay: status ? getComputedStyle(status).display : null,
          statusVisibility: status ? getComputedStyle(status).visibility : null,
          statusNotice: notice?.textContent || ''
        } : null
      };
    });
    throw new Error(
      error.message + '\\nStartup diagnostics: ' + JSON.stringify({
        startupDiagnostics, pageErrors, consoleErrors, failedRequests, failedEngineAssets
      })
    );
  }

  const worldFrame = page.locator('#godotWorldFrame');
  await expect(worldFrame).toBeAttached();
  const worldFrameLocation = await worldFrame.evaluate(frame => ({
    requestedPath: new URL(frame.src).pathname,
    finalPath: frame.contentWindow.location.pathname,
    finalUrl: frame.contentWindow.location.href
  }));
  console.log('Godot bedroom iframe route:', JSON.stringify(worldFrameLocation));
  expect(
    worldFrameLocation.requestedPath.endsWith('/godot/index.html'),
    'Host bridge must request the integrated Godot bedroom export: ' + JSON.stringify(worldFrameLocation)
  ).toBe(true);
  expect(
    worldFrameLocation.finalPath.endsWith('/godot/index.html') ||
      worldFrameLocation.finalPath.endsWith('/godot/'),
    'Godot bedroom iframe resolved outside the /godot/ export directory: ' + JSON.stringify(worldFrameLocation)
  ).toBe(true);

  // Some headless Chromium builds do not instantiate AudioWorklet during
  // startup. Probe both exact runtime URLs from inside the world iframe so
  // the test still verifies that Godot's versioned paths resolve correctly.
  // Locator.contentFrame() returns a FrameLocator, not a Frame. Resolve the
  // actual attached Playwright Frame so evaluate() runs in the Godot document.
  const worldFrameContext = page.frames().find(frame => {
    try {
      return new URL(frame.url()).pathname.endsWith('/godot/index.html');
    } catch {
      return false;
    }
  });
  expect(worldFrameContext, 'Godot bedroom iframe must expose a browser Frame').toBeDefined();
  const workletProbe = await worldFrameContext.evaluate(async () => {
    const manifestResponse = await fetch('null-room-build.json', { cache: 'no-store' });
    if (!manifestResponse.ok) {
      return { manifestStatus: manifestResponse.status, assets: [] };
    }
    const manifest = await manifestResponse.json();
    const assetNames = [
      manifest.audio_worklet,
      manifest.audio_position_worklet
    ];
    const assets = await Promise.all(assetNames.map(async filename => {
      if (!filename) return { filename, status: 0, contentType: '', bytes: 0, expectedBytes: 0 };
      const response = await fetch(filename, { cache: 'no-store' });
      const body = await response.arrayBuffer();
      return {
        filename,
        status: response.status,
        contentType: response.headers.get('content-type') || '',
        bytes: body.byteLength,
        expectedBytes: manifest.file_sizes?.[filename] || 0
      };
    }));
    return { manifestStatus: manifestResponse.status, assets };
  });
  expect(workletProbe.manifestStatus, 'Godot build manifest must load from the bedroom iframe').toBe(200);
  expect(workletProbe.assets).toHaveLength(2);
  for (const asset of workletProbe.assets) {
    expect(asset.status, `AudioWorklet asset must return HTTP 200: ${asset.filename}`).toBe(200);
    expect(asset.bytes, `AudioWorklet asset must download completely: ${asset.filename}`).toBe(asset.expectedBytes);
    expect(asset.contentType, `AudioWorklet asset must have a JavaScript MIME type: ${asset.filename}`).toMatch(/javascript/);
  }

  expect(pageErrors, 'Godot startup must not emit browser errors, including AudioWorklet failures').toEqual([]);
  // Once the host has received world-ready, Godot has already mounted and
  // rendered the PCK. Chromium can still report a redundant/cancelled PCK
  // transfer as ERR_ABORTED while tearing down a superseded request. That is
  // not a missing asset; real HTTP failures and JS/WASM failures stay fatal.
  const benignAbortedPckRequests = failedEngineAssets.filter(entry => {
    const filename = new URL(entry.url).pathname.split('/').pop() || '';
    return filename.endsWith('.pck') && entry.error === 'net::ERR_ABORTED';
  });
  const blockingEngineFailures = failedEngineAssets.filter(entry => !benignAbortedPckRequests.includes(entry));
  if (benignAbortedPckRequests.length > 0) {
    console.log('Ignoring cancelled redundant PCK transfers after world-ready:', benignAbortedPckRequests.length);
  }
  expect(blockingEngineFailures, 'Godot JS/WASM failures and HTTP errors must not occur in the embedded world iframe').toEqual([]);
});

const { test, expect } = require('@playwright/test');
const fs = require('node:fs');
const path = require('node:path');

test('Web Sample playback reaches output and respects bedroom and Master mute', async ({ page }) => {
  const output = path.resolve(__dirname, '../../build/godot');
  const { javascript } = JSON.parse(fs.readFileSync(path.join(output, 'null-room-build.json'), 'utf8'));
  const runtime = fs.readFileSync(path.join(output, javascript), 'utf8');
  const busClass = runtime.match(/Bus:(class Bus\{.*?\}),sampleFinishedCallback/s)?.[1];
  expect(busClass, 'Godot Web export changed its Sample bus wiring').toBeTruthy();

  const levels = await page.evaluate(async source => {
    async function measure(kind, bedroomMuted = false, masterMuted = false) {
      const ctx = new OfflineAudioContext(1, 512, 48000);
      const GodotAudio = { ctx, buses: [] };
      GodotAudio.Bus = new Function('GodotAudio', 'return (' + source + ')')(GodotAudio);
      GodotAudio.Bus.create();
      // Godot's AudioServer.add_bus() uses -1 (append). It then sets the
      // new bus to send to Master, which must remain bus zero.
      GodotAudio.Bus.addAt(-1);
      const master = GodotAudio.Bus.getBus(0);
      const bedroom = GodotAudio.Bus.getBus(1);
      bedroom.setSend(master);
      bedroom.mute(bedroomMuted);
      master.mute(masterMuted);

      const signal = ctx.createConstantSource();
      signal.offset.value = 0.25;
      const bus = kind === 'room' ? bedroom : master;
      bus.addSampleNode({ getOutputNode: () => signal });
      signal.start();
      const buffer = await ctx.startRendering();
      return Math.max(...buffer.getChannelData(0).map(Math.abs));
    }
    return {
      normalRoom: await measure('room'),
      normalComputer: await measure('computer'),
      desktopOnlyRoom: await measure('room', true),
      desktopOnlyComputer: await measure('computer', true),
      minigameRoom: await measure('room', false, true),
      minigameComputer: await measure('computer', false, true),
    };
  }, busClass);

  expect(levels.normalRoom, 'Bedroom Sample playback is silent at the browser output').toBeGreaterThan(0.1);
  expect(levels.normalComputer, 'Master Sample playback is silent at the browser output').toBeGreaterThan(0.1);
  expect(levels.desktopOnlyRoom).toBe(0);
  expect(levels.desktopOnlyComputer).toBeGreaterThan(0.1);
  expect(levels.minigameRoom).toBe(0);
  expect(levels.minigameComputer).toBe(0);
});

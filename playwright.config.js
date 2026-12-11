const { defineConfig } = require('@playwright/test');

module.exports = defineConfig({
  testDir: './tests',
  testMatch: [
    '**/main-world-interactions.spec.js',
    '**/window-curtain-touch.spec.js',
    '**/web-audio-sample-bus.spec.js',
    '**/live-gameplay.spec.js',
    '**/title-screen.spec.js',
    '**/computer-iframe-launch.spec.js',
    '**/level7-launch.spec.js',
    '**/late-level-launch.spec.js',
    '**/late-levels.spec.js',
    '**/level7-sky-prison.spec.js'
  ],
  timeout: 30000,
  retries: 0,
  workers: process.env.CI ? 1 : undefined,
  reporter: [
    ['list'],
    ['html', { outputFolder: 'playwright-report', open: 'never' }]
  ],
  use: {
    screenshot: 'only-on-failure',
    video: 'retain-on-failure',
    trace: 'retain-on-failure',
    launchOptions: {
      args: [
        '--enable-webgl',
        '--ignore-gpu-blocklist',
        '--enable-unsafe-swiftshader',
        '--use-gl=angle',
        '--use-angle=swiftshader'
      ]
    }
  },
  webServer: {
    command: 'node scripts/serve-godot-web.js',
    url: 'http://127.0.0.1:4173/godot/index.html',
    reuseExistingServer: !process.env.CI,
    timeout: 30000,
    stdout: 'pipe',
    stderr: 'pipe'
  }
});

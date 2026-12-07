
const { defineConfig } = require('@playwright/test');

module.exports = defineConfig({
  testDir: './tests',
  timeout: 30000,
  retries: 1,
  // CircleCI medium exposes many logical CPUs but only modest compute; 18 workers
  // starve frame-heavy browser tests and cause false timeouts. Match the 2-vCPU executor.
  workers: process.env.CI ? 2 : undefined,
  reporter: [
    ['list'],
    ['json', { outputFile: 'test-results/results.json' }],
    ['html', { outputFolder: 'playwright-report', open: 'never' }]
  ],

  use: {
    browserName: 'chromium',
    headless: true,
    screenshot: 'only-on-failure',
    trace: 'retain-on-failure'
  },

  projects: [
    {
      name: 'chromium-game-suite',
      testIgnore: ['**/clock-cg-sibling-file.spec.js', '**/main-world-interactions.spec.js']
    },
    {
      name: 'chrome-h264-clock-cg',
      testMatch: '**/clock-cg-sibling-file.spec.js',
      use: {
        channel: 'chrome'
      }
    }
  ],

  webServer: {
    command: 'python3 -m http.server 4173',
    url: 'http://127.0.0.1:4173',
    reuseExistingServer: !process.env.CI
  }
});

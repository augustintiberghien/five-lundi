import { defineConfig } from '@playwright/test';

export default defineConfig({
  testDir: 'tests',
  testMatch: '*.spec.mjs',
  timeout: 30_000,
  retries: 0,              // un test instable doit se voir, pas être rejoué jusqu'au vert
  forbidOnly: !!process.env.CI,
  reporter: process.env.CI ? [['list'], ['github']] : 'list',
  use: { browserName: 'chromium', locale: 'fr-FR', timezoneId: 'Europe/Paris' },
});

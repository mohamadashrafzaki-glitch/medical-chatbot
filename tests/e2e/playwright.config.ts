import { defineConfig, devices } from '@playwright/test';

const PROVIDER_URL = process.env.PROVIDER_URL || 'http://localhost:3001';
const ADMIN_URL    = process.env.ADMIN_URL    || 'http://localhost:3002';
const API_URL      = process.env.API_URL      || 'http://localhost:3000';

export default defineConfig({
  testDir: './',
  fullyParallel: false,
  forbidOnly: !!process.env.CI,
  retries: process.env.CI ? 1 : 0,
  workers: 1,
  reporter: [
    ['list'],
    ['html', { open: 'never', outputFolder: 'test-results/html' }],
    ['json', { outputFile: 'test-results/results.json' }],
  ],
  use: {
    trace: 'retain-on-failure',
    screenshot: 'only-on-failure',
    video: 'retain-on-failure',
    actionTimeout: 10_000,
    navigationTimeout: 15_000,
  },
  projects: [
    {
      name: 'provider',
      testMatch: /(auth|rbac)\/(provider-login|lockout|role-matrix)\.spec\.ts|clickability\/(doctor|pharmacy|lab|hospital)\.spec\.ts/,
      use: {
        ...devices['Desktop Chrome'],
        baseURL: PROVIDER_URL,
      },
    },
    {
      name: 'admin',
      testMatch: /(auth|clickability)\/admin.*\.spec\.ts/,
      use: {
        ...devices['Desktop Chrome'],
        baseURL: ADMIN_URL,
      },
    },
  ],
});

export const URLS = { PROVIDER: PROVIDER_URL, ADMIN: ADMIN_URL, API: API_URL };

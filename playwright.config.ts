import { defineConfig, devices } from '@playwright/test';

export default defineConfig({
  testDir: './e2e',
  fullyParallel: true,
  forbidOnly: !!process.env.CI,
  retries: process.env.CI ? 2 : 0,
  workers: process.env.CI ? 1 : undefined,
  reporter: 'html',
  use: {
    trace: 'on-first-retry',
    screenshot: 'only-on-failure',
    video: 'retain-on-failure',
  },

  projects: [
    {
      name: 'provider-portal',
      use: { 
        ...devices['Desktop Chrome'],
        baseURL: 'https://medime.dev',
      },
      testMatch: /provider_portal\.spec\.ts/,
    },
    {
      name: 'admin-portal',
      use: { 
        ...devices['Desktop Chrome'],
        baseURL: 'https://admin.medime.dev',
      },
      testMatch: /admin_portal\.spec\.ts/,
    },
    {
      name: 'flutter-app',
      use: { 
        ...devices['Pixel 5'], // Test Flutter app on mobile viewport
        baseURL: 'https://app.medime.dev', // Assuming this is the web URL or will test locally
      },
      testMatch: /flutter_app\.spec\.ts/,
    },
  ],
});

/**
 * CANONICAL Playwright configuration for MediMe E2E suite.
 *
 * Legacy `e2e/` directory and root `playwright.config.ts` were deleted (2026-05-22).
 * Reason: all legacy specs used form-fill login with hardcoded test credentials
 * (admin.ops@medime-test.com / MediMe@Test2024!) instead of the API-first
 * `loginViaApi` + `seedSession` pattern, and covered no functionality not already
 * present in this suite. The example.spec.js / example.spec.ts files pointed at
 * playwright.dev (not MediMe) and were scaffolding only.
 *
 * Single entry point: run from `tests/playwright/` — `npx playwright test`
 */
import { defineConfig, devices } from '@playwright/test';
import * as path from 'path';
import * as fs from 'fs';
import { ciHeaders } from './fixtures/ci';

const envFile = path.resolve(__dirname, '../../.env');
if (fs.existsSync(envFile)) {
  for (const line of fs.readFileSync(envFile, 'utf8').split('\n')) {
    const trimmed = line.trim();
    if (!trimmed || trimmed.startsWith('#')) continue;
    const eq = trimmed.indexOf('=');
    if (eq === -1) continue;
    const key = trimmed.slice(0, eq).trim();
    const val = trimmed.slice(eq + 1).trim().replace(/^['"]|['"]$/g, '');
    if (!(key in process.env)) process.env[key] = val;
  }
}

// Default to production — override via env vars for local dev
export const PROVIDER_URL = process.env.PROVIDER_URL || 'https://provider.medime.dev';
export const ADMIN_URL    = process.env.ADMIN_URL    || 'https://admin.medime.dev';
export const API_URL      = process.env.API_URL      || 'https://medime.dev/api';

export default defineConfig({
  testDir: './',
  fullyParallel: false,
  forbidOnly: !!process.env.CI,
  retries: process.env.CI ? 2 : 1,
  workers: 1,
  timeout: 30_000,
  reporter: [
    ['list'],
    ['html', { open: 'never', outputFolder: 'playwright-report' }],
    ['json', { outputFile: 'test-results/results.json' }],
  ],
  use: {
    trace: 'retain-on-failure',
    screenshot: 'only-on-failure',
    video: 'retain-on-failure',
    actionTimeout: 15_000,
    navigationTimeout: 20_000,
    // CI/e2e rate-limit bypass: backend skips limiters when this secret header
    // matches RATE_LIMIT_CI_SECRET. Applies to browser contexts + page.request.
    extraHTTPHeaders: ciHeaders,
  },
  projects: [
    {
      name: 'auth',
      testMatch: /auth\/.*\.spec\.ts/,
      use: {
        ...devices['Desktop Chrome'],
        baseURL: PROVIDER_URL,
      },
    },
    {
      name: 'clinical-workflow',
      testMatch: /dashboards\/clinical-workflow\.spec\.ts/,
      use: {
        ...devices['Desktop Chrome'],
        baseURL: PROVIDER_URL,
      },
    },
    {
      name: 'provider-dashboards',
      testMatch: /dashboards\/provider.*\.spec\.ts/,
      use: {
        ...devices['Desktop Chrome'],
        baseURL: PROVIDER_URL,
      },
    },
    {
      name: 'admin-dashboard',
      testMatch: /dashboards\/admin.*\.spec\.ts/,
      use: {
        ...devices['Desktop Chrome'],
        baseURL: ADMIN_URL,
      },
    },
    {
      name: 'dark-mode',
      testMatch: /dashboards\/dark-mode\.spec\.ts/,
      use: {
        ...devices['Desktop Chrome'],
        colorScheme: 'dark',
      },
    },
    {
      name: 'a11y',
      testMatch: /a11y\/.*\.spec\.ts/,
      use: {
        ...devices['Desktop Chrome'],
      },
    },
    {
      name: 'cross-platform-parity',
      testMatch: /dashboards\/cross-platform-parity\.spec\.ts/,
      use: {
        ...devices['Desktop Chrome'],
        baseURL: ADMIN_URL,
      },
    },
    {
      name: 'provider-clickability',
      testMatch: /clickability\/(doctor|lab|hospital|pharmacy)\.spec\.ts/,
      use: {
        ...devices['Desktop Chrome'],
        baseURL: PROVIDER_URL,
      },
    },
    {
      name: 'admin-clickability',
      testMatch: /clickability\/admin\.spec\.ts/,
      use: {
        ...devices['Desktop Chrome'],
        baseURL: ADMIN_URL,
      },
    },
    {
      name: 'crm-dashboard',
      testMatch: /dashboards\/crm-dashboard\.spec\.ts/,
      use: {
        ...devices['Desktop Chrome'],
        baseURL: ADMIN_URL,
      },
    },
    {
      name: 'rbac',
      testMatch: /rbac\/.*\.spec\.ts/,
      use: {
        ...devices['Desktop Chrome'],
      },
    },
    {
      name: 'tc-clin-001',
      testMatch: /tc-clin-001-video\.spec\.ts/,
      timeout: 180_000,
      retries: 0,
      use: {
        ...devices['Desktop Chrome'],
        baseURL: PROVIDER_URL,
        launchOptions: { slowMo: 150 },
        navigationTimeout: 45_000,
        actionTimeout: 20_000,
      },
    },
    {
      name: 'journey',
      testMatch: /medime-full-journey\.spec\.ts/,
      use: {
        ...devices['Desktop Chrome'],
        baseURL: PROVIDER_URL,
      },
    },
    {
      // Presentation/demo capture — continuous 1080p video, human-paced cursor.
      // Run: npx playwright test --project=presentation
      name: 'presentation',
      testMatch: /presentation\/.*\.spec\.ts/,
      timeout: 600_000,
      retries: 0,
      use: {
        ...devices['Desktop Chrome'],
        baseURL: PROVIDER_URL,
        viewport: { width: 1920, height: 1080 },
        video: { mode: 'on', size: { width: 1920, height: 1080 } },
        trace: 'on',
        launchOptions: { slowMo: 250, args: ['--start-maximized'] },
        navigationTimeout: 45_000,
        actionTimeout: 25_000,
      },
    },
    {
      name: 'homepage',
      testMatch: /homepage\/.*\.spec\.ts/,
      use: {
        ...devices['Desktop Chrome'],
      },
    },
    {
      name: 'brandkit',
      testMatch: /brandkit\/.*\.spec\.ts/,
      use: {
        ...devices['Desktop Chrome'],
      },
    },
    {
      name: 'legal',
      testMatch: /legal\/.*\.spec\.ts/,
      use: {
        ...devices['Desktop Chrome'],
      },
    },
    {
      name: 'pro-dashboards',
      testMatch: /dashboards\/pro-(doctor|hospital|pharmacy|lab|staff|subscription-gate)\.spec\.ts/,
      use: {
        ...devices['Desktop Chrome'],
        baseURL: PROVIDER_URL,
      },
    },
    {
      name: 'billing',
      testMatch: /dashboards\/billing\.spec\.ts/,
      use: {
        ...devices['Desktop Chrome'],
        baseURL: PROVIDER_URL,
      },
    },
  ],
});

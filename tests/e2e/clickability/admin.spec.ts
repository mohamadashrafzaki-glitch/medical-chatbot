import { test } from '@playwright/test';
import { exerciseAllClickables, assertClickReport } from '../fixtures/clickability';
import { loginViaApi, seedSession } from '../fixtures/auth';

const ADMIN_URL = process.env.ADMIN_URL || 'http://localhost:3002';
const ADMIN_PASSWORD = process.env.ADMIN_PASSWORD || '';

test.skip(!ADMIN_PASSWORD, 'ADMIN_PASSWORD env not set');
test.setTimeout(180_000); // admin has ~30 controls + many tabs — give it 3 minutes

test('clickability: admin dashboard', async ({ page }) => {
  const session = await loginViaApi('admin');
  await seedSession(page, ADMIN_URL, session);
  await page.goto('/dashboard/admin.html');
  await page.waitForLoadState('networkidle', { timeout: 15_000 });
  // Sanity check — if we got bounced to login, the session seed didn't apply.
  if (/index\.html|login/i.test(page.url())) {
    throw new Error(`admin session seed didn't stick — landed on ${page.url()}`);
  }

  const report = await exerciseAllClickables(page, {
    // Admin has many destructive controls — skip them for the clickability sweep.
    skipText: ['Sign Out', 'Logout', 'Delete', 'Deact.', 'Deactivate', 'Execute', 'Cancel'],
    skipPattern: /api\.logout|window\.location.*login|deleteUser|deletionRequest/i,
  });
  console.log(`admin clickability:`, JSON.stringify(report, null, 2));
  assertClickReport(report, 'admin');
});

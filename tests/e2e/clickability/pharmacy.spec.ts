import { test } from '@playwright/test';
import { ensureTestAccounts } from '../fixtures/seed';
import { loginAs } from '../fixtures/auth';
import { exerciseAllClickables, assertClickReport } from '../fixtures/clickability';

const PROVIDER_URL = process.env.PROVIDER_URL || 'http://localhost:3001';

test.beforeAll(async () => { await ensureTestAccounts(); });

test('clickability: pharmacy dashboard', async ({ page }) => {
  await loginAs(page, 'pharmacy', PROVIDER_URL);
  await page.goto('/dashboard/pharmacy.html');
  await page.waitForLoadState('networkidle', { timeout: 15_000 });
  const report = await exerciseAllClickables(page, {
    skipText: ['Sign Out', 'Logout', 'Delete', 'Deactivate', 'Cancel'],
  });
  console.log(`pharmacy clickability:`, JSON.stringify(report, null, 2));
  assertClickReport(report, 'pharmacy');
});

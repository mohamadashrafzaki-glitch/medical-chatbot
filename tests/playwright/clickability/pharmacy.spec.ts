import { test } from '@playwright/test';
import { ensureTestAccounts } from '../fixtures/seed';
import { loginAs } from '../fixtures/auth';
import { exerciseAllClickables, assertClickReport } from '../fixtures/clickability';

const PROVIDER_URL = process.env.PROVIDER_URL || 'https://provider.medime.dev';

test.beforeAll(async () => { await ensureTestAccounts(); });

test('clickability: pharmacy dashboard', async ({ page }) => {
  test.setTimeout(90_000); // PRO accounts expose more controls; full sweep needs longer
  await loginAs(page, 'pharmacy', PROVIDER_URL);
  await page.goto(`${PROVIDER_URL}/dashboard/pharmacy.html`);
  await page.waitForLoadState('networkidle', { timeout: 15_000 });
  const report = await exerciseAllClickables(page, {
    skipText: ['Sign Out', 'Logout', 'Delete', 'Deactivate', 'Cancel'],
  });
  console.log(`pharmacy clickability:`, JSON.stringify(report, null, 2));
  assertClickReport(report, 'pharmacy');
});

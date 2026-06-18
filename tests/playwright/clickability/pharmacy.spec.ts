import { test } from '@playwright/test';
import { ensureTestAccounts } from '../fixtures/seed';
import { loginAs } from '../fixtures/auth';
import { exerciseAllClickables, assertClickReport } from '../fixtures/clickability';

const PROVIDER_URL = process.env.PROVIDER_URL || 'https://provider.medime.dev';

test.beforeAll(async () => { await ensureTestAccounts(); });

test('clickability: pharmacy dashboard', async ({ page }) => {
  test.setTimeout(300_000); // PRO accounts expose 50+ controls; match the other clickability sweeps
  await loginAs(page, 'pharmacy', PROVIDER_URL);
  await page.goto(`${PROVIDER_URL}/dashboard/pharmacy.html`);
  await page.waitForLoadState('domcontentloaded'); await page.waitForTimeout(1500);
  const report = await exerciseAllClickables(page, {
    skipText: ['Sign Out', 'Logout', 'Delete', 'Deactivate', 'Cancel'],
  });
  console.log(`pharmacy clickability:`, JSON.stringify(report, null, 2));
  assertClickReport(report, 'pharmacy');
});

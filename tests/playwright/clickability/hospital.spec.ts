import { test } from '@playwright/test';
import { ensureTestAccounts } from '../fixtures/seed';
import { loginAs } from '../fixtures/auth';
import { exerciseAllClickables, assertClickReport } from '../fixtures/clickability';

const PROVIDER_URL = process.env.PROVIDER_URL || 'https://provider.medime.dev';

test.beforeAll(async () => { await ensureTestAccounts(); });

test('clickability: hospital dashboard', async ({ page }) => {
  test.setTimeout(300_000); // PRO accounts expose many more controls; full sweep needs longer
  await loginAs(page, 'hospital', PROVIDER_URL);
  await page.goto(`${PROVIDER_URL}/dashboard/hospital.html`);
  await page.waitForLoadState('domcontentloaded'); await page.waitForTimeout(1500);
  const report = await exerciseAllClickables(page, {
    skipText: ['Sign Out', 'Logout', 'Delete', 'Deactivate', 'Cancel'],
  });
  console.log(`hospital clickability:`, JSON.stringify(report, null, 2));
  assertClickReport(report, 'hospital');
});

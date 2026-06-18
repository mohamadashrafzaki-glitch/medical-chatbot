import { test } from '@playwright/test';
import { ensureTestAccounts } from '../fixtures/seed';
import { loginAs } from '../fixtures/auth';
import { exerciseAllClickables, assertClickReport } from '../fixtures/clickability';

const PROVIDER_URL = process.env.PROVIDER_URL || 'http://localhost:3001';

test.beforeAll(async () => { await ensureTestAccounts(); });

test('clickability: doctor dashboard — every control responds', async ({ page }) => {
  test.setTimeout(300_000); // PRO accounts expose many more controls; full sweep needs longer
  await loginAs(page, 'doctor', PROVIDER_URL);
  await page.goto(`${PROVIDER_URL}/dashboard/doctor.html`);
  await page.waitForLoadState('domcontentloaded'); await page.waitForTimeout(1500);

  const report = await exerciseAllClickables(page, {
    skipText: ['Sign Out', 'Logout', 'Delete', 'Deactivate', 'Cancel'],
    skipPattern: /api\.logout|window\.location.*login/i,
  });
  console.log(`doctor clickability:`, JSON.stringify(report, null, 2));
  assertClickReport(report, 'doctor');
});

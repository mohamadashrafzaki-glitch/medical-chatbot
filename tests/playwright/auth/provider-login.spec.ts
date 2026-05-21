import { test, expect } from '@playwright/test';
import { ensureTestAccounts, TEST_EMAILS, TEST_PASSWORD } from '../fixtures/seed';

const PROVIDER_URL = process.env.PROVIDER_URL || 'https://provider.medime.dev';

type ProviderRole = 'doctor' | 'pharmacy' | 'lab' | 'hospital';

const expectedDashboard: Record<ProviderRole, RegExp> = {
  doctor:   /dashboard\/doctor\.html$/,
  pharmacy: /dashboard\/pharmacy\.html$/,
  lab:      /dashboard\/lab\.html$/,
  hospital: /dashboard\/hospital\.html$/,
};

test.beforeAll(async () => { await ensureTestAccounts(); });

for (const role of ['doctor', 'pharmacy', 'lab', 'hospital'] as ProviderRole[]) {
  test(`provider login: ${role} lands on own dashboard`, async ({ page }) => {
    await page.goto(`${PROVIDER_URL}/login.html`);
    await page.fill('#email', TEST_EMAILS[role]);
    await page.fill('#password', TEST_PASSWORD);
    await page.click('#login-btn');
    await page.waitForURL(expectedDashboard[role], { timeout: 10_000 });
    await expect(page).toHaveURL(expectedDashboard[role]);
  });
}

test('provider login: wrong password rejected', async ({ page }) => {
  await page.goto(`${PROVIDER_URL}/login.html`);
  await page.fill('#email', TEST_EMAILS.doctor);
  await page.fill('#password', 'WRONG_PASSWORD');
  await page.click('#login-btn');
  await page.waitForTimeout(2000);
  await expect(page).toHaveURL(/login\.html/);
});

test('provider login: patient blocked from provider portal', async ({ page }) => {
  await page.goto(`${PROVIDER_URL}/login.html`);
  await page.fill('#email', TEST_EMAILS.patient);
  await page.fill('#password', TEST_PASSWORD);
  await page.click('#login-btn');
  await page.waitForTimeout(2000);
  await expect(page).toHaveURL(/login\.html/);
});

test('provider login: cross-role URL access redirects to own dashboard', async ({ page }) => {
  await page.goto(`${PROVIDER_URL}/login.html`);
  await page.fill('#email', TEST_EMAILS.doctor);
  await page.fill('#password', TEST_PASSWORD);
  await page.click('#login-btn');
  await page.waitForURL(/dashboard\/doctor\.html$/, { timeout: 10_000 });

  // lab.html guards: if (_user.role !== 'lab') redirect to own role dashboard
  await page.goto(`${PROVIDER_URL}/dashboard/lab.html`);
  await page.waitForURL(/dashboard\/doctor\.html$/, { timeout: 5_000 });
});

import { test, expect } from '@playwright/test';
import { ensureTestAccounts, TEST_EMAILS, TEST_PASSWORD } from '../fixtures/seed';

const PROVIDER_URL = process.env.PROVIDER_URL || 'https://provider.medime.dev';

type ProviderRole = 'doctor' | 'pharmacy' | 'lab' | 'hospital';

// Provider portal redirects to clean URLs (/<role>/dashboard); /dashboard/<role>.html
// 301-redirects to these. Verified on prod 2026-06-17.
const expectedDashboard: Record<ProviderRole, RegExp> = {
  doctor:   /\/doctor\/dashboard$/,
  pharmacy: /\/pharmacy\/dashboard$/,
  lab:      /\/lab\/dashboard$/,
  hospital: /\/hospital\/dashboard$/,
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

test('provider login: cross-role URL access is denied (ejected to login)', async ({ page }) => {
  await page.goto(`${PROVIDER_URL}/login.html`);
  await page.fill('#email', TEST_EMAILS.doctor);
  await page.fill('#password', TEST_PASSWORD);
  await page.click('#login-btn');
  await page.waitForURL(/\/doctor\/dashboard$/, { timeout: 10_000 });

  // Real cross-role guard (verified on prod 2026-06-18): each dashboard's inline
  // role check is `if (!_u || _u.role !== '<role>') api.logout();`, and
  // api.logout() (website/js/api.js) clears tokens and redirects to /login. So a
  // logged-in doctor who navigates to /lab/dashboard is NOT silently bounced back
  // to /doctor/dashboard — the lab guard rejects the mismatched role, logs the
  // session out, and ejects to the login page. This asserts that real security
  // behavior: cross-role access is denied (the doctor cannot view the lab
  // dashboard), landing on /login rather than the lab UI.
  await page.goto(`${PROVIDER_URL}/lab/dashboard`, { waitUntil: 'domcontentloaded' });
  await page.waitForURL(/\/login(\.html)?(\?.*)?$/, { timeout: 15_000 });
});

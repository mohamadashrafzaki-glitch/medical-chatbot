import { test, expect } from '@playwright/test';
import { ensureTestAccounts, TEST_EMAILS, TEST_PASSWORD, Role } from '../fixtures/seed';

test.beforeAll(async () => { await ensureTestAccounts(); });

const expectedDashboard: Record<Role, RegExp> = {
  doctor:   /dashboard\/doctor\.html$/,
  pharmacy: /dashboard\/pharmacy\.html$/,
  lab:      /dashboard\/lab\.html$/,
  hospital: /dashboard\/hospital\.html$/,
  patient:  /.+/, // not used
};

for (const role of ['doctor', 'pharmacy', 'lab', 'hospital'] as Role[]) {
  test(`provider login: ${role} lands on own dashboard`, async ({ page }) => {
    await page.goto('/login.html');
    await page.fill('#email', TEST_EMAILS[role]);
    await page.fill('#password', TEST_PASSWORD);
    await page.click('#login-btn');
    await page.waitForURL(expectedDashboard[role], { timeout: 10_000 });
    await expect(page).toHaveURL(expectedDashboard[role]);
  });
}

test('provider login: wrong password rejected', async ({ page }) => {
  await page.goto('/login.html');
  await page.fill('#email', TEST_EMAILS.doctor);
  await page.fill('#password', 'WRONG_PASSWORD');
  await page.click('#login-btn');
  // Should NOT navigate to a dashboard
  await page.waitForTimeout(2000);
  await expect(page).toHaveURL(/login\.html/);
});

test('provider login: patient blocked from provider portal', async ({ page }) => {
  await page.goto('/login.html');
  await page.fill('#email', TEST_EMAILS.patient);
  await page.fill('#password', TEST_PASSWORD);
  await page.click('#login-btn');
  await page.waitForTimeout(2000);
  await expect(page).toHaveURL(/login\.html/);
});

test('provider login: cross-role URL access redirects', async ({ page }) => {
  // Log in as doctor, then try to visit lab.html directly.
  await page.goto('/login.html');
  await page.fill('#email', TEST_EMAILS.doctor);
  await page.fill('#password', TEST_PASSWORD);
  await page.click('#login-btn');
  await page.waitForURL(/dashboard\/doctor\.html$/, { timeout: 10_000 });

  await page.goto('/dashboard/lab.html');
  // lab.html has: if (_user.role !== 'lab') location.href = `${role}.html`
  await page.waitForURL(/dashboard\/doctor\.html$/, { timeout: 5_000 });
});

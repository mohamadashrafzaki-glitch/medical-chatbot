import { test, expect } from '@playwright/test';
import { ensureTestAccounts, TEST_EMAILS, TEST_PASSWORD } from '../fixtures/seed';

const ADMIN_URL      = process.env.ADMIN_URL      || 'https://admin.medime.dev';
const ADMIN_EMAIL    = process.env.ADMIN_EMAIL    || 'mohamed.ahmedmoussa@medime.dev';
const ADMIN_PASSWORD = process.env.ADMIN_PASSWORD || '';

test.beforeAll(async () => { await ensureTestAccounts(); });

test('admin login: lands on admin dashboard', async ({ page }) => {
  test.skip(!ADMIN_PASSWORD, 'ADMIN_PASSWORD env not set');
  await page.goto(`${ADMIN_URL}/`);
  await page.fill('#email', ADMIN_EMAIL);
  await page.fill('#password', ADMIN_PASSWORD);
  await page.click('#login-btn');
  await page.waitForURL(/dashboard\/admin\.html$/, { timeout: 10_000 });
});

test('admin login: non-admin rejected by admin portal', async ({ page }) => {
  await page.goto(`${ADMIN_URL}/`);
  await page.fill('#email', TEST_EMAILS.doctor);
  await page.fill('#password', TEST_PASSWORD);
  await page.click('#login-btn');
  await page.waitForTimeout(2000);
  await expect(page).not.toHaveURL(/dashboard\/admin\.html/);
});

test('admin portal: no registration link visible', async ({ page }) => {
  await page.goto(`${ADMIN_URL}/`);
  const registerLink = page.locator('a:has-text("Sign up"), a:has-text("Register"), a[href*="register"]');
  await expect(registerLink).toHaveCount(0);
});

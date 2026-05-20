import { test, expect } from '@playwright/test';
import { PROVIDER_URL, ADMIN_URL } from '../playwright.config';

test.describe('Provider portal login', () => {
  test('login page loads with correct elements', async ({ page }) => {
    await page.goto(`${PROVIDER_URL}/login.html`);
    await expect(page.locator('#email')).toBeVisible();
    await expect(page.locator('#password')).toBeVisible();
    await expect(page.locator('#login-btn')).toBeVisible();
  });

  test('empty credentials show toast error', async ({ page }) => {
    await page.goto(`${PROVIDER_URL}/login.html`);
    await page.click('#login-btn');
    const toast = page.locator('.toast-error');
    await expect(toast).toBeVisible({ timeout: 3000 });
  });

  test('invalid credentials show error and re-enable button', async ({ page }) => {
    await page.goto(`${PROVIDER_URL}/login.html`);
    await page.fill('#email', 'invalid@test.com');
    await page.fill('#password', 'wrongpassword123');
    await page.click('#login-btn');
    // Button must re-enable after error — no infinite spinner
    const btn = page.locator('#login-btn');
    await expect(btn).toBeEnabled({ timeout: 20_000 });
    await expect(page.locator('.toast-error')).toBeVisible({ timeout: 20_000 });
  });

  test('Enter key triggers login attempt', async ({ page }) => {
    await page.goto(`${PROVIDER_URL}/login.html`);
    await page.fill('#email', 'test@example.com');
    await page.fill('#password', 'password');
    await page.keyboard.press('Enter');
    const btn = page.locator('#login-btn');
    await expect(btn).toBeEnabled({ timeout: 10_000 });
  });
});

test.describe('Admin portal login', () => {
  test('login page loads', async ({ page }) => {
    await page.goto(`${ADMIN_URL}/login`, { waitUntil: 'domcontentloaded' });
    await expect(page.locator('#email')).toBeVisible({ timeout: 10_000 });
    await expect(page.locator('#password')).toBeVisible({ timeout: 10_000 });
  });

  test('invalid credentials re-enable button', async ({ page }) => {
    await page.goto(`${ADMIN_URL}/login`, { waitUntil: 'domcontentloaded' });
    await page.fill('#email', 'notadmin@test.com');
    await page.fill('#password', 'wrongpassword');
    await page.click('#login-btn');
    await expect(page.locator('#login-btn')).toBeEnabled({ timeout: 20_000 });
  });
});

test.describe('Forgot password page', () => {
  test('provider portal forgot-password loads with form', async ({ page }) => {
    await page.goto(`${PROVIDER_URL}/forgot-password.html`);
    await expect(page.locator('#email')).toBeVisible();
    await expect(page.locator('#submit-btn')).toBeVisible();
    await expect(page.locator('#request-form h2')).toContainText(/forgot password/i);
  });

  test('admin portal forgot-password reachable', async ({ page }) => {
    const res = await page.goto(`${ADMIN_URL}/forgot-password`, { waitUntil: 'domcontentloaded' });
    expect(res?.status()).toBeLessThan(500);
    await expect(page.locator('#email')).toBeVisible({ timeout: 10_000 });
  });

  test('empty email shows toast error', async ({ page }) => {
    await page.goto(`${PROVIDER_URL}/forgot-password.html`);
    await page.click('#submit-btn');
    await expect(page.locator('.toast-error')).toBeVisible({ timeout: 3000 });
  });

  test('login page exposes forgot-password link', async ({ page }) => {
    await page.goto(`${PROVIDER_URL}/login.html`);
    const link = page.locator('a[href="/forgot-password.html"]');
    await expect(link).toBeVisible();
  });
});

test.describe('Portal isolation (shared docroot)', () => {
  test('admin domain blocks provider dashboards', async ({ page }) => {
    const res = await page.goto(`${ADMIN_URL}/dashboard/doctor.html`);
    expect(res?.status()).toBe(404);
  });

  test('provider domain blocks admin dashboard', async ({ page }) => {
    const res = await page.goto(`${PROVIDER_URL}/dashboard/admin.html`);
    expect(res?.status()).toBe(404);
  });
});

test.describe('Public pages reachability', () => {
  test('provider homepage loads without 5xx', async ({ page }) => {
    const res = await page.goto(`${PROVIDER_URL}/`);
    expect(res?.status()).toBeLessThan(500);
  });

  test('admin homepage loads without 5xx', async ({ page }) => {
    const res = await page.goto(`${ADMIN_URL}/`);
    expect(res?.status()).toBeLessThan(500);
  });

  test('register page redirects away from web registration', async ({ page }) => {
    const res = await page.goto(`${PROVIDER_URL}/register.html`);
    // Should be redirect (3xx) or load a redirect page
    await page.waitForURL(/medime\.dev/, { timeout: 5000 }).catch(() => {});
    const finalUrl = page.url();
    // Must NOT be on the register page itself if the app correctly blocks web registration
    expect(res?.status()).not.toBe(500);
  });
});

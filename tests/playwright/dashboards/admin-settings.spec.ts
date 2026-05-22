/**
 * Admin Settings Panel E2E Tests
 * Covers: profile name edit and password change — success + validation error paths
 * API responses are mocked via page.route to avoid DB state dependency.
 * Requires: ADMIN_EMAIL, ADMIN_PASSWORD env vars
 */
import { test, expect } from '@playwright/test';
import { ADMIN_URL } from '../playwright.config';
import { loginViaApi, seedSession, getCredentials } from '../fixtures/auth';

test.beforeEach(async ({ page }) => {
  await page.addInitScript(() => localStorage.setItem('medime-theme', 'dark'));
});

test.describe('Admin settings panel', () => {
  test.skip(!process.env.ADMIN_EMAIL, 'ADMIN_EMAIL not set');

  async function loginAdmin(page: any) {
    const { email, password } = getCredentials('admin');
    const session = await loginViaApi(email, password);
    await seedSession(page, ADMIN_URL, session);
    await page.goto(`${ADMIN_URL}/dashboard/admin.html`, { waitUntil: 'domcontentloaded' });
    await page.waitForLoadState('networkidle', { timeout: 20_000 });
  }

  async function openSettingsTab(page: any) {
    await page.click('#profile-btn');
    await page.locator('#profile-menu button:has-text("Settings")').click();
    await page.waitForSelector('#tab-settings:not(.hidden)', { timeout: 10_000 });
  }

  // ── Profile name edit ──────────────────────────────────────────────

  test('profile name edit success shows Account updated toast', async ({ page }) => {
    await loginAdmin(page);
    await page.route('**/api/admin/users/*/profile', route =>
      route.fulfill({
        status: 200,
        contentType: 'application/json',
        body: JSON.stringify({ success: true }),
      }),
    );

    await openSettingsTab(page);
    await page.fill('#settings-fname', 'Mohamed');
    await page.fill('#settings-lname', 'Moussa');
    await page.click('button:has-text("Save Account")');

    await expect(page.locator('#toast-container')).toContainText('Account updated', { timeout: 5_000 });
    await expect(page.locator('#toast-container div').first()).toHaveClass(/bg-emerald-500/);
  });

  test('profile name edit API error shows error toast', async ({ page }) => {
    await loginAdmin(page);
    await page.route('**/api/admin/users/*/profile', route =>
      route.fulfill({
        status: 400,
        contentType: 'application/json',
        body: JSON.stringify({ error: 'Name cannot be empty' }),
      }),
    );

    await openSettingsTab(page);
    await page.fill('#settings-fname', '');
    await page.fill('#settings-lname', '');
    await page.click('button:has-text("Save Account")');

    await expect(page.locator('#toast-container')).toContainText('Name cannot be empty', { timeout: 5_000 });
    await expect(page.locator('#toast-container div').first()).toHaveClass(/bg-red-500/);
  });

  // ── Password change ────────────────────────────────────────────────

  test('password change success clears fields and shows Password changed toast', async ({ page }) => {
    await loginAdmin(page);
    await page.route('**/api/admin/users/*/password', route =>
      route.fulfill({
        status: 200,
        contentType: 'application/json',
        body: JSON.stringify({ success: true }),
      }),
    );

    await openSettingsTab(page);
    await page.fill('#settings-cur-pw', 'OldPassword1!');
    await page.fill('#settings-new-pw', 'NewPassword1!');
    await page.click('button:has-text("Change Password")');

    await expect(page.locator('#toast-container')).toContainText('Password changed', { timeout: 5_000 });
    await expect(page.locator('#settings-cur-pw')).toHaveValue('');
    await expect(page.locator('#settings-new-pw')).toHaveValue('');
  });

  test('password change empty fields shows validation error without API call', async ({ page }) => {
    await loginAdmin(page);
    let apiCalled = false;
    await page.route('**/api/admin/users/*/password', route => {
      apiCalled = true;
      return route.fulfill({
        status: 200,
        contentType: 'application/json',
        body: JSON.stringify({ success: true }),
      });
    });

    await openSettingsTab(page);
    // Leave both password fields empty
    await page.click('button:has-text("Change Password")');

    await expect(page.locator('#toast-container')).toContainText('Both fields required', { timeout: 5_000 });
    await expect(page.locator('#toast-container div').first()).toHaveClass(/bg-red-500/);
    expect(apiCalled).toBe(false);
  });

  test('wrong current password shows API error in toast', async ({ page }) => {
    await loginAdmin(page);
    await page.route('**/api/admin/users/*/password', route =>
      route.fulfill({
        status: 400,
        contentType: 'application/json',
        body: JSON.stringify({ error: 'Current password is incorrect' }),
      }),
    );

    await openSettingsTab(page);
    await page.fill('#settings-cur-pw', 'WrongPass1!');
    await page.fill('#settings-new-pw', 'NewPassword1!');
    await page.click('button:has-text("Change Password")');

    await expect(page.locator('#toast-container')).toContainText('Current password is incorrect', { timeout: 5_000 });
    await expect(page.locator('#toast-container div').first()).toHaveClass(/bg-red-500/);
  });
});

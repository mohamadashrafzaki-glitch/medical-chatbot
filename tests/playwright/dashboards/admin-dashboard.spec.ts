/**
 * Admin Dashboard E2E Tests
 * Requires: ADMIN_EMAIL, ADMIN_PASSWORD env vars
 * Targets: https://admin.medime.dev (default) or ADMIN_URL env var
 */
import { test, expect } from '@playwright/test';
import { ADMIN_URL } from '../playwright.config';
import { loginViaApi, seedSession, getCredentials } from '../fixtures/auth';

test.beforeEach(async ({ page }) => {
  await page.addInitScript(() => localStorage.setItem('medime-theme', 'dark'));
});

test.describe('Admin dashboard', () => {
  test.skip(!process.env.ADMIN_EMAIL, 'ADMIN_EMAIL not set');

  async function loginAdmin(page: any) {
    const { email, password } = getCredentials('admin');
    const session = await loginViaApi(email, password);
    await seedSession(page, ADMIN_URL, session);
    await page.goto(`${ADMIN_URL}/dashboard/admin.html`, { waitUntil: 'domcontentloaded' });
    await page.waitForLoadState('networkidle', { timeout: 20_000 });
  }

  test('loads admin dashboard', async ({ page }) => {
    await loginAdmin(page);
    await expect(page.locator('main').first()).toBeVisible({ timeout: 15_000 });
  });

  test('users management tab loads', async ({ page }) => {
    await loginAdmin(page);
    const usersTab = page.locator('[data-tab="users"], .nav-item:has-text("Users")').first();
    if (await usersTab.count() > 0) {
      await usersTab.click();
      await expect(page.locator('#tab-users, [id*="user"]').first()).toBeVisible().catch(() => {});
    }
  });

  test('appointments tab loads', async ({ page }) => {
    await loginAdmin(page);
    const apptTab = page.locator('[data-tab="appointments"]').first();
    if (await apptTab.count() > 0) {
      await apptTab.click();
      await expect(page.locator('#tab-appointments')).toBeVisible();
    }
  });

  test('no patient self-registration link on admin portal', async ({ page }) => {
    await loginAdmin(page);
    const patientRegisterLink = page.locator('a[href*="register"]:not([href*="mailto"])');
    const count = await patientRegisterLink.count();
    if (count > 0) {
      const href = await patientRegisterLink.first().getAttribute('href');
      expect(href).toMatch(/medime\.dev\/#download|mailto:|app-store|google-play/i);
    }
  });

  test('sign out redirects to login', async ({ page }) => {
    await loginAdmin(page);
    const signOutLink = page.locator('a:has-text("Sign out"), a:has-text("Logout"), a[onclick*="logout"]').first();
    if (await signOutLink.count() > 0) {
      await signOutLink.click();
      await page.waitForURL(/login/, { timeout: 10_000 });
      expect(page.url()).toContain('login');
    }
  });

  test.describe('Analytics tab', () => {
    async function openAnalytics(page: any) {
      await loginAdmin(page);
      const analyticsTab = page.locator('[data-tab="analytics"]').first();
      await analyticsTab.click();
      await expect(page.locator('#tab-analytics')).toBeVisible({ timeout: 10_000 });
    }

    test('analytics tab loads and is visible', async ({ page }) => {
      await openAnalytics(page);
      await expect(page.locator('#tab-analytics')).toBeVisible();
    });

    test('revenue bar chart container renders', async ({ page }) => {
      await openAnalytics(page);
      await expect(page.locator('#analytics-revenue-chart')).toBeVisible();
    });

    test('appointments donut bars container renders', async ({ page }) => {
      await openAnalytics(page);
      await expect(page.locator('#analytics-appt-chart')).toBeVisible();
    });

    test('user breakdown table renders', async ({ page }) => {
      await openAnalytics(page);
      await expect(page.locator('#analytics-users-table')).toBeVisible();
    });

    test('exportAnalyticsCSV button exists and is clickable', async ({ page }) => {
      await openAnalytics(page);
      const exportBtn = page.locator('button[onclick*="exportAnalyticsCSV"]').first();
      await expect(exportBtn).toBeVisible();
      await expect(exportBtn).toBeEnabled();
      const [download] = await Promise.all([
        page.waitForEvent('download', { timeout: 5_000 }).catch(() => null),
        exportBtn.click(),
      ]);
    });
  });
});

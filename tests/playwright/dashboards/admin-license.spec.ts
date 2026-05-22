/**
 * Admin License Dual-View E2E Tests
 * Covers: pending/verified pill tabs, state transitions, content assertions
 * Requires: ADMIN_EMAIL, ADMIN_PASSWORD env vars
 */
import { test, expect } from '@playwright/test';
import { ADMIN_URL } from '../playwright.config';
import { loginViaApi, seedSession, getCredentials } from '../fixtures/auth';

test.beforeEach(async ({ page }) => {
  await page.addInitScript(() => localStorage.setItem('medime-theme', 'dark'));
});

test.describe('Admin license dual-view', () => {
  test.skip(!process.env.ADMIN_EMAIL, 'ADMIN_EMAIL not set');

  async function loginAdmin(page: any) {
    const { email, password } = getCredentials('admin');
    const session = await loginViaApi(email, password);
    await seedSession(page, ADMIN_URL, session);
    await page.goto(`${ADMIN_URL}/dashboard/admin.html`, { waitUntil: 'domcontentloaded' });
    await page.waitForLoadState('networkidle', { timeout: 20_000 });
  }

  async function openLicenseTab(page: any) {
    const licNav = page.locator('[data-tab="licenses"]').first();
    if (await licNav.count() > 0) {
      await licNav.click();
      await page.waitForLoadState('networkidle', { timeout: 10_000 });
    }
  }

  test('license tab is accessible from admin dashboard', async ({ page }) => {
    await loginAdmin(page);
    const licNav = page.locator('[data-tab="licenses"]').first();
    await expect(licNav).toBeVisible({ timeout: 10_000 });
    await licNav.click();
    await expect(page.locator('#tab-licenses')).toBeVisible({ timeout: 10_000 });
    await expect(page.locator('.lic-pill[data-view="pending"]')).toBeVisible();
    await expect(page.locator('.lic-pill[data-view="verified"]')).toBeVisible();
  });

  test('pending pill is active by default', async ({ page }) => {
    await loginAdmin(page);
    await openLicenseTab(page);
    const pendingPill = page.locator('.lic-pill[data-view="pending"]').first();
    const verifiedPill = page.locator('.lic-pill[data-view="verified"]').first();
    await expect(pendingPill).toHaveClass(/bg-white/);
    await expect(pendingPill).toHaveClass(/shadow-sm/);
    await expect(verifiedPill).toHaveClass(/text-slate-500/);
    await expect(verifiedPill).not.toHaveClass(/bg-white/);
  });

  test('pending view loads license list without error', async ({ page }) => {
    await loginAdmin(page);
    await openLicenseTab(page);
    const licList = page.locator('#license-list').first();
    await expect(licList).toBeVisible({ timeout: 10_000 });
    // Must not be stuck on initial "Loading…" placeholder
    await expect(licList).not.toHaveText('Loading…', { timeout: 12_000 });
  });

  test('clicking verified pill switches active state to verified', async ({ page }) => {
    await loginAdmin(page);
    await openLicenseTab(page);
    const verifiedPill = page.locator('.lic-pill[data-view="verified"]').first();
    const pendingPill = page.locator('.lic-pill[data-view="pending"]').first();
    await verifiedPill.click();
    await page.waitForLoadState('networkidle', { timeout: 10_000 });
    await expect(verifiedPill).toHaveClass(/bg-white/);
    await expect(verifiedPill).toHaveClass(/shadow-sm/);
    await expect(pendingPill).toHaveClass(/text-slate-500/);
    await expect(pendingPill).not.toHaveClass(/bg-white/);
  });

  test('verified view reloads license list without error', async ({ page }) => {
    await loginAdmin(page);
    await openLicenseTab(page);
    const licList = page.locator('#license-list').first();
    const verifiedPill = page.locator('.lic-pill[data-view="verified"]').first();
    await verifiedPill.click();
    await expect(licList).not.toHaveText('Loading…', { timeout: 12_000 });
  });

  test('switching back to pending pill restores pending active state', async ({ page }) => {
    await loginAdmin(page);
    await openLicenseTab(page);
    const verifiedPill = page.locator('.lic-pill[data-view="verified"]').first();
    const pendingPill = page.locator('.lic-pill[data-view="pending"]').first();
    // pending → verified → pending
    await verifiedPill.click();
    await page.waitForLoadState('networkidle', { timeout: 10_000 });
    await pendingPill.click();
    await page.waitForLoadState('networkidle', { timeout: 10_000 });
    await expect(pendingPill).toHaveClass(/bg-white/);
    await expect(verifiedPill).not.toHaveClass(/bg-white/);
  });

  test('license view state persists after navigating away and back', async ({ page }) => {
    await loginAdmin(page);
    await openLicenseTab(page);
    const verifiedPill = page.locator('.lic-pill[data-view="verified"]').first();
    await verifiedPill.click();
    await page.waitForLoadState('networkidle', { timeout: 10_000 });
    // Navigate to a different tab
    const usersTab = page.locator('[data-tab="users"]').first();
    if (await usersTab.count() > 0) {
      await usersTab.click();
      await page.waitForLoadState('networkidle', { timeout: 10_000 });
    }
    // Return to licenses — currentLicView module var should still be 'verified'
    const licNav = page.locator('[data-tab="licenses"]').first();
    await licNav.click();
    await page.waitForLoadState('networkidle', { timeout: 10_000 });
    const verifiedPillAgain = page.locator('.lic-pill[data-view="verified"]').first();
    await expect(verifiedPillAgain).toHaveClass(/bg-white/);
  });
});

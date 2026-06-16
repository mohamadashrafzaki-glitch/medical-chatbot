import { test, expect } from '@playwright/test';
import { ADMIN_URL } from '../playwright.config';
import { glideClick, dwell, portalLogin } from '../helpers/glide';

/**
 * SEGMENT 13 — Super-admin oversight (admin.medime.dev).
 *
 * On-camera visible-typed admin login, then a tour of the oversight surface:
 * Overview KPIs → Users → Licenses → Audit log.
 *
 * Run: npx playwright test presentation/13-admin.spec.ts --project=presentation
 *   (project baseURL is PROVIDER_URL; this spec uses absolute ADMIN_URL.)
 */
const ADMIN = { email: 'admin.ops@medime-test.com', password: 'password123' };

test('seg13 — admin oversight tour', async ({ page }) => {
  await portalLogin(page, ADMIN_URL, ADMIN.email, ADMIN.password, /admin\.html/);

  // Overview KPIs
  await glideClick(page, page.locator('[data-tab="overview"]'));
  await dwell(page, 2000);

  // Users management
  await glideClick(page, page.locator('[data-tab="users"]'));
  await dwell(page, 2500);

  // Licenses / verification
  await glideClick(page, page.locator('[data-tab="licenses"]'));
  await dwell(page, 2500);

  // Audit log
  await glideClick(page, page.locator('[data-tab="audit"]'));
  await dwell(page, 2500);

  // Settle on a populated table to close the segment.
  await expect(page.locator('table, .table, [data-tab="audit"]').first()).toBeVisible();
  await dwell(page, 1500);
});

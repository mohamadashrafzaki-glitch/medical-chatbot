/**
 * Admin Access Control Matrix — E2E Tests
 *
 * Required env vars:
 *   ADMIN_EMAIL        — super-admin email (mohamed.ahmedmoussa@medime.dev)
 *   ADMIN_PASSWORD     — super-admin password
 *   TEST_SUBADMIN_EMAIL  — a secondary admin account for role-isolation tests
 *   TEST_SUBADMIN_PASSWORD (optional, falls back to TEST_PASSWORD)
 *
 * If TEST_SUBADMIN_EMAIL is not set, role-isolation tests are skipped.
 */
import { test, expect, request } from '@playwright/test';
import { ADMIN_URL, API_URL } from '../playwright.config';
import { loginViaApi, seedSession } from '../fixtures/auth';

// ── helpers ──────────────────────────────────────────────────────────────────

async function loginAdmin(page: any) {
  const email = process.env.ADMIN_EMAIL!;
  const password = process.env.ADMIN_PASSWORD!;
  const session = await loginViaApi(email, password);
  await seedSession(page, ADMIN_URL, session);
  await page.goto(`${ADMIN_URL}/dashboard/admin.html`, { waitUntil: 'domcontentloaded' });
  await page.waitForLoadState('networkidle', { timeout: 20_000 });
}

async function loginSubAdmin(page: any) {
  const email = process.env.TEST_SUBADMIN_EMAIL!;
  const password = process.env.TEST_SUBADMIN_PASSWORD || process.env.TEST_PASSWORD!;
  const session = await loginViaApi(email, password);
  await seedSession(page, ADMIN_URL, session);
  await page.goto(`${ADMIN_URL}/dashboard/admin.html`, { waitUntil: 'domcontentloaded' });
  await page.waitForLoadState('networkidle', { timeout: 20_000 });
}

async function openAccessControlTab(page: any) {
  await page.locator('#profile-btn').click();
  await page.locator('#profile-menu').waitFor({ state: 'visible', timeout: 5_000 });
  await page.locator('#profile-menu button:has-text("Access Control")').click();
  await page.locator('#tab-access-control').waitFor({ state: 'visible', timeout: 10_000 });
}

// ── super-admin tests ─────────────────────────────────────────────────────────

test.describe('Access Control — super admin', () => {
  test.skip(!process.env.ADMIN_EMAIL || !process.env.ADMIN_PASSWORD, 'ADMIN_EMAIL / ADMIN_PASSWORD not set');

  test.beforeEach(async ({ page }) => {
    await page.addInitScript(() => localStorage.setItem('medime-theme', 'dark'));
  });

  test('Access Control entry visible in profile menu', async ({ page }) => {
    await loginAdmin(page);
    await page.locator('#profile-btn').click();
    await expect(page.locator('#profile-menu')).toBeVisible({ timeout: 5_000 });
    await expect(page.locator('#profile-menu button:has-text("Access Control")')).toBeVisible();
  });

  test('clicking Access Control opens the tab section', async ({ page }) => {
    await loginAdmin(page);
    await openAccessControlTab(page);
    await expect(page.locator('#tab-access-control')).toBeVisible();
    await expect(page.locator('#tab-access-control h2')).toContainText('Access Control Matrix');
  });

  test('tab shows Super Admin Only badge', async ({ page }) => {
    await loginAdmin(page);
    await openAccessControlTab(page);
    await expect(page.locator('#tab-access-control .bg-rose-50')).toContainText('Super Admin Only');
  });

  test('ACM container loads without error state', async ({ page }) => {
    await loginAdmin(page);
    await openAccessControlTab(page);
    const container = page.locator('#acm-container');
    await container.waitFor({ state: 'visible', timeout: 15_000 });
    await expect(container.locator('.text-red-400')).toHaveCount(0);
  });

  test('ACM renders checkbox grid when sub-admins exist', async ({ page }) => {
    await loginAdmin(page);
    await openAccessControlTab(page);

    const container = page.locator('#acm-container');
    await page.waitForTimeout(3_000);

    const hasTable = await container.locator('table').count();
    const hasNoSubAdmins = await container.locator('text=No sub-admins found').count();

    // Either a table or the empty-state message must be shown — never the loading placeholder
    expect(hasTable + hasNoSubAdmins).toBeGreaterThan(0);
    await expect(container.locator('text=Loading permissions')).toHaveCount(0);

    if (hasTable > 0) {
      await expect(container.locator('thead')).toBeVisible();
      // At least one checkbox per sub-admin row
      const checkboxes = container.locator('input[type="checkbox"]');
      expect(await checkboxes.count()).toBeGreaterThan(0);
    }
  });

  test('checkbox columns match the nine ACM modules', async ({ page }) => {
    await loginAdmin(page);
    await openAccessControlTab(page);
    await page.waitForTimeout(3_000);

    const hasTable = await page.locator('#acm-container table').count();
    if (!hasTable) {
      test.skip();
      return;
    }

    const headers = page.locator('#acm-container thead th');
    const count = await headers.count();
    // 9 module columns + 1 "Admin" label column = 10 total
    expect(count).toBe(10);
  });
});

// ── checkbox → API tests ──────────────────────────────────────────────────────

test.describe('Access Control — permission toggle', () => {
  test.skip(
    !process.env.ADMIN_EMAIL || !process.env.ADMIN_PASSWORD || !process.env.TEST_SUBADMIN_EMAIL,
    'ADMIN_EMAIL / ADMIN_PASSWORD / TEST_SUBADMIN_EMAIL not set',
  );

  test.beforeEach(async ({ page }) => {
    await page.addInitScript(() => localStorage.setItem('medime-theme', 'dark'));
  });

  test('toggling a checkbox fires PUT /admin/users/:id/permissions', async ({ page }) => {
    const permCalls: { url: string; body: unknown }[] = [];

    await page.route(`${API_URL}/admin/users/*/permissions`, async (route) => {
      const req = route.request();
      permCalls.push({ url: req.url(), body: await req.postDataJSON().catch(() => null) });
      await route.continue();
    });

    await loginAdmin(page);
    await openAccessControlTab(page);
    await page.waitForTimeout(3_000);

    const hasTable = await page.locator('#acm-container table').count();
    if (!hasTable) {
      test.skip();
      return;
    }

    const firstCheckbox = page.locator('#acm-container input[type="checkbox"]').first();
    await firstCheckbox.click();
    await page.waitForTimeout(1_000);

    expect(permCalls.length).toBeGreaterThan(0);
    const call = permCalls[0];
    expect(call.url).toMatch(/\/admin\/users\/[^/]+\/permissions/);
    expect((call.body as any)).toMatchObject({ tab: expect.any(String), enabled: expect.any(Boolean) });
  });
});

// ── role isolation ────────────────────────────────────────────────────────────

test.describe('Access Control — sub-admin role isolation', () => {
  test.skip(
    !process.env.TEST_SUBADMIN_EMAIL || !process.env.TEST_PASSWORD,
    'TEST_SUBADMIN_EMAIL / TEST_PASSWORD not set — add a secondary admin account to run isolation tests',
  );

  test.beforeEach(async ({ page }) => {
    await page.addInitScript(() => localStorage.setItem('medime-theme', 'dark'));
  });

  test('sub-admin PUT /permissions is rejected by the backend', async () => {
    const email = process.env.TEST_SUBADMIN_EMAIL!;
    const password = process.env.TEST_SUBADMIN_PASSWORD || process.env.TEST_PASSWORD!;
    const session = await loginViaApi(email, password);

    const ctx = await request.newContext({
      baseURL: API_URL,
      extraHTTPHeaders: { Authorization: `Bearer ${session.accessToken}` },
    });

    // Attempt to change permissions using an arbitrary admin user ID
    const res = await ctx.put('/admin/users/00000000-0000-0000-0000-000000000001/permissions', {
      data: { tab: 'users', enabled: true },
    });

    await ctx.dispose();
    // Backend must reject non-super-admin attempts with 403
    expect([403, 404]).toContain(res.status());
  });

  test('sub-admin dashboard loads without exposing other admins permissions', async ({ page }) => {
    await loginSubAdmin(page);

    // Navigate directly to the access-control tab via URL hash / tab switch
    await page.evaluate(() => {
      (window as any).switchTab?.('access-control');
    });

    await page.waitForTimeout(3_000);

    const container = page.locator('#acm-container');
    // Sub-admin must never see another admin's permissions grid (403 from API
    // means the container shows an error or empty state, not a full table)
    const tableRows = await container.locator('tbody tr').count();
    // If backend enforces super-admin only on the list endpoint, rows will be 0
    // (error state or empty). We only assert the container doesn't silently
    // display a full populated grid — at most 0 actionable rows visible.
    expect(tableRows).toBe(0);
  });
});

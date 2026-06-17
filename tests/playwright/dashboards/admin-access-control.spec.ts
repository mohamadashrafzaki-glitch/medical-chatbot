/**
 * Admin Access Control Matrix — E2E Tests
 *
 * Required env vars:
 *   ADMIN_EMAIL             — super-admin email
 *   ADMIN_PASSWORD          — super-admin password
 *   TEST_SUBADMIN_EMAIL     — a secondary admin account for two-account tests
 *   TEST_SUBADMIN_PASSWORD  — defaults to TEST_PASSWORD if omitted
 *   TEST_DOCTOR_EMAIL       — any non-admin role for API auth enforcement test
 *   TEST_DOCTOR_PASSWORD    — defaults to TEST_PASSWORD if omitted
 *
 * Tests skip gracefully when credentials are absent.
 *
 * Route-intercept note: browser requests originate from admin.medime.dev, so
 * page.route uses a glob pattern matching any host (prefix "**") rather than
 * API_URL (which points at medime.dev) to match the correct origin.
 */
import { test, expect, request } from '@playwright/test';
import { ADMIN_URL, API_URL } from '../playwright.config';
import { loginViaApi, seedSession } from '../fixtures/auth';

// ── helpers ───────────────────────────────────────────────────────────────────

async function loginAdmin(page: any) {
  const session = await loginViaApi(process.env.ADMIN_EMAIL!, process.env.ADMIN_PASSWORD!);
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
  // Wait for loadAccessControl() to resolve
  await page.waitForLoadState('networkidle', { timeout: 15_000 });
}

// ── super-admin view ──────────────────────────────────────────────────────────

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

  test('ACM renders table or empty-state — never stuck on loading placeholder', async ({ page }) => {
    await loginAdmin(page);
    await openAccessControlTab(page);

    const container = page.locator('#acm-container');

    // loadAccessControl() renders one of two healthy terminal states: a table
    // (sub-admins exist) or the "No sub-admins found." empty-state (none exist).
    // Wait for whichever settles so the counts below don't race the async render.
    // The error state ("Failed to load permissions.") is NOT awaited here — it
    // never satisfies this condition, so a real load failure still fails the test.
    await expect
      .poll(
        async () =>
          (await container.locator('table').count()) +
          (await container.locator('text=No sub-admins found').count()),
        { timeout: 15_000 },
      )
      .toBeGreaterThan(0);

    const hasTable = await container.locator('table').count();
    const hasNoSubAdmins = await container.locator('text=No sub-admins found').count();

    expect(hasTable + hasNoSubAdmins).toBeGreaterThan(0);
    await expect(container.locator('text=Loading permissions')).toHaveCount(0);

    if (hasTable > 0) {
      await expect(container.locator('thead')).toBeVisible();
      const checkboxes = container.locator('input[type="checkbox"]');
      expect(await checkboxes.count()).toBeGreaterThan(0);
    }
  });

  test('checkbox columns match the nine ACM modules', async ({ page }) => {
    await loginAdmin(page);
    await openAccessControlTab(page);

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

    // Browser fetches /api/... relative to admin.medime.dev — NOT to API_URL (medime.dev/api).
    // Use ** glob so the intercept matches regardless of origin.
    await page.route('**/api/admin/users/*/permissions', async (route) => {
      const req = route.request();
      if (req.method() === 'PUT') {
        permCalls.push({ url: req.url(), body: await req.postDataJSON().catch(() => null) });
        await route.fulfill({
          status: 200,
          contentType: 'application/json',
          body: JSON.stringify({ message: 'Permission updated', permissions: {} }),
        });
      } else {
        await route.continue();
      }
    });

    await loginAdmin(page);
    await openAccessControlTab(page);

    const hasTable = await page.locator('#acm-container table').count();
    if (!hasTable) {
      test.skip();
      return;
    }

    const responsePromise = page.waitForResponse(
      (r: any) => r.url().includes('/permissions') && r.request().method() === 'PUT',
      { timeout: 10_000 },
    );
    await page.locator('#acm-container input[type="checkbox"]').first().click();
    await responsePromise;

    expect(permCalls.length).toBeGreaterThan(0);
    expect(permCalls[0].url).toMatch(/\/admin\/users\/[^/]+\/permissions/);
    expect(permCalls[0].body as any).toMatchObject({
      tab: expect.any(String),
      enabled: expect.any(Boolean),
    });
  });

  test('sub-admin row contains exactly 9 checkboxes', async ({ page }) => {
    await loginAdmin(page);
    await openAccessControlTab(page);

    const subEmail = process.env.TEST_SUBADMIN_EMAIL!;
    const row = page.locator('#acm-container table tbody tr').filter({ hasText: subEmail });
    await expect(row).toBeVisible({ timeout: 10_000 });

    const checkboxes = row.locator('input[type="checkbox"]');
    await expect(checkboxes).toHaveCount(9);
  });

  test('toggle payload contains tab name and boolean enabled flag', async ({ page }) => {
    const bodies: Array<{ tab: string; enabled: boolean }> = [];

    await page.route('**/api/admin/users/*/permissions', async (route) => {
      const req = route.request();
      if (req.method() === 'PUT') {
        const raw = req.postData();
        if (raw) bodies.push(JSON.parse(raw));
        await route.fulfill({
          status: 200,
          contentType: 'application/json',
          body: JSON.stringify({ message: 'Permission updated', permissions: {} }),
        });
      } else {
        await route.continue();
      }
    });

    await loginAdmin(page);
    await openAccessControlTab(page);

    const subEmail = process.env.TEST_SUBADMIN_EMAIL!;
    const row = page.locator('#acm-container table tbody tr').filter({ hasText: subEmail });
    await expect(row).toBeVisible({ timeout: 10_000 });

    const firstCheckbox = row.locator('input[type="checkbox"]').first();
    const wasBefore = await firstCheckbox.isChecked();

    const responsePromise = page.waitForResponse(
      (r: any) => r.url().includes('/permissions') && r.request().method() === 'PUT',
      { timeout: 10_000 },
    );
    await firstCheckbox.click();
    await responsePromise;

    expect(bodies.length).toBeGreaterThanOrEqual(1);
    // first column is 'overview' per ACM_TABS order in admin-dashboard.js
    expect(bodies[0].tab).toBe('overview');
    expect(bodies[0].enabled).toBe(!wasBefore);
  });
});

// ── sub-admin perspective ─────────────────────────────────────────────────────

test.describe('Access Control — sub-admin perspective', () => {
  test.skip(
    !process.env.TEST_SUBADMIN_EMAIL,
    'TEST_SUBADMIN_EMAIL not set — add a secondary admin account to run isolation tests',
  );

  test.beforeEach(async ({ page }) => {
    await page.addInitScript(() => localStorage.setItem('medime-theme', 'dark'));
  });

  test('sub-admin can open the Access Control tab', async ({ page }) => {
    await loginSubAdmin(page);
    await page.locator('#profile-btn').click();
    await expect(page.locator('#profile-menu button:has-text("Access Control")')).toBeVisible({ timeout: 5_000 });
    await page.locator('#profile-menu button:has-text("Access Control")').click();
    await expect(page.locator('#tab-access-control')).toBeVisible({ timeout: 10_000 });
  });

  test('sub-admin matrix excludes their own email (self-filter)', async ({ page }) => {
    const subEmail = process.env.TEST_SUBADMIN_EMAIL!;
    await loginSubAdmin(page);
    await openAccessControlTab(page);

    // loadAccessControl() filters u.email !== me.email — sub-admin must not see themselves
    const selfRows = page.locator('#acm-container table tbody tr').filter({ hasText: subEmail });
    expect(await selfRows.count()).toBe(0);
  });

  test('sub-admin matrix ACM container loads without error state', async ({ page }) => {
    await loginSubAdmin(page);
    await openAccessControlTab(page);
    await expect(page.locator('#acm-container .text-red-400')).toHaveCount(0);
  });
});

// ── API auth enforcement ──────────────────────────────────────────────────────

test.describe('Access Control — API auth enforcement', () => {
  test('PUT /permissions returns 401/403/429 without Authorization header', async () => {
    const ctx = await request.newContext();
    const res = await ctx.put(
      `${API_URL}/admin/users/00000000-0000-0000-0000-000000000001/permissions`,
      { data: { tab: 'overview', enabled: false } },
    );
    await ctx.dispose();
    // 401/403 = unauthenticated; 429 = rate limiter fires before auth check
    expect([401, 403, 429]).toContain(res.status());
  });

  test('PUT /permissions returns 403 for non-admin role', async () => {
    test.skip(
      !process.env.TEST_DOCTOR_EMAIL,
      'TEST_DOCTOR_EMAIL not set',
    );
    const doctorEmail = process.env.TEST_DOCTOR_EMAIL!;
    const doctorPass = process.env.TEST_DOCTOR_PASSWORD || process.env.TEST_PASSWORD || '';

    const loginCtx = await request.newContext();
    const loginRes = await loginCtx.post(`${API_URL}/auth/login`, {
      data: { email: doctorEmail, password: doctorPass },
    });

    if (!loginRes.ok()) { await loginCtx.dispose(); test.skip(); return; }

    // Read the body BEFORE disposing the context — dispose() frees the response,
    // after which loginRes.json() throws "Response has been disposed".
    const { accessToken } = await loginRes.json();
    await loginCtx.dispose();
    const ctx = await request.newContext();
    const res = await ctx.put(
      `${API_URL}/admin/users/00000000-0000-0000-0000-000000000001/permissions`,
      {
        data: { tab: 'overview', enabled: false },
        headers: { Authorization: `Bearer ${accessToken}` },
      },
    );
    await ctx.dispose();
    expect([401, 403]).toContain(res.status());
  });
});

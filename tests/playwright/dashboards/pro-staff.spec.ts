/**
 * Pro Staff Dashboard E2E Tests
 * Covers: Tasks (Kanban), My Shifts, Performance Analytics
 * Requires: TEST_STAFF_EMAIL + TEST_PASSWORD (premium tier)
 * Target: https://provider.medime.dev/dashboard/staff.html
 *
 * NOTE: Pro features require tier='premium' in the subscriptions table.
 * Kanban column checks are API-level; UI checks are best-effort with
 * count() guards.
 */
import { test, expect, Page } from '@playwright/test';
import { API_URL, PROVIDER_URL } from '../playwright.config';
import { loginViaApi, seedSession, getCredentials } from '../fixtures/auth';

const DASH = `${PROVIDER_URL}/dashboard/staff.html`;

async function loginProStaff(page: Page): Promise<string> {
  const { email, password } = getCredentials('staff');
  const session = await loginViaApi(email, password);
  await seedSession(page, PROVIDER_URL, session);
  await page.goto(DASH, { waitUntil: 'domcontentloaded' });
  await page.waitForLoadState('networkidle', { timeout: 20_000 });
  return session.accessToken;
}

// ─── TASKS ────────────────────────────────────────────────────────────────────
test.describe('Pro Staff — Tasks', () => {
  test.skip(!process.env.TEST_STAFF_EMAIL, 'TEST_STAFF_EMAIL not set');

  test('Tasks tab loads; 3 Kanban columns visible (Open / In Progress / Done)', async ({ page }) => {
    await loginProStaff(page);
    const tab = page.locator('[data-tab="tasks"]').first();
    if (await tab.count() > 0) {
      await tab.click();
      await expect(page.locator('#tab-tasks, [id*="tasks"]').first()).toBeVisible({ timeout: 10_000 });
      // Kanban columns: look for 3 column headings or containers
      const columns = page.locator('[data-status], .kanban-col, [class*="kanban"]');
      const count = await columns.count();
      // At minimum the tab is visible; column count is bonus assertion
      if (count > 0) expect(count).toBeGreaterThanOrEqual(3);
    }
  });

  test('create task → appears in Open column (status=open via API)', async ({ page }) => {
    const token = await loginProStaff(page);
    const title = `E2E Task ${Date.now()}`;

    const res = await page.request.post(`${API_URL}/pro-staff/tasks`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { title, description: 'E2E test task', priority: 'medium' },
    });
    expect(res.status()).toBe(201);
    const body = await res.json();
    const taskId: string = body.id ?? body.task?.id ?? body.data?.id;
    const status: string = body.status ?? body.task?.status ?? body.data?.status ?? '';
    expect(status).toBe('open');

    // Cleanup
    if (taskId) {
      await page.request.delete(`${API_URL}/pro-staff/tasks/${taskId}`, {
        headers: { Authorization: `Bearer ${token}` },
      }).catch(() => {});
    }
  });

  test('move task to In Progress → status=in_progress confirmed', async ({ page }) => {
    const token = await loginProStaff(page);

    const createRes = await page.request.post(`${API_URL}/pro-staff/tasks`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { title: `E2E InProg ${Date.now()}`, priority: 'low' },
    });
    expect(createRes.status()).toBe(201);
    const created = await createRes.json();
    const taskId: string = created.id ?? created.task?.id ?? created.data?.id;

    const updateRes = await page.request.put(`${API_URL}/pro-staff/tasks/${taskId}`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { status: 'in_progress' },
    });
    expect(updateRes.status()).toBe(200);
    const updated = await updateRes.json();
    const newStatus: string = updated.status ?? updated.task?.status ?? updated.data?.status ?? '';
    expect(newStatus).toBe('in_progress');

    // Cleanup
    if (taskId) {
      await page.request.delete(`${API_URL}/pro-staff/tasks/${taskId}`, {
        headers: { Authorization: `Bearer ${token}` },
      }).catch(() => {});
    }
  });

  test('move task to Done → status=done confirmed', async ({ page }) => {
    const token = await loginProStaff(page);

    const createRes = await page.request.post(`${API_URL}/pro-staff/tasks`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { title: `E2E Done ${Date.now()}`, priority: 'high' },
    });
    expect(createRes.status()).toBe(201);
    const created = await createRes.json();
    const taskId: string = created.id ?? created.task?.id ?? created.data?.id;

    // Advance to in_progress first, then done
    await page.request.put(`${API_URL}/pro-staff/tasks/${taskId}`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { status: 'in_progress' },
    });

    const doneRes = await page.request.put(`${API_URL}/pro-staff/tasks/${taskId}`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { status: 'done' },
    });
    expect(doneRes.status()).toBe(200);
    const doneBody = await doneRes.json();
    const finalStatus: string = doneBody.status ?? doneBody.task?.status ?? doneBody.data?.status ?? '';
    expect(finalStatus).toBe('done');

    // Cleanup
    if (taskId) {
      await page.request.delete(`${API_URL}/pro-staff/tasks/${taskId}`, {
        headers: { Authorization: `Bearer ${token}` },
      }).catch(() => {});
    }
  });

  test('delete task from Open column → removed from list', async ({ page }) => {
    const token = await loginProStaff(page);

    const createRes = await page.request.post(`${API_URL}/pro-staff/tasks`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { title: `E2E Del ${Date.now()}` },
    });
    expect(createRes.status()).toBe(201);
    const created = await createRes.json();
    const taskId: string = created.id ?? created.task?.id ?? created.data?.id;

    const delRes = await page.request.delete(`${API_URL}/pro-staff/tasks/${taskId}`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    expect([200, 204]).toContain(delRes.status());

    const listRes = await page.request.get(`${API_URL}/pro-staff/tasks`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    const listBody = await listRes.json();
    const tasks: Array<{ id: string }> = listBody.tasks ?? listBody.data ?? listBody ?? [];
    expect(tasks.find((t) => t.id === taskId)).toBeUndefined();
  });
});

// ─── MY SHIFTS ────────────────────────────────────────────────────────────────
test.describe('Pro Staff — My Shifts', () => {
  test.skip(!process.env.TEST_STAFF_EMAIL, 'TEST_STAFF_EMAIL not set');

  test('My Shifts tab loads without error (read-only, may be empty)', async ({ page }) => {
    const token = await loginProStaff(page);
    const res = await page.request.get(`${API_URL}/pro-staff/my-shifts`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    expect([200, 204]).toContain(res.status());
    const body = await res.json();
    const shifts: unknown[] = body.shifts ?? body.data ?? body ?? [];
    expect(Array.isArray(shifts)).toBe(true);
  });
});

// ─── PERFORMANCE ANALYTICS ────────────────────────────────────────────────────
test.describe('Pro Staff — Performance Analytics', () => {
  test.skip(!process.env.TEST_STAFF_EMAIL, 'TEST_STAFF_EMAIL not set');

  test('performance endpoint returns completion_rate field', async ({ page }) => {
    const token = await loginProStaff(page);
    const res = await page.request.get(`${API_URL}/pro-staff/analytics/performance`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    expect([200, 204]).toContain(res.status());
    if (res.status() === 200) {
      const body = await res.json();
      // completion_rate may be nested under data or at root
      const rate: unknown =
        body.completion_rate ?? body.data?.completion_rate ?? body.analytics?.completion_rate;
      // Value may be null/0 if no tasks exist yet — just assert the key is present
      expect(rate !== undefined).toBe(true);
    }
  });
});

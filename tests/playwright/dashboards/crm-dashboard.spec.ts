/**
 * CRM Dashboard E2E Tests
 * Verifies: subscription gate, content rendering, nav clickability.
 * Requires: ADMIN_EMAIL, ADMIN_PASSWORD env vars
 * Target: https://admin.medime.dev/dashboard/crm.html
 *
 * NOTE: The subscription gate check in crm.js uses `e?.status === 403`, but
 * api.request() throws `new Error(msg)` (no .status property). This means the
 * gate never fires on 403 — the "subscription gate" test will fail until that
 * is fixed in website/js/crm.js or website/js/api.js.
 */
import { test, expect } from '@playwright/test';
import { ADMIN_URL } from '../playwright.config';
import { loginViaApi, seedSession, getCredentials } from '../fixtures/auth';

const CRM_URL = `${ADMIN_URL}/dashboard/crm.html`;

const MOCK_STAGES = {
  stages: [
    { id: 1, stage_key: 'lead',      label: 'Lead',      color: '#64748b', position: 0 },
    { id: 2, stage_key: 'qualified', label: 'Qualified',  color: '#0d9488', position: 1 },
    { id: 3, stage_key: 'proposal',  label: 'Proposal',   color: '#7c3aed', position: 2 },
    { id: 4, stage_key: 'won',       label: 'Won',        color: '#16a34a', position: 3 },
  ],
};

const MOCK_CONTACTS   = { contacts: [], total: 0 };
const MOCK_TASKS      = { tasks: [] };
const MOCK_ANALYTICS  = { stage_distribution: [], task_completion: { rate: 0 }, total: 0 };

async function loginAdmin(page: any) {
  const { email, password } = getCredentials('admin');
  const session = await loginViaApi(email, password);
  await seedSession(page, ADMIN_URL, session);
}

test.describe('CRM dashboard', () => {
  test.skip(!process.env.ADMIN_EMAIL, 'ADMIN_EMAIL not set');

  test('page loads without JS errors', async ({ page }) => {
    const consoleErrors: string[] = [];
    page.on('console', msg => {
      if (msg.type() === 'error') consoleErrors.push(msg.text());
    });
    await loginAdmin(page);
    await page.route('**/api/crm/**', route =>
      route.fulfill({ status: 200, contentType: 'application/json', body: JSON.stringify({ stages: [], contacts: [], tasks: [], total: 0 }) })
    );
    await page.goto(CRM_URL, { waitUntil: 'domcontentloaded' });
    await page.waitForLoadState('networkidle', { timeout: 20_000 });
    const nonFaviconErrors = consoleErrors.filter(e => !e.includes('favicon'));
    expect(nonFaviconErrors).toHaveLength(0);
  });

  // TODO(bug): crm.js checks `e?.status === 403` but api.request throws
  // `new Error(msg)` with no .status. Gate will not appear until one of these
  // is fixed. This test documents the intended behavior.
  test('subscription gate visible when API returns 403', async ({ page }) => {
    await loginAdmin(page);
    await page.route('**/crm/stages', route =>
      route.fulfill({
        status: 403,
        contentType: 'application/json',
        body: JSON.stringify({ error: 'Pro subscription required' }),
      })
    );
    await page.goto(CRM_URL, { waitUntil: 'domcontentloaded' });
    await page.waitForLoadState('networkidle', { timeout: 20_000 });
    await expect(page.locator('text=Pro Subscription Required')).toBeVisible({ timeout: 10_000 });
    await expect(page.locator('text=Upgrade to access')).toBeVisible({ timeout: 5_000 });
  });

  test('CRM content renders with active subscription mock', async ({ page }) => {
    await loginAdmin(page);
    await page.route('**/crm/stages', route =>
      route.fulfill({ status: 200, contentType: 'application/json', body: JSON.stringify(MOCK_STAGES) })
    );
    await page.route('**/crm/contacts**', route =>
      route.fulfill({ status: 200, contentType: 'application/json', body: JSON.stringify(MOCK_CONTACTS) })
    );
    await page.goto(CRM_URL, { waitUntil: 'domcontentloaded' });
    await page.waitForLoadState('networkidle', { timeout: 20_000 });
    await expect(page.locator('.crm-layout')).toBeVisible({ timeout: 10_000 });
    await expect(page.locator('.kanban-board')).toBeVisible({ timeout: 10_000 });
    await expect(page.locator('.kanban-col')).toHaveCount(4, { timeout: 10_000 });
  });

  test('navigation items switch views', async ({ page }) => {
    await loginAdmin(page);
    await page.route('**/crm/stages', route =>
      route.fulfill({ status: 200, contentType: 'application/json', body: JSON.stringify(MOCK_STAGES) })
    );
    await page.route('**/crm/**', route =>
      route.fulfill({
        status: 200,
        contentType: 'application/json',
        body: JSON.stringify({ ...MOCK_CONTACTS, ...MOCK_TASKS, ...MOCK_ANALYTICS }),
      })
    );
    await page.goto(CRM_URL, { waitUntil: 'domcontentloaded' });
    await page.waitForLoadState('networkidle', { timeout: 20_000 });

    await page.locator('.crm-nav-item[data-view="contacts"]').click();
    await expect(page.locator('#view-contacts')).toBeVisible({ timeout: 5_000 });

    await page.locator('.crm-nav-item[data-view="tasks"]').click();
    await expect(page.locator('#view-tasks')).toBeVisible({ timeout: 5_000 });

    await page.locator('.crm-nav-item[data-view="analytics"]').click();
    await expect(page.locator('#view-analytics')).toBeVisible({ timeout: 5_000 });

    await page.locator('.crm-nav-item[data-view="pipeline"]').click();
    await expect(page.locator('#view-pipeline')).toBeVisible({ timeout: 5_000 });
  });

  test('key CRM widgets visible on load', async ({ page }) => {
    await loginAdmin(page);
    await page.route('**/crm/stages', route =>
      route.fulfill({ status: 200, contentType: 'application/json', body: JSON.stringify(MOCK_STAGES) })
    );
    await page.route('**/crm/contacts**', route =>
      route.fulfill({ status: 200, contentType: 'application/json', body: JSON.stringify(MOCK_CONTACTS) })
    );
    await page.goto(CRM_URL, { waitUntil: 'domcontentloaded' });
    await page.waitForLoadState('networkidle', { timeout: 20_000 });

    await expect(page.locator('.crm-sidebar')).toBeVisible();
    await expect(page.locator('.crm-topbar-title')).toContainText('Pipeline');
    await expect(page.locator('#crm-topbar-actions button').first()).toBeVisible();
    await expect(page.locator('.crm-nav-item').first()).toHaveClass(/active/);
    await expect(page.locator('a:has-text("Back")')).toBeVisible();
  });
});

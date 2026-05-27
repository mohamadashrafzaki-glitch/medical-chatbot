/**
 * Pharmacy Real-time Order Updates
 *
 * Spec: pharmacy fulfills order → verify `refill_update` Socket.IO event
 * updates pharmacy dashboard UI in real time.
 *
 * Event shape (from notifications tentacle CONTEXT.md):
 *   { orderId: string, orderNumber: string, status: string }
 *
 * Event flow:
 *   pharmacy.routes.js  PUT /pharmacy/orders/:id/fulfill
 *     → emitToUser(app, patientId, 'refill_update', payload)
 *       → pharmacy-dashboard.js  _socket.on('refill_update', handler)
 *           → loadOrders()  ← reloads orders table from API
 *           → showToast()   ← shows status notification
 *
 * Injection strategy: call socket.listeners('refill_update')[i](payload)
 * directly so the UI-update assertion does not depend on a real order existing
 * in the DB, while still exercising the full loadOrders() → API → DOM path.
 *
 * Requires: TEST_PHARMACY_EMAIL, TEST_PASSWORD (or TEST_PHARMACY_PASSWORD)
 * Target:   PROVIDER_URL env var (default: https://provider.medime.dev)
 */
import { test, expect, Page } from '@playwright/test';
import { PROVIDER_URL } from '../playwright.config';
import { loginViaApi, seedSession, getCredentials } from '../fixtures/auth';

test.describe('Pharmacy real-time order updates via refill_update socket event', () => {
  test.skip(!process.env.TEST_PHARMACY_EMAIL, 'TEST_PHARMACY_EMAIL not set');

  test.beforeEach(async ({ page }) => {
    await page.addInitScript(() => localStorage.setItem('medime-theme', 'dark'));
  });

  async function loginPharmacy(page: Page): Promise<void> {
    const { email, password } = getCredentials('pharmacy');
    const session = await loginViaApi(email, password);
    await seedSession(page, PROVIDER_URL, session);
    await page.goto(`${PROVIDER_URL}/dashboard/pharmacy.html`, { waitUntil: 'domcontentloaded' });
    await page.waitForLoadState('networkidle', { timeout: 20_000 });
  }

  // ── T1: listener registration ─────────────────────────────────────────────
  test('pharmacy-dashboard.js registers refill_update listener on _pharmacySocket', async ({ page }) => {
    await loginPharmacy(page);

    // Socket object must be created and exposed
    const socketExists = await page.waitForFunction(
      () => !!(window as any)._pharmacySocket,
      { timeout: 10_000 }
    ).then(() => true).catch(() => false);
    expect(socketExists, 'window._pharmacySocket must be set by pharmacy-dashboard.js').toBe(true);

    // refill_update listener must be registered before any event arrives
    const handlerCount = await page.evaluate(() => {
      const socket = (window as any)._pharmacySocket;
      return (socket?.listeners?.('refill_update') as unknown[])?.length ?? 0;
    });
    expect(
      handlerCount,
      'pharmacy-dashboard.js must call _socket.on("refill_update", …)'
    ).toBeGreaterThan(0);
  });

  // ── T2: real-time UI update ───────────────────────────────────────────────
  test('refill_update event reloads orders table and shows toast with order status', async ({ page }) => {
    await loginPharmacy(page);

    // Socket must authenticate and connect (JWT auth layer)
    const connected = await page.waitForFunction(
      () => (window as any)._pharmacySocket?.connected === true,
      { timeout: 10_000 }
    ).then(() => true).catch(() => false);
    expect(
      connected,
      'Socket must connect so the real-time delivery path is live'
    ).toBe(true);

    // Inject refill_update + capture the orders API call it triggers in parallel.
    // waitForResponse is registered before evaluate so the request is not missed.
    const [ordersResponse] = await Promise.all([
      page.waitForResponse(
        resp =>
          resp.url().includes('/pharmacy/orders') &&
          resp.request().method() === 'GET',
        { timeout: 8_000 }
      ),
      page.evaluate(() => {
        const socket = (window as any)._pharmacySocket;
        const handlers = (socket?.listeners?.('refill_update') as Function[]) ?? [];
        handlers.forEach(h =>
          h({
            orderId: 'e2e-test-order-id',
            orderNumber: 'ORD-E2E-01',
            status: 'fulfilled',
          })
        );
      }),
    ]);

    // loadOrders() was called — backend responded successfully
    expect(ordersResponse.status()).toBe(200);

    // Toast appeared with correct order number and new status
    const toast = page.locator('.toast');
    await expect(toast).toBeVisible({ timeout: 5_000 });
    await expect(toast).toContainText('ORD-E2E-01');
    await expect(toast).toContainText('fulfilled');

    // Orders table skeleton cleared (loadOrders() completed its API round-trip)
    await expect(
      page.locator('#orders-tbody .sk-row').first()
    ).not.toBeVisible({ timeout: 8_000 });
    await expect(page.locator('#orders-tbody')).toBeAttached();

    // Stat counters show numeric values (skeleton placeholders replaced by real data)
    const pendingText = (await page.locator('#stat-pending').textContent()) ?? '';
    const fulfilledText = (await page.locator('#stat-fulfilled').textContent()) ?? '';
    expect(pendingText.trim()).toMatch(/^\d+$/);
    expect(fulfilledText.trim()).toMatch(/^\d+$/);
  });

  // ── T3: processing-status variant ────────────────────────────────────────
  test('refill_update with status "processing" shows processing toast and reloads', async ({ page }) => {
    await loginPharmacy(page);

    const connected = await page.waitForFunction(
      () => (window as any)._pharmacySocket?.connected === true,
      { timeout: 10_000 }
    ).then(() => true).catch(() => false);
    expect(connected, 'Socket must connect').toBe(true);

    const [response] = await Promise.all([
      page.waitForResponse(
        resp =>
          resp.url().includes('/pharmacy/orders') &&
          resp.request().method() === 'GET',
        { timeout: 8_000 }
      ),
      page.evaluate(() => {
        const socket = (window as any)._pharmacySocket;
        const handlers = (socket?.listeners?.('refill_update') as Function[]) ?? [];
        handlers.forEach(h =>
          h({
            orderId: 'e2e-processing-order-id',
            orderNumber: 'ORD-E2E-02',
            status: 'processing',
          })
        );
      }),
    ]);

    expect(response.status()).toBe(200);

    const toast = page.locator('.toast');
    await expect(toast).toBeVisible({ timeout: 5_000 });
    await expect(toast).toContainText('ORD-E2E-02');
    await expect(toast).toContainText('processing');

    await expect(
      page.locator('#orders-tbody .sk-row').first()
    ).not.toBeVisible({ timeout: 8_000 });
  });
});

/**
 * Pharmacy Real-time Order Updates
 *
 * Spec: pharmacy fulfills order → verify `refill_update` Socket.IO event
 * updates pharmacy dashboard UI in real time.
 *
 * Event shape (notifications tentacle CONTEXT.md):
 *   { orderId: string, orderNumber: string, status: string }
 *
 * Event emitters (backend):
 *   pharmacy.routes.js  PUT /pharmacy/orders/:id/fulfill
 *   pharmacy.routes.js  PUT /pharmacy/orders/:id/status
 *   refills.routes.js   PUT /refills/orders/:id/status
 *
 * Normally the event targets the PATIENT who placed the order. However,
 * pharmacy-dashboard.js also subscribes to refill_update — this spec
 * exercises that handler directly via listener injection so tests do not
 * depend on a real order existing in the DB.
 *
 * Event flow in pharmacy-dashboard.js:
 *   _socket.on('refill_update', handler)
 *     → loadOrders()    ← reloads orders table via GET /pharmacy/orders
 *     → showToast()     ← "Order #<orderNumber> updated: <status>"
 *
 * Injection strategy: call socket.listeners('refill_update')[i](payload)
 * directly — exercises the full loadOrders() → API → DOM path without
 * a real Socket.IO event delivery.
 *
 * Requires: TEST_PHARMACY_EMAIL, TEST_PASSWORD (or TEST_PHARMACY_PASSWORD)
 * Target:   PROVIDER_URL env var (default: https://provider.medime.dev)
 */
import { test, expect, Page } from '@playwright/test';
import { PROVIDER_URL } from '../playwright.config';
import { loginViaApi, seedSession, getCredentials } from '../fixtures/auth';

const SKIP_REASON = 'TEST_PHARMACY_EMAIL not set — skipping pharmacy realtime tests';

test.describe('Pharmacy real-time order updates via refill_update socket event', () => {
  test.skip(!process.env.TEST_PHARMACY_EMAIL, SKIP_REASON);

  async function loginPharmacy(page: Page): Promise<void> {
    // Pre-accept cookie consent so the fixed bottom banner never overlays the
    // dashboard, and so it cannot intercept any later interaction.
    await page.addInitScript(() =>
      localStorage.setItem('medime-cookie-consent', 'accepted'),
    );
    const { email, password } = getCredentials('pharmacy');
    const session = await loginViaApi(email, password);
    await seedSession(page, PROVIDER_URL, session);
    await page.goto(`${PROVIDER_URL}/dashboard/pharmacy.html`, { waitUntil: 'domcontentloaded' });
    // A live Socket.IO connection can keep the network busy so 'networkidle'
    // never settles — treat it as best-effort, not a hard gate.
    await page.waitForLoadState('networkidle', { timeout: 20_000 }).catch(() => {});
  }

  // ── T1: listener registration ─────────────────────────────────────────────
  test('pharmacy-dashboard.js registers refill_update listener on _pharmacySocket', async ({ page }) => {
    await loginPharmacy(page);

    const socketExists = await page.waitForFunction(
      () => !!(window as any)._pharmacySocket,
      { timeout: 10_000 }
    ).then(() => true).catch(() => false);
    expect(socketExists, 'window._pharmacySocket must be set by pharmacy-dashboard.js').toBe(true);

    const handlerCount = await page.evaluate(() => {
      const socket = (window as any)._pharmacySocket;
      return (socket?.listeners?.('refill_update') as unknown[])?.length ?? 0;
    });
    expect(
      handlerCount,
      'pharmacy-dashboard.js must call _socket.on("refill_update", …)'
    ).toBeGreaterThan(0);
  });

  // ── T2: fulfilled status — real-time UI update ────────────────────────────
  test('refill_update event reloads orders table and shows toast with order status', async ({ page }) => {
    await loginPharmacy(page);

    // Wait for socket to exist (may not connect if server has no open rooms for this role)
    await page.waitForFunction(
      () => !!(window as any)._pharmacySocket,
      { timeout: 10_000 }
    );

    // Register waitForResponse before injecting — avoids race where the request completes
    // before Playwright starts listening.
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

    expect(ordersResponse.status()).toBe(200);

    // showToast(`Order #${data.orderNumber} updated: ${data.status}`)
    const toast = page.locator('.toast');
    await expect(toast).toBeVisible({ timeout: 5_000 });
    await expect(toast).toContainText('ORD-E2E-01');
    await expect(toast).toContainText('fulfilled');

    // Skeleton rows are replaced once loadOrders() resolves
    await expect(
      page.locator('#orders-tbody .sk-row').first()
    ).not.toBeVisible({ timeout: 8_000 });
    await expect(page.locator('#orders-tbody')).toBeAttached();

    // Stat counters contain numeric values (not placeholders)
    const pendingText = (await page.locator('#stat-pending').textContent()) ?? '';
    const fulfilledText = (await page.locator('#stat-fulfilled').textContent()) ?? '';
    expect(pendingText.trim()).toMatch(/^\d+$/);
    expect(fulfilledText.trim()).toMatch(/^\d+$/);
  });

  // ── T3: processing-status variant ────────────────────────────────────────
  test('refill_update with status "processing" shows processing toast and reloads', async ({ page }) => {
    await loginPharmacy(page);

    await page.waitForFunction(
      () => !!(window as any)._pharmacySocket,
      { timeout: 10_000 }
    );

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

  // ── T4: fulfillOrder button → PUT /pharmacy/orders/:id/fulfill ───────────
  // Tests the upstream action that causes the backend to emit refill_update.
  // Runs only when at least one pending order exists in the live DB.
  test('clicking Process button on pending order calls PUT /pharmacy/orders/:id/fulfill', async ({ page }) => {
    await loginPharmacy(page);

    // Wait for orders table to fully load (skeleton gone)
    await expect(
      page.locator('#orders-tbody .sk-row').first()
    ).not.toBeVisible({ timeout: 12_000 });

    const processBtn = page.locator('#orders-tbody button', { hasText: 'Process' }).first();
    const hasPending = await processBtn.isVisible().catch(() => false);

    if (!hasPending) {
      test.skip(); // No pending orders in live DB — can't exercise this path
      return;
    }

    const [fulfillResponse] = await Promise.all([
      page.waitForResponse(
        resp =>
          resp.url().includes('/pharmacy/orders/') &&
          resp.url().includes('/fulfill') &&
          resp.request().method() === 'PUT',
        { timeout: 8_000 }
      ),
      processBtn.click(),
    ]);

    expect(fulfillResponse.status()).toBe(200);

    // fulfillOrder() also shows a toast and reloads the table
    const toast = page.locator('.toast');
    await expect(toast).toBeVisible({ timeout: 5_000 });

    await expect(
      page.locator('#orders-tbody .sk-row').first()
    ).not.toBeVisible({ timeout: 8_000 });
  });
});

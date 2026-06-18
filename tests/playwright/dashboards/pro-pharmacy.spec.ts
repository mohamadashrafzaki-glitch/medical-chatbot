/**
 * Pro Pharmacy Dashboard E2E Tests
 * Covers: Suppliers, Purchase Orders, Batch Lots, Reorder Alerts, Inventory Analytics
 * Requires: TEST_PHARMACY_EMAIL + TEST_PASSWORD (premium tier)
 * Target: https://provider.medime.dev/dashboard/pharmacy.html
 *
 * NOTE: Pro features require tier='premium' in the subscriptions table.
 * CRUD tests use direct API calls; UI tab checks verify the tab is reachable.
 *
 * Routes write to the real deployed schema:
 *   suppliers.email_encrypted / phone_encrypted (AES-256-CBC at the app layer),
 *   purchase_order_items.po_id, medication_batch_lots(inventory_item_id, lot_number,
 *   batch_number), and analytics joins on refill_order_items.order_id /
 *   purchase_order_items.po_id. Each write asserts real success (201/200) and the
 *   named response wrapper.
 */
import { test, expect, Page } from '@playwright/test';
import { API_URL, PROVIDER_URL } from '../playwright.config';
import { loginViaApi, seedSession, getCredentials } from '../fixtures/auth';
import { ciHeaders } from '../fixtures/ci';

const DASH = `${PROVIDER_URL}/dashboard/pharmacy.html`;
const NIL_UUID = '00000000-0000-0000-0000-000000000000';
const AUTH = (token: string) => ({ ...ciHeaders, Authorization: `Bearer ${token}` });

async function loginProPharmacy(page: Page): Promise<string> {
  const { email, password } = getCredentials('pharmacy');
  const session = await loginViaApi(email, password);
  await seedSession(page, PROVIDER_URL, session);
  await page.goto(DASH, { waitUntil: 'domcontentloaded' });
  return session.accessToken;
}

// Create a real inventory item (FK target for batch lots + reorder alerts) via the
// core pharmacy route. Returns the new inventory item id.
async function createInventoryItem(page: Page, token: string, label: string): Promise<string> {
  const invRes = await page.request.post(`${API_URL}/pharmacy/inventory`, {
    headers: AUTH(token),
    data: {
      medicationName: `${label} ${Date.now()}`,
      dosage: '10mg',
      quantityInStock: 5,
      unitPrice: 1.5,
      reorderLevel: 10,
    },
  });
  expect(invRes.status()).toBe(201);
  const invItem = await invRes.json();
  return invItem.id ?? invItem.data?.id;
}

// Create a real supplier and return its id.
async function createSupplier(page: Page, token: string, name: string): Promise<string> {
  const res = await page.request.post(`${API_URL}/pro-pharmacy/suppliers`, {
    headers: AUTH(token),
    data: { name, email: 'supplier@e2e.com', phone: '+1234567890', address: '1 E2E St' },
  });
  expect(res.status()).toBe(201);
  const body = await res.json();
  return body.supplier.id;
}

// ─── SUPPLIERS ────────────────────────────────────────────────────────────────
test.describe('Pro Pharmacy — Suppliers', () => {
  test.skip(!process.env.TEST_PHARMACY_EMAIL, 'TEST_PHARMACY_EMAIL not set');

  test('create supplier → appears in list', async ({ page }) => {
    const token = await loginProPharmacy(page);
    const name = `E2E Supplier ${Date.now()}`;

    // Insert encrypts email/phone into email_encrypted/phone_encrypted and decrypts on read.
    const res = await page.request.post(`${API_URL}/pro-pharmacy/suppliers`, {
      headers: AUTH(token),
      data: { name, email: 'supplier@e2e.com', phone: '+1234567890', address: '1 E2E St' },
    });
    expect(res.status()).toBe(201);
    const created = (await res.json()).supplier;
    expect(created.id).toBeTruthy();
    expect(created.name).toBe(name);
    // Round-trips through encrypt/decrypt — the plaintext is returned, not the cipher.
    expect(created.email).toBe('supplier@e2e.com');
    expect(created.phone).toBe('+1234567890');

    // READ side returns the named wrapper and includes the newly persisted supplier.
    const listRes = await page.request.get(`${API_URL}/pro-pharmacy/suppliers`, {
      headers: AUTH(token),
    });
    expect(listRes.status()).toBe(200);
    const suppliers: Array<{ id: string; name: string; email: string }> =
      (await listRes.json()).suppliers;
    expect(Array.isArray(suppliers)).toBe(true);
    const found = suppliers.find((s) => s.id === created.id);
    expect(found).toBeDefined();
    expect(found?.name).toBe(name);
    expect(found?.email).toBe('supplier@e2e.com');
  });

  test('edit supplier → name updated', async ({ page }) => {
    const token = await loginProPharmacy(page);
    const original = `E2E Sup ${Date.now()}`;
    const supplierId = await createSupplier(page, token, original);

    const editRes = await page.request.put(`${API_URL}/pro-pharmacy/suppliers/${supplierId}`, {
      headers: AUTH(token),
      data: { name: `${original} EDIT` },
    });
    expect(editRes.status()).toBe(200);
    const updated = (await editRes.json()).supplier;
    expect(updated.id).toBe(supplierId);
    expect(updated.name).toBe(`${original} EDIT`);
    // Unchanged encrypted fields still decrypt correctly (COALESCE keeps prior value).
    expect(updated.email).toBe('supplier@e2e.com');
  });

  test('delete supplier (or toggle inactive)', async ({ page }) => {
    const token = await loginProPharmacy(page);
    const supplierId = await createSupplier(page, token, `E2E Del ${Date.now()}`);

    const delRes = await page.request.delete(`${API_URL}/pro-pharmacy/suppliers/${supplierId}`, {
      headers: AUTH(token),
    });
    expect(delRes.status()).toBe(200);
    expect(await delRes.json()).toMatchObject({ deleted: true });

    // Deleting an unknown id returns a clean 404.
    const missRes = await page.request.delete(`${API_URL}/pro-pharmacy/suppliers/${NIL_UUID}`, {
      headers: AUTH(token),
    });
    expect(missRes.status()).toBe(404);
    expect(await missRes.json()).toMatchObject({ error: 'Supplier not found' });
  });
});

// ─── PURCHASE ORDERS ─────────────────────────────────────────────────────────
test.describe('Pro Pharmacy — Purchase Orders', () => {
  test.skip(!process.env.TEST_PHARMACY_EMAIL, 'TEST_PHARMACY_EMAIL not set');

  test('create PO with 2 line items → total computed', async ({ page }) => {
    const token = await loginProPharmacy(page);
    const supplierId = await createSupplier(page, token, `E2E PO Sup ${Date.now()}`);

    const res = await page.request.post(`${API_URL}/pro-pharmacy/purchase-orders`, {
      headers: AUTH(token),
      data: {
        supplier_id: supplierId,
        items: [
          { medication_name: 'Aspirin 100mg', quantity_ordered: 10, unit_price: 5.0 },
          { medication_name: 'Ibuprofen 200mg', quantity_ordered: 5, unit_price: 8.0 },
        ],
        notes: 'E2E test order',
      },
    });
    expect(res.status()).toBe(201);
    const po = (await res.json()).purchase_order;
    expect(po.id).toBeTruthy();
    expect(po.status).toBe('pending');
    // total = 10*5 + 5*8 = 90
    expect(Number(po.total_amount)).toBe(90);
  });

  test('mark PO received → status updates to received', async ({ page }) => {
    const token = await loginProPharmacy(page);
    const supplierId = await createSupplier(page, token, `E2E Recv Sup ${Date.now()}`);

    const createRes = await page.request.post(`${API_URL}/pro-pharmacy/purchase-orders`, {
      headers: AUTH(token),
      data: {
        supplier_id: supplierId,
        items: [{ medication_name: 'Paracetamol 500mg', quantity_ordered: 20, unit_price: 2.0 }],
      },
    });
    expect(createRes.status()).toBe(201);
    const poId = (await createRes.json()).purchase_order.id;

    const updateRes = await page.request.post(
      `${API_URL}/pro-pharmacy/purchase-orders/${poId}/receive`,
      { headers: AUTH(token), data: {} },
    );
    expect(updateRes.status()).toBe(200);
    const received = (await updateRes.json()).purchase_order;
    expect(received.id).toBe(poId);
    expect(received.status).toBe('received');
    expect(received.received_at).toBeTruthy();

    // Receiving an unknown id returns a clean 404.
    const missRes = await page.request.post(
      `${API_URL}/pro-pharmacy/purchase-orders/${NIL_UUID}/receive`,
      { headers: AUTH(token), data: {} },
    );
    expect(missRes.status()).toBe(404);
    expect(await missRes.json()).toMatchObject({ error: 'Order not found or already received' });
  });
});

// ─── BATCH LOTS ───────────────────────────────────────────────────────────────
test.describe('Pro Pharmacy — Batch Lots', () => {
  test.skip(!process.env.TEST_PHARMACY_EMAIL, 'TEST_PHARMACY_EMAIL not set');

  test('add lot for existing inventory item → row with expiry date visible', async ({ page }) => {
    const token = await loginProPharmacy(page);
    const inventoryItemId = await createInventoryItem(page, token, 'E2E Lot Item');
    const expiryDate = new Date(Date.now() + 90 * 86_400_000).toISOString().slice(0, 10);

    // Lots key off inventory_item_id + lot_number (+ batch_number) on the real schema.
    const res = await page.request.post(`${API_URL}/pro-pharmacy/batch-lots`, {
      headers: AUTH(token),
      data: {
        inventory_item_id: inventoryItemId,
        lot_number: `LOT-${Date.now()}`,
        batch_number: `BN-${Date.now()}`,
        quantity: 100,
        expiry_date: expiryDate,
      },
    });
    expect(res.status()).toBe(201);
    const lot = (await res.json()).batch_lot;
    expect(lot.id).toBeTruthy();
    expect(lot.inventory_item_id).toBe(inventoryItemId);
    expect(lot.quantity).toBe(100);
    expect(String(lot.expiry_date).slice(0, 10)).toBe(expiryDate);

    // READ side returns the named wrapper and includes the new lot.
    const listRes = await page.request.get(`${API_URL}/pro-pharmacy/batch-lots`, {
      headers: AUTH(token),
    });
    expect(listRes.status()).toBe(200);
    const lots: Array<{ id: string }> = (await listRes.json()).batch_lots;
    expect(Array.isArray(lots)).toBe(true);
    expect(lots.find((l) => l.id === lot.id)).toBeDefined();
  });

  test('lot with expiry < 30 days → expiry_date within 30 days of now', async ({ page }) => {
    const token = await loginProPharmacy(page);
    const inventoryItemId = await createInventoryItem(page, token, 'E2E Near-Exp Item');
    const nearExpiry = new Date(Date.now() + 15 * 86_400_000).toISOString().slice(0, 10);

    const res = await page.request.post(`${API_URL}/pro-pharmacy/batch-lots`, {
      headers: AUTH(token),
      data: {
        inventory_item_id: inventoryItemId,
        lot_number: `LOT-NE-${Date.now()}`,
        batch_number: `BN-NE-${Date.now()}`,
        quantity: 50,
        expiry_date: nearExpiry,
      },
    });
    expect(res.status()).toBe(201);
    const lot = (await res.json()).batch_lot;
    const storedExpiry = String(lot.expiry_date).slice(0, 10);
    expect(storedExpiry).toBe(nearExpiry);

    const daysToExpiry = (new Date(storedExpiry).getTime() - Date.now()) / 86_400_000;
    expect(daysToExpiry).toBeLessThan(30);
  });
});

// ─── REORDER ALERTS ───────────────────────────────────────────────────────────
test.describe('Pro Pharmacy — Reorder Alerts', () => {
  test.skip(!process.env.TEST_PHARMACY_EMAIL, 'TEST_PHARMACY_EMAIL not set');

  test('configure alert → toggle active off → is_active=false confirmed', async ({ page }) => {
    const token = await loginProPharmacy(page);
    const inventoryItemId = await createInventoryItem(page, token, 'E2E Alert Item');

    const createRes = await page.request.post(`${API_URL}/pro-pharmacy/reorder-alerts`, {
      headers: AUTH(token),
      data: {
        inventory_item_id: inventoryItemId,
        threshold_quantity: 20,
      },
    });
    expect(createRes.status()).toBe(201);
    const created = await createRes.json();
    const alertId: string = created.reorder_alert?.id ?? created.id ?? created.data?.id;

    // Toggle inactive
    const updateRes = await page.request.put(`${API_URL}/pro-pharmacy/reorder-alerts/${alertId}`, {
      headers: AUTH(token),
      data: { is_active: false },
    });
    expect(updateRes.status()).toBe(200);
    const updated = await updateRes.json();
    const isActive: boolean =
      updated.reorder_alert?.is_active ?? updated.is_active ?? updated.data?.is_active ?? true;
    expect(isActive).toBe(false);

    // Cleanup
    if (alertId) {
      await page.request.delete(`${API_URL}/pro-pharmacy/reorder-alerts/${alertId}`, {
        headers: AUTH(token),
      }).catch(() => {});
    }
  });
});

// ─── INVENTORY ANALYTICS ─────────────────────────────────────────────────────
test.describe('Pro Pharmacy — Inventory Analytics', () => {
  test.skip(!process.env.TEST_PHARMACY_EMAIL, 'TEST_PHARMACY_EMAIL not set');

  test('analytics tab loads; turnover/dead stock response is valid', async ({ page }) => {
    const token = await loginProPharmacy(page);
    // Aggregation joins on the real columns (refill_order_items.order_id,
    // purchase_order_items.po_id) → 200 with named arrays (may be empty).
    const res = await page.request.get(`${API_URL}/pro-pharmacy/analytics/inventory`, {
      headers: AUTH(token),
    });
    expect(res.status()).toBe(200);
    const body = await res.json();
    expect(Array.isArray(body.turnover)).toBe(true);
    expect(Array.isArray(body.dead_stock)).toBe(true);
    expect(Array.isArray(body.top_fast_movers)).toBe(true);
    expect(Array.isArray(body.margin_analysis)).toBe(true);
  });
});

// ─── REGRESSION: CORE FREE TIER ──────────────────────────────────────────────
test.describe('Pharmacy — Core FREE tab regression', () => {
  test.skip(!process.env.TEST_PHARMACY_EMAIL, 'TEST_PHARMACY_EMAIL not set');

  test('core inventory tab still accessible (FREE tier not broken)', async ({ page }) => {
    await loginProPharmacy(page);

    // Sidebar nav binds click handlers to `.sidebar nav a[data-tab]` and toggles
    // `#tab-<name>` to display:block (website/js/pharmacy-dashboard.js).
    const navInventory = page.locator('.sidebar nav a[data-tab="inventory"]');
    await expect(navInventory).toBeVisible({ timeout: 15_000 });
    await navInventory.scrollIntoViewIfNeeded();
    await navInventory.click();

    await expect(page.locator('#tab-inventory')).toBeVisible({ timeout: 10_000 });
  });
});

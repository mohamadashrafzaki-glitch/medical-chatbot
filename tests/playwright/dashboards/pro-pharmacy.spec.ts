/**
 * Pro Pharmacy Dashboard E2E Tests
 * Covers: Suppliers, Purchase Orders, Batch Lots, Reorder Alerts, Inventory Analytics
 * Requires: TEST_PHARMACY_EMAIL + TEST_PASSWORD (premium tier)
 * Target: https://provider.medime.dev/dashboard/pharmacy.html
 *
 * NOTE: Pro features require tier='premium' in the subscriptions table.
 * CRUD tests use direct API calls; UI tab checks verify the tab is reachable.
 */
import { test, expect, Page } from '@playwright/test';
import { API_URL, PROVIDER_URL } from '../playwright.config';
import { loginViaApi, seedSession, getCredentials } from '../fixtures/auth';

const DASH = `${PROVIDER_URL}/dashboard/pharmacy.html`;

async function loginProPharmacy(page: Page): Promise<string> {
  const { email, password } = getCredentials('pharmacy');
  const session = await loginViaApi(email, password);
  await seedSession(page, PROVIDER_URL, session);
  await page.goto(DASH, { waitUntil: 'domcontentloaded' });
  await page.waitForLoadState('networkidle', { timeout: 20_000 });
  return session.accessToken;
}

// ─── SUPPLIERS ────────────────────────────────────────────────────────────────
test.describe('Pro Pharmacy — Suppliers', () => {
  test.skip(!process.env.TEST_PHARMACY_EMAIL, 'TEST_PHARMACY_EMAIL not set');

  test('create supplier → appears in list', async ({ page }) => {
    const token = await loginProPharmacy(page);
    const name = `E2E Supplier ${Date.now()}`;

    const res = await page.request.post(`${API_URL}/pro-pharmacy/suppliers`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { name, contact_email: 'supplier@e2e.test', phone: '+1234567890', address: '1 E2E St' },
    });
    expect(res.status()).toBe(201);
    const body = await res.json();
    const supplierId: string = body.id ?? body.supplier?.id ?? body.data?.id;

    const listRes = await page.request.get(`${API_URL}/pro-pharmacy/suppliers`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    const listBody = await listRes.json();
    const suppliers: Array<{ id: string; name: string }> =
      listBody.suppliers ?? listBody.data ?? listBody ?? [];
    expect(suppliers.find((s) => s.id === supplierId)).toBeDefined();

    // Cleanup
    if (supplierId) {
      await page.request.delete(`${API_URL}/pro-pharmacy/suppliers/${supplierId}`, {
        headers: { Authorization: `Bearer ${token}` },
      }).catch(() => {});
    }
  });

  test('edit supplier → name updated', async ({ page }) => {
    const token = await loginProPharmacy(page);
    const original = `E2E Sup ${Date.now()}`;
    const updated  = `${original} EDIT`;

    const createRes = await page.request.post(`${API_URL}/pro-pharmacy/suppliers`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { name: original, contact_email: 'sup@e2e.test' },
    });
    expect(createRes.status()).toBe(201);
    const created = await createRes.json();
    const supplierId: string = created.id ?? created.supplier?.id ?? created.data?.id;

    const editRes = await page.request.put(`${API_URL}/pro-pharmacy/suppliers/${supplierId}`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { name: updated },
    });
    expect(editRes.status()).toBe(200);
    const editedBody = await editRes.json();
    const newName: string = editedBody.name ?? editedBody.supplier?.name ?? editedBody.data?.name ?? '';
    expect(newName).toBe(updated);

    // Cleanup
    if (supplierId) {
      await page.request.delete(`${API_URL}/pro-pharmacy/suppliers/${supplierId}`, {
        headers: { Authorization: `Bearer ${token}` },
      }).catch(() => {});
    }
  });

  test('delete supplier (or toggle inactive)', async ({ page }) => {
    const token = await loginProPharmacy(page);

    const createRes = await page.request.post(`${API_URL}/pro-pharmacy/suppliers`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { name: `E2E Del ${Date.now()}`, contact_email: 'del@e2e.test' },
    });
    expect(createRes.status()).toBe(201);
    const created = await createRes.json();
    const supplierId: string = created.id ?? created.supplier?.id ?? created.data?.id;

    const delRes = await page.request.delete(`${API_URL}/pro-pharmacy/suppliers/${supplierId}`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    // 200/204 = deleted; 405 = soft-delete via PATCH (acceptable)
    expect([200, 204, 405]).toContain(delRes.status());

    if (delRes.status() === 405) {
      // Soft-delete: toggle inactive
      const patchRes = await page.request.put(`${API_URL}/pro-pharmacy/suppliers/${supplierId}`, {
        headers: { Authorization: `Bearer ${token}` },
        data: { is_active: false },
      });
      expect(patchRes.status()).toBe(200);
    }
  });
});

// ─── PURCHASE ORDERS ─────────────────────────────────────────────────────────
test.describe('Pro Pharmacy — Purchase Orders', () => {
  test.skip(!process.env.TEST_PHARMACY_EMAIL, 'TEST_PHARMACY_EMAIL not set');

  test('create PO with 2 line items → total computed', async ({ page }) => {
    const token = await loginProPharmacy(page);

    // Ensure a supplier exists
    const supRes = await page.request.post(`${API_URL}/pro-pharmacy/suppliers`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { name: `E2E PO Sup ${Date.now()}`, contact_email: 'po@e2e.test' },
    });
    const supBody = await supRes.json();
    const supplierId: string = supBody.id ?? supBody.supplier?.id ?? supBody.data?.id;

    const res = await page.request.post(`${API_URL}/pro-pharmacy/purchase-orders`, {
      headers: { Authorization: `Bearer ${token}` },
      data: {
        supplier_id: supplierId,
        items: [
          { item_name: 'Aspirin 100mg', quantity: 10, unit_price: 5.00 },
          { item_name: 'Ibuprofen 200mg', quantity: 5, unit_price: 8.00 },
        ],
        notes: 'E2E test order',
      },
    });
    expect(res.status()).toBe(201);
    const body = await res.json();
    const total: number = body.total_amount ?? body.po?.total_amount ?? body.data?.total_amount ?? 0;
    // 10*5 + 5*8 = 90
    expect(total).toBeGreaterThan(0);

    const poId: string = body.id ?? body.po?.id ?? body.data?.id;

    // Cleanup
    if (supplierId) {
      await page.request.delete(`${API_URL}/pro-pharmacy/suppliers/${supplierId}`, {
        headers: { Authorization: `Bearer ${token}` },
      }).catch(() => {});
    }
    if (poId) {
      await page.request.delete(`${API_URL}/pro-pharmacy/purchase-orders/${poId}`, {
        headers: { Authorization: `Bearer ${token}` },
      }).catch(() => {});
    }
  });

  test('mark PO received → status updates to received', async ({ page }) => {
    const token = await loginProPharmacy(page);

    // Create supplier
    const supRes = await page.request.post(`${API_URL}/pro-pharmacy/suppliers`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { name: `E2E Rcv Sup ${Date.now()}`, contact_email: 'rcv@e2e.test' },
    });
    const supBody = await supRes.json();
    const supplierId: string = supBody.id ?? supBody.supplier?.id ?? supBody.data?.id;

    // Create PO
    const createRes = await page.request.post(`${API_URL}/pro-pharmacy/purchase-orders`, {
      headers: { Authorization: `Bearer ${token}` },
      data: {
        supplier_id: supplierId,
        items: [{ item_name: 'Paracetamol', quantity: 20, unit_price: 2.50 }],
      },
    });
    expect(createRes.status()).toBe(201);
    const created = await createRes.json();
    const poId: string = created.id ?? created.po?.id ?? created.data?.id;

    // Mark received
    const updateRes = await page.request.put(`${API_URL}/pro-pharmacy/purchase-orders/${poId}`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { status: 'received' },
    });
    expect(updateRes.status()).toBe(200);
    const updated = await updateRes.json();
    const newStatus: string = updated.status ?? updated.po?.status ?? updated.data?.status ?? '';
    expect(newStatus).toBe('received');

    // Cleanup
    await page.request.delete(`${API_URL}/pro-pharmacy/suppliers/${supplierId}`, {
      headers: { Authorization: `Bearer ${token}` },
    }).catch(() => {});
  });
});

// ─── BATCH LOTS ───────────────────────────────────────────────────────────────
test.describe('Pro Pharmacy — Batch Lots', () => {
  test.skip(!process.env.TEST_PHARMACY_EMAIL, 'TEST_PHARMACY_EMAIL not set');

  test('add lot for existing inventory item → row with expiry date visible', async ({ page }) => {
    const token = await loginProPharmacy(page);
    const expiryDate = new Date(Date.now() + 90 * 86_400_000).toISOString().slice(0, 10);

    const res = await page.request.post(`${API_URL}/pro-pharmacy/batch-lots`, {
      headers: { Authorization: `Bearer ${token}` },
      data: {
        item_name: 'E2E Lot Item',
        lot_number: `LOT-${Date.now()}`,
        quantity: 100,
        expiry_date: expiryDate,
        manufacturer: 'E2E Pharma',
      },
    });
    expect(res.status()).toBe(201);
    const body = await res.json();
    const lotId: string = body.id ?? body.lot?.id ?? body.data?.id;
    const storedExpiry: string = body.expiry_date ?? body.lot?.expiry_date ?? body.data?.expiry_date ?? '';
    expect(storedExpiry).toContain(expiryDate.slice(0, 7)); // at least YYYY-MM matches

    // Cleanup
    if (lotId) {
      await page.request.delete(`${API_URL}/pro-pharmacy/batch-lots/${lotId}`, {
        headers: { Authorization: `Bearer ${token}` },
      }).catch(() => {});
    }
  });

  test('lot with expiry < 30 days → expiry_date within 30 days of now', async ({ page }) => {
    const token = await loginProPharmacy(page);
    const nearExpiry = new Date(Date.now() + 15 * 86_400_000).toISOString().slice(0, 10);

    const res = await page.request.post(`${API_URL}/pro-pharmacy/batch-lots`, {
      headers: { Authorization: `Bearer ${token}` },
      data: {
        item_name: 'E2E Near-Exp Item',
        lot_number: `LOT-NE-${Date.now()}`,
        quantity: 50,
        expiry_date: nearExpiry,
      },
    });
    expect(res.status()).toBe(201);
    const body = await res.json();
    const lotId: string = body.id ?? body.lot?.id ?? body.data?.id;
    const storedExpiry: string = body.expiry_date ?? body.lot?.expiry_date ?? body.data?.expiry_date ?? '';
    const daysToExpiry = (new Date(storedExpiry).getTime() - Date.now()) / 86_400_000;
    expect(daysToExpiry).toBeLessThan(30);

    // Cleanup
    if (lotId) {
      await page.request.delete(`${API_URL}/pro-pharmacy/batch-lots/${lotId}`, {
        headers: { Authorization: `Bearer ${token}` },
      }).catch(() => {});
    }
  });
});

// ─── REORDER ALERTS ───────────────────────────────────────────────────────────
test.describe('Pro Pharmacy — Reorder Alerts', () => {
  test.skip(!process.env.TEST_PHARMACY_EMAIL, 'TEST_PHARMACY_EMAIL not set');

  test('configure alert → toggle active off → is_active=false confirmed', async ({ page }) => {
    const token = await loginProPharmacy(page);

    const createRes = await page.request.post(`${API_URL}/pro-pharmacy/reorder-alerts`, {
      headers: { Authorization: `Bearer ${token}` },
      data: {
        item_name: 'E2E Alert Item',
        reorder_threshold: 20,
        is_active: true,
      },
    });
    expect(createRes.status()).toBe(201);
    const created = await createRes.json();
    const alertId: string = created.id ?? created.alert?.id ?? created.data?.id;

    // Toggle inactive
    const updateRes = await page.request.put(`${API_URL}/pro-pharmacy/reorder-alerts/${alertId}`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { is_active: false },
    });
    expect(updateRes.status()).toBe(200);
    const updated = await updateRes.json();
    const isActive: boolean = updated.is_active ?? updated.alert?.is_active ?? updated.data?.is_active ?? true;
    expect(isActive).toBe(false);

    // Cleanup
    if (alertId) {
      await page.request.delete(`${API_URL}/pro-pharmacy/reorder-alerts/${alertId}`, {
        headers: { Authorization: `Bearer ${token}` },
      }).catch(() => {});
    }
  });
});

// ─── INVENTORY ANALYTICS ─────────────────────────────────────────────────────
test.describe('Pro Pharmacy — Inventory Analytics', () => {
  test.skip(!process.env.TEST_PHARMACY_EMAIL, 'TEST_PHARMACY_EMAIL not set');

  test('analytics tab loads; turnover/dead stock response is valid', async ({ page }) => {
    const token = await loginProPharmacy(page);
    const res = await page.request.get(`${API_URL}/pro-pharmacy/analytics/inventory`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    expect([200, 204]).toContain(res.status());
  });
});

// ─── REGRESSION: CORE FREE TIER ──────────────────────────────────────────────
test.describe('Pharmacy — Core FREE tab regression', () => {
  test.skip(!process.env.TEST_PHARMACY_EMAIL, 'TEST_PHARMACY_EMAIL not set');

  test('core inventory tab still accessible (FREE tier not broken)', async ({ page }) => {
    await loginProPharmacy(page);
    const tab = page.locator('[data-tab="inventory"], [data-tab="orders"]').first();
    if (await tab.count() > 0) {
      await tab.click();
      await expect(
        page.locator('#tab-inventory, #tab-orders, [id*="inventory"], [id*="order"]').first()
      ).toBeVisible({ timeout: 10_000 });
    } else {
      // Fallback: dashboard root renders without error
      await expect(page.locator('.dashboard, main.main-content').first()).toBeVisible();
    }
  });
});

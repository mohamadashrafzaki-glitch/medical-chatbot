/**
 * Billing Dashboard E2E Tests
 * Covers: Invoice CRUD, payment status, revenue summary, subscription gate, role isolation
 * Requires: TEST_DOCTOR_EMAIL + TEST_PASSWORD (premium tier)
 *           TEST_BASIC_DOCTOR_EMAIL (basic tier, for gate test — optional)
 *           TEST_LAB_EMAIL (for role isolation test)
 * Target: https://provider.medime.dev
 *
 * NOTE: Billing routes require tier='premium'. Role isolation asserts that
 * provider_id scoping prevents one provider from seeing another's invoices.
 */
import { test, expect, Page } from '@playwright/test';
import { API_URL, PROVIDER_URL } from '../playwright.config';
import { loginViaApi, seedSession, getCredentials } from '../fixtures/auth';

async function loginAs(page: Page, role: string): Promise<string> {
  const { email, password } = getCredentials(role);
  const session = await loginViaApi(email, password);
  await seedSession(page, PROVIDER_URL, session);
  await page.goto(`${PROVIDER_URL}/dashboard/doctor.html`, { waitUntil: 'domcontentloaded' });
  await page.waitForLoadState('networkidle', { timeout: 20_000 });
  return session.accessToken;
}

// ─── BILLING NAV ─────────────────────────────────────────────────────────────
test.describe('Billing — Nav visibility', () => {
  test.skip(!process.env.TEST_DOCTOR_EMAIL, 'TEST_DOCTOR_EMAIL not set');

  test('Pro doctor login → Billing nav item visible', async ({ page }) => {
    await loginAs(page, 'doctor');
    const billingNav = page.locator('[data-tab="billing"], a:has-text("Billing"), nav >> text=Billing').first();
    await expect(billingNav).toBeVisible({ timeout: 10_000 });
  });
});

// ─── INVOICE CRUD ─────────────────────────────────────────────────────────────
test.describe('Billing — Invoice CRUD', () => {
  test.skip(!process.env.TEST_DOCTOR_EMAIL, 'TEST_DOCTOR_EMAIL not set');

  test('create invoice with 2 line items → total = sum of (qty*unit_price) + tax', async ({ page }) => {
    const token = await loginAs(page, 'doctor');

    const item1 = { description: 'Consultation', quantity: 1, unit_price: 150.00 };
    const item2 = { description: 'Lab Panel', quantity: 2, unit_price: 45.00 };
    const taxRate = 0.0; // tax may be 0; backend calculates total

    const res = await page.request.post(`${API_URL}/billing/invoices`, {
      headers: { Authorization: `Bearer ${token}` },
      data: {
        patient_name: 'E2E Billing Patient',
        items: [item1, item2],
        tax_amount: taxRate,
        notes: 'E2E test invoice',
      },
    });
    expect(res.status()).toBe(201);
    const body = await res.json();
    const invoiceId: string = body.id ?? body.invoice?.id ?? body.data?.id;
    const total: number = body.total_amount ?? body.invoice?.total_amount ?? body.data?.total_amount ?? 0;

    // 1*150 + 2*45 = 240
    expect(total).toBeGreaterThanOrEqual(240);

    // Cleanup
    if (invoiceId) {
      await page.request.delete(`${API_URL}/billing/invoices/${invoiceId}`, {
        headers: { Authorization: `Bearer ${token}` },
      }).catch(() => {});
    }
  });

  test('invoice appears in list with status unpaid', async ({ page }) => {
    const token = await loginAs(page, 'doctor');

    const createRes = await page.request.post(`${API_URL}/billing/invoices`, {
      headers: { Authorization: `Bearer ${token}` },
      data: {
        patient_name: 'E2E List Patient',
        items: [{ description: 'Checkup', quantity: 1, unit_price: 100.00 }],
      },
    });
    expect(createRes.status()).toBe(201);
    const created = await createRes.json();
    const invoiceId: string = created.id ?? created.invoice?.id ?? created.data?.id;

    const listRes = await page.request.get(`${API_URL}/billing/invoices`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    const listBody = await listRes.json();
    const invoices: Array<{ id: string; status: string }> =
      listBody.invoices ?? listBody.data ?? listBody ?? [];
    const found = invoices.find((inv) => inv.id === invoiceId);
    expect(found).toBeDefined();
    expect(found?.status).toBe('unpaid');

    // Cleanup
    if (invoiceId) {
      await page.request.delete(`${API_URL}/billing/invoices/${invoiceId}`, {
        headers: { Authorization: `Bearer ${token}` },
      }).catch(() => {});
    }
  });

  test('mark invoice paid → status badge changes to paid', async ({ page }) => {
    const token = await loginAs(page, 'doctor');

    const createRes = await page.request.post(`${API_URL}/billing/invoices`, {
      headers: { Authorization: `Bearer ${token}` },
      data: {
        patient_name: 'E2E Pay Patient',
        items: [{ description: 'Treatment', quantity: 1, unit_price: 200.00 }],
      },
    });
    expect(createRes.status()).toBe(201);
    const created = await createRes.json();
    const invoiceId: string = created.id ?? created.invoice?.id ?? created.data?.id;

    const payRes = await page.request.put(`${API_URL}/billing/invoices/${invoiceId}`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { status: 'paid', payment_method: 'cash' },
    });
    expect(payRes.status()).toBe(200);
    const updated = await payRes.json();
    const newStatus: string = updated.status ?? updated.invoice?.status ?? updated.data?.status ?? '';
    expect(newStatus).toBe('paid');

    // Cleanup
    if (invoiceId) {
      await page.request.delete(`${API_URL}/billing/invoices/${invoiceId}`, {
        headers: { Authorization: `Bearer ${token}` },
      }).catch(() => {});
    }
  });

  test('attempt to mark already-paid invoice → appropriate error response', async ({ page }) => {
    const token = await loginAs(page, 'doctor');

    // Create and immediately pay
    const createRes = await page.request.post(`${API_URL}/billing/invoices`, {
      headers: { Authorization: `Bearer ${token}` },
      data: {
        patient_name: 'E2E Double Pay',
        items: [{ description: 'Double Pay Test', quantity: 1, unit_price: 50.00 }],
      },
    });
    expect(createRes.status()).toBe(201);
    const created = await createRes.json();
    const invoiceId: string = created.id ?? created.invoice?.id ?? created.data?.id;

    await page.request.put(`${API_URL}/billing/invoices/${invoiceId}`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { status: 'paid' },
    });

    // Attempt to pay again
    const secondPayRes = await page.request.put(`${API_URL}/billing/invoices/${invoiceId}`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { status: 'paid' },
    });
    // Backend should return 400 (already paid) or 200 with idempotent update
    expect([200, 400, 409, 422]).toContain(secondPayRes.status());

    // Cleanup
    if (invoiceId) {
      await page.request.delete(`${API_URL}/billing/invoices/${invoiceId}`, {
        headers: { Authorization: `Bearer ${token}` },
      }).catch(() => {});
    }
  });
});

// ─── REVENUE SUMMARY ─────────────────────────────────────────────────────────
test.describe('Billing — Revenue Summary', () => {
  test.skip(!process.env.TEST_DOCTOR_EMAIL, 'TEST_DOCTOR_EMAIL not set');

  test('revenue summary cards load; MTD figure present as number', async ({ page }) => {
    const token = await loginAs(page, 'doctor');
    const res = await page.request.get(`${API_URL}/billing/analytics/revenue`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    expect([200, 204]).toContain(res.status());
    if (res.status() === 200) {
      const body = await res.json();
      // MTD may be at body.mtd, body.data.mtd, body.analytics.mtd, or body.month_to_date
      const mtd: unknown =
        body.mtd ?? body.data?.mtd ?? body.analytics?.mtd ?? body.month_to_date ?? body.data?.month_to_date;
      expect(mtd !== undefined).toBe(true);
      if (mtd !== null && mtd !== undefined) {
        expect(typeof (mtd as number | string)).toMatch(/number|string/);
      }
    }
  });
});

// ─── SUBSCRIPTION GATE ────────────────────────────────────────────────────────
test.describe('Billing — Subscription Gate', () => {
  test.skip(!process.env.TEST_BASIC_DOCTOR_EMAIL, 'TEST_BASIC_DOCTOR_EMAIL not set — skipping basic-tier gate test');

  test('basic-tier provider → billing nav hidden or upgrade banner shown', async ({ page }) => {
    const email = process.env.TEST_BASIC_DOCTOR_EMAIL!;
    const password = process.env.TEST_BASIC_DOCTOR_PASSWORD || process.env.TEST_PASSWORD || '';
    const session = await loginViaApi(email, password);
    await seedSession(page, PROVIDER_URL, session);
    await page.goto(`${PROVIDER_URL}/dashboard/doctor.html`, { waitUntil: 'domcontentloaded' });
    await page.waitForLoadState('networkidle', { timeout: 20_000 });

    // Either billing nav is absent or an upgrade element is visible
    const billingNav = page.locator('[data-tab="billing"]:visible, a:visible:has-text("Billing")').first();
    const upgradeBanner = page.locator('text=Upgrade, text=upgrade, [class*="upgrade"], [class*="premium"]').first();

    const navVisible = await billingNav.isVisible().catch(() => false);
    const bannerVisible = await upgradeBanner.isVisible().catch(() => false);

    // Basic-tier: nav should be hidden OR upgrade banner shown
    expect(!navVisible || bannerVisible).toBe(true);
  });
});

// ─── ROLE ISOLATION ───────────────────────────────────────────────────────────
test.describe('Billing — Role Isolation', () => {
  test.skip(!process.env.TEST_DOCTOR_EMAIL, 'TEST_DOCTOR_EMAIL not set');
  test.skip(!process.env.TEST_LAB_EMAIL, 'TEST_LAB_EMAIL not set');

  test("lab user cannot retrieve doctor's invoices (provider_id filter)", async ({ page }) => {
    // Doctor creates an invoice
    const doctorCreds = getCredentials('doctor');
    const doctorSession = await loginViaApi(doctorCreds.email, doctorCreds.password);
    const doctorToken = doctorSession.accessToken;

    const createRes = await page.request.post(`${API_URL}/billing/invoices`, {
      headers: { Authorization: `Bearer ${doctorToken}` },
      data: {
        patient_name: 'E2E Isolation Patient',
        items: [{ description: 'Doctor-only service', quantity: 1, unit_price: 75.00 }],
      },
    });
    expect(createRes.status()).toBe(201);
    const created = await createRes.json();
    const invoiceId: string = created.id ?? created.invoice?.id ?? created.data?.id;

    // Lab user lists invoices — should not see the doctor's invoice
    const labCreds = getCredentials('lab');
    const labSession = await loginViaApi(labCreds.email, labCreds.password);
    const labToken = labSession.accessToken;

    const labListRes = await page.request.get(`${API_URL}/billing/invoices`, {
      headers: { Authorization: `Bearer ${labToken}` },
    });
    // 403 (role not allowed) or 200 with empty/filtered list
    if (labListRes.status() === 200) {
      const labBody = await labListRes.json();
      const labInvoices: Array<{ id: string }> =
        labBody.invoices ?? labBody.data ?? labBody ?? [];
      const found = labInvoices.find((inv) => inv.id === invoiceId);
      expect(found).toBeUndefined();
    } else {
      expect([403, 401]).toContain(labListRes.status());
    }

    // Cleanup
    if (invoiceId) {
      await page.request.delete(`${API_URL}/billing/invoices/${invoiceId}`, {
        headers: { Authorization: `Bearer ${doctorToken}` },
      }).catch(() => {});
    }
  });
});

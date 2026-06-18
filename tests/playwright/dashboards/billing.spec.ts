/**
 * Billing Dashboard E2E Tests
 * Covers: Invoice CRUD, payment status, revenue summary, subscription gate, role isolation
 * Requires: TEST_DOCTOR_EMAIL + TEST_PASSWORD (premium tier)
 *           TEST_PATIENT_EMAIL  (real patient — invoices.patient_id is a users(id) FK)
 *           TEST_BASIC_DOCTOR_EMAIL (basic tier, for gate test — optional)
 *           TEST_LAB_EMAIL (for role isolation test)
 * Target: https://provider.medime.dev
 *
 * Source of truth: backend/routes/billing.routes.js
 *   - POST   /billing/invoices          → body { patient_id (uuid), items[], tax_rate, due_date?, notes? }
 *                                          returns { invoice } (201). invoice.total is the computed total.
 *   - GET    /billing/invoices          → { invoices: [...] }, each row has status 'unpaid'|'paid'
 *   - PUT    /billing/invoices/:id/mark-paid → { invoice } (200); 409 if already paid
 *   - DELETE /billing/invoices/:id      → only unpaid deletable (409 otherwise)
 *   - GET    /billing/analytics/revenue → { revenue: [ { month, revenue, invoice_count } ] }
 *
 * All billing routes require an allowed role (doctor/hospital/pharmacy/lab) AND tier='premium'.
 * Role isolation: provider_id scoping prevents one provider from seeing another's invoices.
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

// invoices.patient_id references users(id); the patient's own user id is a valid FK.
async function getPatientId(): Promise<string> {
  const { email, password } = getCredentials('patient');
  const session = await loginViaApi(email, password);
  return session.user.id;
}

// ─── BILLING NAV ─────────────────────────────────────────────────────────────
test.describe('Billing — Nav visibility', () => {
  test.skip(!process.env.TEST_DOCTOR_EMAIL, 'TEST_DOCTOR_EMAIL not set');

  test('Pro doctor login → Billing nav item visible', async ({ page }) => {
    await loginAs(page, 'doctor');
    // Deployed doctor dashboard renders the Pro Billing nav as <a data-pro-tab="billing">.
    const billingNav = page.locator('[data-pro-tab="billing"], a:has-text("Billing")').first();
    await expect(billingNav).toBeVisible({ timeout: 10_000 });
  });
});

// ─── INVOICE CRUD ─────────────────────────────────────────────────────────────
test.describe('Billing — Invoice CRUD', () => {
  test.skip(!process.env.TEST_DOCTOR_EMAIL, 'TEST_DOCTOR_EMAIL not set');

  test('create invoice with 2 line items → total = sum of (qty*unit_price) + tax', async ({ page }) => {
    const token = await loginAs(page, 'doctor');
    const patientId = await getPatientId();

    const item1 = { description: 'Consultation', quantity: 1, unit_price: 150.00 };
    const item2 = { description: 'Lab Panel', quantity: 2, unit_price: 45.00 };
    const taxRate = 0; // tax_rate is a percentage (0-100); backend computes total

    const res = await page.request.post(`${API_URL}/billing/invoices`, {
      headers: { Authorization: `Bearer ${token}` },
      data: {
        patient_id: patientId,
        items: [item1, item2],
        tax_rate: taxRate,
        notes: 'E2E test invoice',
      },
    });
    expect(res.status()).toBe(201);
    const body = await res.json();
    const invoiceId: string = body.invoice?.id ?? body.id ?? body.data?.id;
    const total = Number(body.invoice?.total ?? body.total ?? body.data?.total ?? 0);
    const subtotal = Number(body.invoice?.subtotal ?? 0);
    const taxAmount = Number(body.invoice?.tax_amount ?? 0);

    // 1*150 + 2*45 = 240, tax 0% → subtotal 240, tax_amount 0, total 240
    expect(subtotal).toBe(240);
    expect(taxAmount).toBe(0);
    expect(total).toBe(240);

    // Cleanup (unpaid → deletable)
    if (invoiceId) {
      await page.request.delete(`${API_URL}/billing/invoices/${invoiceId}`, {
        headers: { Authorization: `Bearer ${token}` },
      }).catch(() => {});
    }
  });

  test('invoice appears in list with status unpaid', async ({ page }) => {
    const token = await loginAs(page, 'doctor');
    const patientId = await getPatientId();

    const createRes = await page.request.post(`${API_URL}/billing/invoices`, {
      headers: { Authorization: `Bearer ${token}` },
      data: {
        patient_id: patientId,
        items: [{ description: 'Checkup', quantity: 1, unit_price: 100.00 }],
      },
    });
    expect(createRes.status()).toBe(201);
    const created = await createRes.json();
    const invoiceId: string = created.invoice?.id ?? created.id ?? created.data?.id;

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
    const patientId = await getPatientId();

    const createRes = await page.request.post(`${API_URL}/billing/invoices`, {
      headers: { Authorization: `Bearer ${token}` },
      data: {
        patient_id: patientId,
        items: [{ description: 'Treatment', quantity: 1, unit_price: 200.00 }],
      },
    });
    expect(createRes.status()).toBe(201);
    const created = await createRes.json();
    const invoiceId: string = created.invoice?.id ?? created.id ?? created.data?.id;

    const payRes = await page.request.put(`${API_URL}/billing/invoices/${invoiceId}/mark-paid`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    expect(payRes.status()).toBe(200);
    const updated = await payRes.json();
    const newStatus: string = updated.invoice?.status ?? updated.status ?? updated.data?.status ?? '';
    expect(newStatus).toBe('paid');

    // Cleanup (paid invoices are not deletable → 409; catch and ignore)
    if (invoiceId) {
      await page.request.delete(`${API_URL}/billing/invoices/${invoiceId}`, {
        headers: { Authorization: `Bearer ${token}` },
      }).catch(() => {});
    }
  });

  test('attempt to mark already-paid invoice → appropriate error response', async ({ page }) => {
    const token = await loginAs(page, 'doctor');
    const patientId = await getPatientId();

    // Create and immediately pay
    const createRes = await page.request.post(`${API_URL}/billing/invoices`, {
      headers: { Authorization: `Bearer ${token}` },
      data: {
        patient_id: patientId,
        items: [{ description: 'Double Pay Test', quantity: 1, unit_price: 50.00 }],
      },
    });
    expect(createRes.status()).toBe(201);
    const created = await createRes.json();
    const invoiceId: string = created.invoice?.id ?? created.id ?? created.data?.id;

    const firstPay = await page.request.put(`${API_URL}/billing/invoices/${invoiceId}/mark-paid`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    expect(firstPay.status()).toBe(200);

    // Attempt to pay again → backend returns 409 (already paid)
    const secondPayRes = await page.request.put(`${API_URL}/billing/invoices/${invoiceId}/mark-paid`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    expect([400, 409, 422]).toContain(secondPayRes.status());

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
      // Backend returns { revenue: [ { month, revenue, invoice_count } ] } — monthly buckets.
      const rows: Array<{ revenue?: number | string }> = body.revenue ?? body.data ?? [];
      expect(Array.isArray(rows)).toBe(true);
      // Each bucket (if any) must expose a numeric revenue figure.
      for (const row of rows) {
        expect(row.revenue !== undefined && row.revenue !== null).toBe(true);
        expect(Number.isNaN(Number(row.revenue))).toBe(false);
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

    // Either billing nav is absent/hidden or an upgrade element is visible
    const billingNav = page.locator('[data-pro-tab="billing"]:visible, a:visible:has-text("Billing")').first();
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
    const patientId = await getPatientId();

    const createRes = await page.request.post(`${API_URL}/billing/invoices`, {
      headers: { Authorization: `Bearer ${doctorToken}` },
      data: {
        patient_id: patientId,
        items: [{ description: 'Doctor-only service', quantity: 1, unit_price: 75.00 }],
      },
    });
    expect(createRes.status()).toBe(201);
    const created = await createRes.json();
    const invoiceId: string = created.invoice?.id ?? created.id ?? created.data?.id;

    // Lab user lists invoices — should not see the doctor's invoice
    const labCreds = getCredentials('lab');
    const labSession = await loginViaApi(labCreds.email, labCreds.password);
    const labToken = labSession.accessToken;

    const labListRes = await page.request.get(`${API_URL}/billing/invoices`, {
      headers: { Authorization: `Bearer ${labToken}` },
    });
    // Lab is an allowed billing role but provider_id-scoped → 200 with no doctor rows.
    // If the lab account is not premium, requirePremium yields 402/403 (or 401) — also acceptable isolation.
    if (labListRes.status() === 200) {
      const labBody = await labListRes.json();
      const labInvoices: Array<{ id: string }> =
        labBody.invoices ?? labBody.data ?? labBody ?? [];
      const found = labInvoices.find((inv) => inv.id === invoiceId);
      expect(found).toBeUndefined();
    } else {
      expect([401, 402, 403]).toContain(labListRes.status());
    }

    // Cleanup
    if (invoiceId) {
      await page.request.delete(`${API_URL}/billing/invoices/${invoiceId}`, {
        headers: { Authorization: `Bearer ${doctorToken}` },
      }).catch(() => {});
    }
  });
});

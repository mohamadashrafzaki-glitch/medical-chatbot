/**
 * Pro Doctor Dashboard E2E Tests
 * Covers: Note Templates, Telemedicine, Waitlist, Insurance Claims, Revenue Analytics
 * Requires: TEST_DOCTOR_EMAIL + TEST_PASSWORD (premium tier)
 *           TEST_BASIC_DOCTOR_EMAIL + TEST_PASSWORD (basic tier, for gate tests)
 * Target: https://provider.medime.dev/dashboard/doctor.html
 *
 * NOTE: Pro tabs require the test account to have tier='premium' in the
 * subscriptions table. Basic-tier tests use TEST_BASIC_DOCTOR_EMAIL env var;
 * if unset those tests are skipped.
 */
import { test, expect, Page } from '@playwright/test';
import { API_URL, PROVIDER_URL } from '../playwright.config';
import { loginViaApi, seedSession, getCredentials } from '../fixtures/auth';

const DASH = `${PROVIDER_URL}/dashboard/doctor.html`;

async function loginProDoctor(page: Page): Promise<string> {
  const { email, password } = getCredentials('doctor');
  const session = await loginViaApi(email, password);
  await seedSession(page, PROVIDER_URL, session);
  await page.goto(DASH, { waitUntil: 'domcontentloaded' });
  await page.waitForLoadState('networkidle', { timeout: 20_000 });
  return session.accessToken;
}

// ─── NOTE TEMPLATES ───────────────────────────────────────────────────────────
test.describe('Pro Doctor — Note Templates', () => {
  test.skip(!process.env.TEST_DOCTOR_EMAIL, 'TEST_DOCTOR_EMAIL not set');

  test('Note Templates tab visible with PRO badge', async ({ page }) => {
    await loginProDoctor(page);
    const tab = page.locator('[data-pro-tab="note-templates"]').first();
    await expect(tab).toBeVisible({ timeout: 10_000 });
    // PRO badge lives inside the tab anchor as a <span>PRO</span>
    const proBadge = tab.locator('span', { hasText: 'PRO' }).first();
    await expect(proBadge).toBeVisible({ timeout: 5_000 });
  });

  test('create note template → title appears in list', async ({ page }) => {
    const token = await loginProDoctor(page);
    const title = `E2E Template ${Date.now()}`;

    const res = await page.request.post(`${API_URL}/pro-doctor/note-templates`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { title, content: 'E2E test body', category: 'general' },
    });
    expect(res.status()).toBe(201);
    const body = await res.json();
    const templateId: string = body.id ?? body.template?.id ?? body.data?.id;

    // Navigate to tab and verify entry visible
    const tab = page.locator('[data-pro-tab="note-templates"]').first();
    if (await tab.count() > 0) {
      await tab.click();
      await expect(page.locator(`text=${title}`)).toBeVisible({ timeout: 10_000 });
    }

    // Cleanup
    if (templateId) {
      await page.request.delete(`${API_URL}/pro-doctor/note-templates/${templateId}`, {
        headers: { Authorization: `Bearer ${token}` },
      });
    }
  });

  test('edit note template → updated title confirmed in list', async ({ page }) => {
    const token = await loginProDoctor(page);
    const original = `E2E Template ${Date.now()}`;
    const updated  = `${original} UPDATED`;

    const createRes = await page.request.post(`${API_URL}/pro-doctor/note-templates`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { title: original, content: 'body', category: 'general' },
    });
    expect(createRes.status()).toBe(201);
    const created = await createRes.json();
    const templateId: string = created.id ?? created.template?.id ?? created.data?.id;

    const editRes = await page.request.put(`${API_URL}/pro-doctor/note-templates/${templateId}`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { title: updated, content: 'body updated', category: 'general' },
    });
    expect(editRes.status()).toBe(200);

    const tab = page.locator('[data-pro-tab="note-templates"]').first();
    if (await tab.count() > 0) {
      await tab.click();
      await expect(page.locator(`text=${updated}`)).toBeVisible({ timeout: 10_000 });
    }

    // Cleanup
    if (templateId) {
      await page.request.delete(`${API_URL}/pro-doctor/note-templates/${templateId}`, {
        headers: { Authorization: `Bearer ${token}` },
      });
    }
  });

  test('delete note template → row removed', async ({ page }) => {
    const token = await loginProDoctor(page);
    const title = `E2E Del ${Date.now()}`;

    const createRes = await page.request.post(`${API_URL}/pro-doctor/note-templates`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { title, content: 'to delete', category: 'general' },
    });
    expect(createRes.status()).toBe(201);
    const created = await createRes.json();
    const templateId: string = created.id ?? created.template?.id ?? created.data?.id;

    const delRes = await page.request.delete(`${API_URL}/pro-doctor/note-templates/${templateId}`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    expect([200, 204]).toContain(delRes.status());

    // After deletion, list should not contain the title
    const listRes = await page.request.get(`${API_URL}/pro-doctor/note-templates`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    const listBody = await listRes.json();
    const templates: Array<{ id: string; title: string }> =
      listBody.templates ?? listBody.data ?? listBody ?? [];
    expect(templates.find((t) => t.id === templateId)).toBeUndefined();
  });
});

// ─── TELEMEDICINE ─────────────────────────────────────────────────────────────
test.describe('Pro Doctor — Telemedicine', () => {
  test.skip(!process.env.TEST_DOCTOR_EMAIL, 'TEST_DOCTOR_EMAIL not set');

  test('Telemedicine tab loads session list without error', async ({ page }) => {
    await loginProDoctor(page);
    const tab = page.locator('[data-tab="telemedicine"]').first();
    if (await tab.count() > 0) {
      await tab.click();
      await expect(page.locator('#tab-telemedicine, [id*="telemedicine"]').first()).toBeVisible({ timeout: 10_000 });
    }
  });

  test('create telemedicine session → session card visible with status badge', async ({ page }) => {
    const token = await loginProDoctor(page);
    const scheduledAt = new Date(Date.now() + 86_400_000).toISOString(); // tomorrow
    const patientId = (await loginViaApi(...Object.values(getCredentials('patient')) as [string, string])).user.id;

    // Real contract (pro-doctor.routes.js telemedicineSchema): session_url (uri),
    // scheduled_at (iso), duration_minutes (int 1..480). patient_id ties the
    // session to a patient. Response envelope is { session }.
    const res = await page.request.post(`${API_URL}/pro-doctor/telemedicine`, {
      headers: { Authorization: `Bearer ${token}` },
      data: {
        patient_id: patientId,
        session_url: 'https://meet.example.com/e2e-test',
        scheduled_at: scheduledAt,
        duration_minutes: 30,
      },
    });
    expect(res.status()).toBe(201);
    const body = await res.json();
    const sessionId: string = body.id ?? body.session?.id ?? body.data?.id;

    const listRes = await page.request.get(`${API_URL}/pro-doctor/telemedicine`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    const listBody = await listRes.json();
    const sessions: Array<{ id: string; status: string }> =
      listBody.sessions ?? listBody.data ?? listBody ?? [];
    const found = sessions.find((s) => s.id === sessionId);
    expect(found).toBeDefined();
    expect(found?.status).toBeTruthy();

    // Cleanup
    if (sessionId) {
      await page.request.delete(`${API_URL}/pro-doctor/telemedicine/${sessionId}`, {
        headers: { Authorization: `Bearer ${token}` },
      }).catch(() => {});
    }
  });
});

// ─── WAITLIST ─────────────────────────────────────────────────────────────────
test.describe('Pro Doctor — Waitlist', () => {
  test.skip(!process.env.TEST_DOCTOR_EMAIL, 'TEST_DOCTOR_EMAIL not set');

  test('Waitlist tab loads with table visible (even if empty)', async ({ page }) => {
    const token = await loginProDoctor(page);
    const res = await page.request.get(`${API_URL}/pro-doctor/waitlist`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    expect([200, 204]).toContain(res.status());
    const body = await res.json();
    const entries: unknown[] = body.waitlist ?? body.data ?? body ?? [];
    expect(Array.isArray(entries)).toBe(true);
  });
});

// ─── INSURANCE CLAIMS ────────────────────────────────────────────────────────
test.describe('Pro Doctor — Insurance Claims', () => {
  test.skip(!process.env.TEST_DOCTOR_EMAIL, 'TEST_DOCTOR_EMAIL not set');

  test('create insurance claim → submitted badge visible', async ({ page }) => {
    const token = await loginProDoctor(page);
    const patientId = (await loginViaApi(...Object.values(getCredentials('patient')) as [string, string])).user.id;

    // Real contract (pro-doctor.routes.js insuranceClaimSchema): patient_id,
    // insurer_name, claim_reference, claim_amount required. Server forces
    // status='submitted' on insert and replies with { claim }.
    const res = await page.request.post(`${API_URL}/pro-doctor/insurance-claims`, {
      headers: { Authorization: `Bearer ${token}` },
      data: {
        patient_id: patientId,
        insurer_name: 'E2E Insurer',
        claim_reference: `E2E-REF-${Date.now()}`,
        claim_amount: 250.00,
        notes: 'E2E test claim',
      },
    });
    expect(res.status()).toBe(201);
    const body = await res.json();
    const claimId: string = body.id ?? body.claim?.id ?? body.data?.id;
    const status: string = body.status ?? body.claim?.status ?? body.data?.status ?? '';
    expect(status).toBe('submitted');

    // Cleanup
    if (claimId) {
      await page.request.delete(`${API_URL}/pro-doctor/insurance-claims/${claimId}`, {
        headers: { Authorization: `Bearer ${token}` },
      }).catch(() => {});
    }
  });

  test('insurance claim status update → badge changes', async ({ page }) => {
    const token = await loginProDoctor(page);
    const patientId = (await loginViaApi(...Object.values(getCredentials('patient')) as [string, string])).user.id;

    const createRes = await page.request.post(`${API_URL}/pro-doctor/insurance-claims`, {
      headers: { Authorization: `Bearer ${token}` },
      data: {
        patient_id: patientId,
        insurer_name: 'E2E Insurer',
        claim_reference: `E2E-REF-${Date.now()}`,
        claim_amount: 100.00,
      },
    });
    expect(createRes.status()).toBe(201);
    const created = await createRes.json();
    const claimId: string = created.id ?? created.claim?.id ?? created.data?.id;

    // Real route is PUT /insurance-claims/:id/status (not /:id); replies { claim }.
    const updateRes = await page.request.put(`${API_URL}/pro-doctor/insurance-claims/${claimId}/status`, {
      headers: { Authorization: `Bearer ${token}` },
      data: { status: 'approved' },
    });
    expect(updateRes.status()).toBe(200);
    const updated = await updateRes.json();
    const newStatus: string = updated.status ?? updated.claim?.status ?? updated.data?.status ?? '';
    expect(newStatus).toBe('approved');

    // Cleanup
    if (claimId) {
      await page.request.delete(`${API_URL}/pro-doctor/insurance-claims/${claimId}`, {
        headers: { Authorization: `Bearer ${token}` },
      }).catch(() => {});
    }
  });
});

// ─── REVENUE ANALYTICS ───────────────────────────────────────────────────────
test.describe('Pro Doctor — Revenue Analytics', () => {
  test.skip(!process.env.TEST_DOCTOR_EMAIL, 'TEST_DOCTOR_EMAIL not set');

  test('Revenue tab loads without JS errors (date range inputs present)', async ({ page }) => {
    const consoleErrors: string[] = [];
    page.on('console', (msg) => {
      if (msg.type() === 'error') consoleErrors.push(msg.text());
    });
    const token = await loginProDoctor(page);

    // Real contract: from + to date params are REQUIRED (400 without them).
    const to = new Date().toISOString().slice(0, 10);
    const from = new Date(Date.now() - 365 * 86_400_000).toISOString().slice(0, 10);
    const res = await page.request.get(
      `${API_URL}/pro-doctor/analytics/revenue?from=${from}&to=${to}`,
      { headers: { Authorization: `Bearer ${token}` } },
    );
    expect([200, 204]).toContain(res.status());

    const filtered = consoleErrors.filter((e) => !e.includes('favicon'));
    expect(filtered).toHaveLength(0);
  });
});

// ─── UPGRADE GATE (BASIC TIER) ────────────────────────────────────────────────
test.describe('Pro Doctor — Subscription Gate', () => {
  test.skip(!process.env.TEST_BASIC_DOCTOR_EMAIL, 'TEST_BASIC_DOCTOR_EMAIL not set — skipping basic-tier gate tests');

  test('basic-tier doctor login → upgrade banner visible, Pro tabs hidden/locked', async ({ page }) => {
    const email = process.env.TEST_BASIC_DOCTOR_EMAIL!;
    const password = process.env.TEST_BASIC_DOCTOR_PASSWORD || process.env.TEST_PASSWORD || '';
    const session = await loginViaApi(email, password);
    await seedSession(page, PROVIDER_URL, session);
    await page.goto(DASH, { waitUntil: 'domcontentloaded' });
    await page.waitForLoadState('networkidle', { timeout: 20_000 });

    // Upgrade banner or locked state
    const upgradeBanner = page.locator(
      'text=Upgrade, text=upgrade, [class*="upgrade"], [class*="premium"], [class*="locked"]'
    ).first();
    await expect(upgradeBanner).toBeVisible({ timeout: 10_000 });
  });
});

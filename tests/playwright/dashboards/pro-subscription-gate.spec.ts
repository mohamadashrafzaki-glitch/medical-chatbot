/**
 * Pro Subscription Gate E2E Tests
 * Verifies that all Pro API routes enforce authentication and premium tier.
 * Uses page.request API calls — no UI navigation required.
 *
 * Test matrix:
 *   - Basic-tier doctor   → GET /api/pro-doctor/note-templates    → 403 PREMIUM_REQUIRED
 *   - Basic-tier pharmacy → GET /api/pro-pharmacy/suppliers       → 403 PREMIUM_REQUIRED
 *   - Basic-tier lab      → GET /api/pro-lab/report-templates     → 403 PREMIUM_REQUIRED
 *   - Patient role        → GET /api/pro-doctor/note-templates    → 403 (role mismatch)
 *   - Unauthenticated     → GET /api/pro-doctor/note-templates    → 401
 *
 * Env vars:
 *   TEST_BASIC_DOCTOR_EMAIL   — basic-tier doctor (no premium subscription)
 *   TEST_BASIC_PHARMACY_EMAIL — basic-tier pharmacy (no premium subscription)
 *   TEST_BASIC_LAB_EMAIL      — basic-tier lab (no premium subscription)
 *   TEST_PATIENT_EMAIL        — patient account
 *   TEST_PASSWORD / TEST_BASIC_DOCTOR_PASSWORD etc.
 *
 * NOTE: If TEST_BASIC_*_EMAIL vars are unset, those tests skip automatically.
 * The unauthenticated test always runs (no credentials needed).
 */
import { test, expect } from '@playwright/test';
import { API_URL } from '../playwright.config';
import { loginViaApi } from '../fixtures/auth';

// ─── BASIC-TIER DOCTOR ────────────────────────────────────────────────────────
test.describe('Subscription Gate — Basic-tier Doctor', () => {
  test.skip(!process.env.TEST_BASIC_DOCTOR_EMAIL, 'TEST_BASIC_DOCTOR_EMAIL not set');

  test('GET /pro-doctor/note-templates → 403 PREMIUM_REQUIRED', async ({ page }) => {
    const email = process.env.TEST_BASIC_DOCTOR_EMAIL!;
    const password = process.env.TEST_BASIC_DOCTOR_PASSWORD || process.env.TEST_PASSWORD || '';
    const session = await loginViaApi(email, password);

    const res = await page.request.get(`${API_URL}/pro-doctor/note-templates`, {
      headers: { Authorization: `Bearer ${session.accessToken}` },
    });
    expect(res.status()).toBe(403);
    const body = await res.json().catch(() => ({}));
    const errorCode: string = body.code ?? body.error ?? body.message ?? '';
    expect(errorCode.toUpperCase()).toContain('PREMIUM');
  });
});

// ─── BASIC-TIER PHARMACY ─────────────────────────────────────────────────────
test.describe('Subscription Gate — Basic-tier Pharmacy', () => {
  test.skip(!process.env.TEST_BASIC_PHARMACY_EMAIL, 'TEST_BASIC_PHARMACY_EMAIL not set');

  test('GET /pro-pharmacy/suppliers → 403 PREMIUM_REQUIRED', async ({ page }) => {
    const email = process.env.TEST_BASIC_PHARMACY_EMAIL!;
    const password = process.env.TEST_BASIC_PHARMACY_PASSWORD || process.env.TEST_PASSWORD || '';
    const session = await loginViaApi(email, password);

    const res = await page.request.get(`${API_URL}/pro-pharmacy/suppliers`, {
      headers: { Authorization: `Bearer ${session.accessToken}` },
    });
    expect(res.status()).toBe(403);
    const body = await res.json().catch(() => ({}));
    const errorCode: string = body.code ?? body.error ?? body.message ?? '';
    expect(errorCode.toUpperCase()).toContain('PREMIUM');
  });
});

// ─── BASIC-TIER LAB ───────────────────────────────────────────────────────────
test.describe('Subscription Gate — Basic-tier Lab', () => {
  test.skip(!process.env.TEST_BASIC_LAB_EMAIL, 'TEST_BASIC_LAB_EMAIL not set');

  test('GET /pro-lab/report-templates → 403 PREMIUM_REQUIRED', async ({ page }) => {
    const email = process.env.TEST_BASIC_LAB_EMAIL!;
    const password = process.env.TEST_BASIC_LAB_PASSWORD || process.env.TEST_PASSWORD || '';
    const session = await loginViaApi(email, password);

    const res = await page.request.get(`${API_URL}/pro-lab/report-templates`, {
      headers: { Authorization: `Bearer ${session.accessToken}` },
    });
    expect(res.status()).toBe(403);
    const body = await res.json().catch(() => ({}));
    const errorCode: string = body.code ?? body.error ?? body.message ?? '';
    expect(errorCode.toUpperCase()).toContain('PREMIUM');
  });
});

// ─── PATIENT ROLE ─────────────────────────────────────────────────────────────
test.describe('Subscription Gate — Patient role', () => {
  test.skip(!process.env.TEST_PATIENT_EMAIL, 'TEST_PATIENT_EMAIL not set');

  test('patient → any pro route → 403 (role mismatch before premium check)', async ({ page }) => {
    const email = process.env.TEST_PATIENT_EMAIL!;
    const password = process.env.TEST_PATIENT_PASSWORD || process.env.TEST_PASSWORD || '';
    const session = await loginViaApi(email, password);

    const res = await page.request.get(`${API_URL}/pro-doctor/note-templates`, {
      headers: { Authorization: `Bearer ${session.accessToken}` },
    });
    expect(res.status()).toBe(403);
  });
});

// ─── UNAUTHENTICATED ─────────────────────────────────────────────────────────
test.describe('Subscription Gate — Unauthenticated', () => {
  test('unauthenticated request → any pro route → 401', async ({ page }) => {
    const proRoutes = [
      `${API_URL}/pro-doctor/note-templates`,
      `${API_URL}/pro-pharmacy/suppliers`,
      `${API_URL}/pro-lab/report-templates`,
      `${API_URL}/pro-hospital/beds`,
      `${API_URL}/pro-staff/tasks`,
      `${API_URL}/billing/invoices`,
    ];

    for (const url of proRoutes) {
      const res = await page.request.get(url);
      expect(res.status(), `Expected 401 for unauthenticated ${url}`).toBe(401);
    }
  });
});

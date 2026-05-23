/**
 * Patient web-portal block — E2E spec
 *
 * Backend enforces: if role === 'patient' && Origin matches a web portal → 403.
 * Spec hits the API directly with spoofed Origin/Referer headers to verify the
 * enforcement is live, without needing a real browser session.
 *
 * Requires: TEST_PATIENT_EMAIL + TEST_PASSWORD (or TEST_PATIENT_PASSWORD) env vars.
 * Cross-ref: backend/routes/auth.routes.js patient-origin check.
 */
import { test, expect, request } from '@playwright/test';
import { API_URL } from '../playwright.config';
import { getCredentials } from '../fixtures/auth';

const API_BASE = API_URL.replace(/\/api\/?$/, '');

test.describe('Patient blocked from web portals', () => {
  test.skip(
    !process.env.TEST_PATIENT_EMAIL && !process.env.TEST_PATIENT_PASSWORD,
    'TEST_PATIENT_EMAIL / TEST_PATIENT_PASSWORD not set',
  );

  async function attemptPatientLogin(origin: string, referer: string) {
    const { email, password } = getCredentials('patient');
    const ctx = await request.newContext({
      extraHTTPHeaders: { Origin: origin, Referer: referer },
    });
    const res = await ctx.post(`${API_BASE}/api/auth/login`, {
      data: { email, password },
    });
    const body = await res.json().catch(() => ({}));
    await ctx.dispose();
    return { status: res.status(), body };
  }

  test('patient login via admin portal Origin returns 403', async () => {
    const { status, body } = await attemptPatientLogin(
      'https://admin.medime.dev',
      'https://admin.medime.dev/login',
    );
    expect(status).toBe(403);
    expect((body.error as string | undefined)?.toLowerCase()).toMatch(
      /patient|mobile/,
    );
  });

  test('patient login via provider portal Origin returns 403', async () => {
    const { status } = await attemptPatientLogin(
      'https://provider.medime.dev',
      'https://provider.medime.dev/login',
    );
    expect(status).toBe(403);
  });

  test('patient login with no Origin header succeeds (mobile app path)', async () => {
    const { email, password } = getCredentials('patient');
    const ctx = await request.newContext();
    const res = await ctx.post(`${API_BASE}/api/auth/login`, {
      data: { email, password },
    });
    await ctx.dispose();
    // Mobile API path (no web Origin) should succeed or return auth error, not 403
    expect(res.status()).not.toBe(403);
  });
});

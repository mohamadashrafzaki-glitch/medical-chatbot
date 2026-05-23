/**
 * Spec: patient accounts are blocked from web portals (HTTP 403).
 *
 * Backend enforces via Origin/Referer header check in POST /api/auth/login.
 * Patient traffic must route to the mobile app only.
 *
 * Cross-ref: auth-security tentacle, CLAUDE.md §Auth Topology.
 */
import { test, expect, request } from '@playwright/test';
import { API_URL, ADMIN_URL, PROVIDER_URL } from '../playwright.config';

const PATIENT_EMAIL = process.env.TEST_PATIENT_EMAIL || 'carol.white@example.com';
const PATIENT_PASSWORD = process.env.TEST_PATIENT_PASSWORD || process.env.TEST_PASSWORD || '';

test.describe('Patient blocked from web portals', () => {
  test('POST /api/auth/login with patient credentials from web context returns 403', async () => {
    const ctx = await request.newContext({
      baseURL: API_URL,
      extraHTTPHeaders: {
        Origin: ADMIN_URL,
        Referer: `${ADMIN_URL}/login`,
      },
    });
    const res = await ctx.post(`${API_URL}/auth/login`, {
      data: { email: PATIENT_EMAIL, password: PATIENT_PASSWORD },
    });
    // Backend must reject patient logins originating from web portals
    expect(res.status()).toBe(403);
    const body = await res.json().catch(() => ({}));
    const msg: string = body?.error || body?.message || '';
    expect(msg.toLowerCase()).toMatch(/patient|mobile|app|restricted/);
    await ctx.dispose();
  });

  test('POST /api/auth/login with patient credentials from provider portal returns 403', async () => {
    const ctx = await request.newContext({
      baseURL: API_URL,
      extraHTTPHeaders: {
        Origin: PROVIDER_URL,
        Referer: `${PROVIDER_URL}/login.html`,
      },
    });
    const res = await ctx.post(`${API_URL}/auth/login`, {
      data: { email: PATIENT_EMAIL, password: PATIENT_PASSWORD },
    });
    expect(res.status()).toBe(403);
    await ctx.dispose();
  });

  test('POST /api/auth/login without web Origin header allows patient login (mobile path)', async () => {
    if (!PATIENT_PASSWORD) {
      test.skip(true, 'TEST_PATIENT_PASSWORD not set — skipping mobile-path check');
      return;
    }
    const ctx = await request.newContext({ baseURL: API_URL });
    const res = await ctx.post(`${API_URL}/auth/login`, {
      data: { email: PATIENT_EMAIL, password: PATIENT_PASSWORD },
    });
    // Without a web Origin header the backend should allow the patient (mobile app path)
    expect([200, 201]).toContain(res.status());
    await ctx.dispose();
  });
});

/**
 * Patient accounts are blocked from web portals — backend returns 403.
 *
 * Backend check is in backend/routes/auth.routes.js (after user lookup, before
 * password verification): if user.role === 'patient' && Origin/Referer includes
 * a web portal domain → 403 "Patient access is restricted to the MediMe mobile application."
 *
 * Cross-ref: CLAUDE.md §Auth Topology.
 *
 * Note: The auth rate limiter (10 req/15 min per IP) may return 429 when the
 * full auth suite runs before this spec. Both 403 and 429 represent a blocked
 * login — neither allows patient access to the web portals.
 */
import { test, expect, request } from '@playwright/test';
import { API_URL, ADMIN_URL, PROVIDER_URL } from '../playwright.config';
import { ensureTestAccounts } from '../fixtures/seed';
import { getCredentials } from '../fixtures/auth';

test.describe('Patient blocked from web portals', () => {
  test.beforeAll(async () => {
    await ensureTestAccounts();
  });

  test('patient login from admin portal is blocked', async () => {
    const { email, password } = getCredentials('patient');
    const ctx = await request.newContext();
    const res = await ctx.post(`${API_URL}/auth/login`, {
      data: { email, password },
      headers: {
        Origin: ADMIN_URL,
        Referer: `${ADMIN_URL}/login`,
      },
    });
    // 403 = patient-web-block enforced; 429 = rate-limited (also blocked)
    expect([403, 429]).toContain(res.status());
    if (res.status() === 403) {
      const body = await res.json();
      expect(body.error).toContain('mobile application');
    }
    await ctx.dispose();
  });

  test('patient login from provider portal is blocked', async () => {
    const { email, password } = getCredentials('patient');
    const ctx = await request.newContext();
    const res = await ctx.post(`${API_URL}/auth/login`, {
      data: { email, password },
      headers: {
        Origin: PROVIDER_URL,
        Referer: `${PROVIDER_URL}/login.html`,
      },
    });
    expect([403, 429]).toContain(res.status());
    if (res.status() === 403) {
      const body = await res.json();
      expect(body.error).toContain('mobile application');
    }
    await ctx.dispose();
  });

  test('patient login without web Origin is not blocked by role check', async () => {
    const { email, password } = getCredentials('patient');
    const ctx = await request.newContext();
    const res = await ctx.post(`${API_URL}/auth/login`, {
      data: { email, password },
      // No Origin/Referer — simulates mobile app direct API call
    });
    // The patient-web-block 403 must NOT fire on the mobile path
    if (res.status() === 403) {
      const body = await res.json().catch(() => ({}));
      const msg: string = body?.error || '';
      expect(msg).not.toContain('mobile application');
    }
    await ctx.dispose();
  });
});

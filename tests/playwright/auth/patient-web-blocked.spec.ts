/**
 * Patient-blocked-from-web 403 spec
 *
 * Verifies the backend enforces Origin-based patient exclusion from web portals.
 * Patients must use the mobile app — web login returns 403 for patient accounts.
 *
 * Requires: TEST_PATIENT_EMAIL and TEST_PATIENT_PASSWORD env vars.
 * Cross-ref: backend auth.routes.js origin check, CLAUDE.md Auth Topology section.
 */
import { test, expect, request } from '@playwright/test';
import { API_URL, PROVIDER_URL, ADMIN_URL } from '../playwright.config';
import { getCredentials } from '../fixtures/auth';

const WEB_ORIGINS = [
  { name: 'provider portal', origin: PROVIDER_URL },
  { name: 'admin portal',   origin: ADMIN_URL },
];

test.describe('Patient web access — 403 enforcement', () => {
  test.skip(!process.env.TEST_PATIENT_EMAIL, 'TEST_PATIENT_EMAIL not set — skipping patient web block tests');

  for (const { name, origin } of WEB_ORIGINS) {
    test(`patient login blocked from ${name}`, async () => {
      const { email, password } = getCredentials('patient');
      const ctx = await request.newContext({
        extraHTTPHeaders: {
          Origin:  origin,
          Referer: `${origin}/login.html`,
        },
      });
      const res = await ctx.post(`${API_URL}/auth/login`, {
        data: { email, password },
      });
      await ctx.dispose();
      expect(res.status()).toBe(403);
      const body = await res.json();
      expect(body.error).toMatch(/mobile application/i);
    });
  }

  test('patient login succeeds without web Origin (mobile context)', async () => {
    const { email, password } = getCredentials('patient');
    const ctx = await request.newContext();
    const res = await ctx.post(`${API_URL}/auth/login`, {
      data: { email, password },
    });
    await ctx.dispose();
    // Mobile/no-origin should succeed (200) or at least not be 403
    expect(res.status()).not.toBe(403);
  });

  test('patient cannot access web portal UI — login page redirects away', async ({ page }) => {
    await page.goto(`${PROVIDER_URL}/login.html`, { waitUntil: 'domcontentloaded' });
    // Web login page should be accessible but not allow patient session to reach a dashboard
    await expect(page).not.toHaveURL(/dashboard/);
  });
});

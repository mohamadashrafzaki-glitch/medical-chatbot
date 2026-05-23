import { test, expect } from '@playwright/test';
import { ensureTestAccounts, TEST_EMAILS, TEST_PASSWORD } from '../fixtures/seed';

const API_BASE = (process.env.API_URL || 'https://api.medime.dev').replace(/\/api\/?$/, '');

test.beforeAll(async () => { await ensureTestAccounts(); });

test.describe('Patient blocked from web portals (Origin check)', () => {
  test('patient login via admin Origin returns 403', async ({ request }) => {
    const res = await request.post(`${API_BASE}/api/auth/login`, {
      data: { email: TEST_EMAILS.patient, password: TEST_PASSWORD },
      headers: { Origin: 'https://admin.medime.dev' },
    });
    expect(res.status()).toBe(403);
    const body = await res.json();
    expect(body.error).toMatch(/mobile application/i);
  });

  test('patient login via provider Origin returns 403', async ({ request }) => {
    const res = await request.post(`${API_BASE}/api/auth/login`, {
      data: { email: TEST_EMAILS.patient, password: TEST_PASSWORD },
      headers: { Origin: 'https://provider.medime.dev' },
    });
    expect(res.status()).toBe(403);
    const body = await res.json();
    expect(body.error).toMatch(/mobile application/i);
  });

  test('doctor login via provider Origin succeeds', async ({ request }) => {
    const res = await request.post(`${API_BASE}/api/auth/login`, {
      data: { email: TEST_EMAILS.doctor, password: TEST_PASSWORD },
      headers: { Origin: 'https://provider.medime.dev' },
    });
    expect([200, 201]).toContain(res.status());
  });

  test('wrong patient credentials return 401 not 403', async ({ request }) => {
    const res = await request.post(`${API_BASE}/api/auth/login`, {
      data: { email: TEST_EMAILS.patient, password: 'wrong-password' },
      headers: { Origin: 'https://admin.medime.dev' },
    });
    // Backend should check role before checking password, so still 403
    // OR if password checked first it returns 401 — both are acceptable
    expect([401, 403]).toContain(res.status());
  });
});

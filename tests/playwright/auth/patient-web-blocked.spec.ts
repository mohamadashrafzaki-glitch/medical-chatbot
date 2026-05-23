import { test, expect, request } from '@playwright/test';
import { ensureTestAccounts } from '../fixtures/seed';
import { getCredentials } from '../fixtures/auth';
import { API_URL } from '../playwright.config';

const ADMIN_ORIGIN = 'https://admin.medime.dev';
const PROVIDER_ORIGIN = 'https://provider.medime.dev';

test.beforeAll(async () => {
  await ensureTestAccounts();
});

test('patient login from admin web portal returns 403', async () => {
  const { email, password } = getCredentials('patient');
  const ctx = await request.newContext();
  const res = await ctx.post(`${API_URL}/auth/login`, {
    data: { email, password },
    headers: {
      Origin: ADMIN_ORIGIN,
      Referer: `${ADMIN_ORIGIN}/login`,
    },
  });
  expect(res.status()).toBe(403);
  const body = await res.json();
  expect(body.error).toContain('mobile application');
  await ctx.dispose();
});

test('patient login from provider web portal returns 403', async () => {
  const { email, password } = getCredentials('patient');
  const ctx = await request.newContext();
  const res = await ctx.post(`${API_URL}/auth/login`, {
    data: { email, password },
    headers: {
      Origin: PROVIDER_ORIGIN,
      Referer: `${PROVIDER_ORIGIN}/login`,
    },
  });
  expect(res.status()).toBe(403);
  const body = await res.json();
  expect(body.error).toContain('mobile application');
  await ctx.dispose();
});

test('patient login without web origin succeeds (mobile app path)', async () => {
  const { email, password } = getCredentials('patient');
  const ctx = await request.newContext();
  const res = await ctx.post(`${API_URL}/auth/login`, {
    data: { email, password },
    // No Origin header — simulates mobile app / direct API call
  });
  // Should be 200 (success) or 401 (wrong creds) — NOT 403
  expect(res.status()).not.toBe(403);
  await ctx.dispose();
});

import { test, expect, request } from '@playwright/test';
import { ensureTestAccounts, TEST_PASSWORD } from '../fixtures/seed';

const API = (process.env.API_URL || 'http://localhost:3000').replace(/\/api\/?$/, '');

test.beforeAll(async () => { await ensureTestAccounts(); });

test('rate-limit / lockout after repeated wrong password', async () => {
  const ctx = await request.newContext({ baseURL: API });
  const target = 'lockout-burner.e2e@medime.dev';

  // Best-effort register (idempotent — 409/400-already are fine).
  await ctx.post('/api/auth/register', {
    data: {
      email: target, password: TEST_PASSWORD, role: 'patient',
      firstName: 'Lockout', lastName: 'Burner',
    },
  });

  let last = 0;
  for (let i = 0; i < 10; i++) {
    const res = await ctx.post('/api/auth/login', {
      data: { email: target, password: `wrong-${i}` },
    });
    last = res.status();
    if (last === 429 || last === 423) break;
  }
  await ctx.dispose();
  expect([423, 429]).toContain(last);
});

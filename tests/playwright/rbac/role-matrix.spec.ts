import { test, expect, request } from '@playwright/test';
import { ensureTestAccounts } from '../fixtures/seed';
import { loginViaApi, getCredentials } from '../fixtures/auth';

const API = (process.env.API_URL || 'http://localhost:3000').replace(/\/api\/?$/, '');

test.beforeAll(async () => { await ensureTestAccounts(); });

type Role = 'patient' | 'doctor' | 'pharmacy' | 'lab' | 'hospital';

// (role)  → endpoints that must return 401/403 for that role
const FORBIDDEN: Record<Role, Array<{ method: 'GET' | 'PUT' | 'POST' | 'DELETE'; path: string; body?: unknown }>> = {
  patient: [
    { method: 'GET',  path: '/api/admin/users' },
    { method: 'GET',  path: '/api/lab/orders' },
    { method: 'GET',  path: '/api/pharmacy/orders' },
    { method: 'GET',  path: '/api/staff/team' },
  ],
  doctor: [
    { method: 'GET',  path: '/api/admin/users' },
    { method: 'GET',  path: '/api/lab/orders' },
    { method: 'GET',  path: '/api/pharmacy/inventory' },
    { method: 'PUT',  path: '/api/pharmacy/info', body: { name: 'hax' } },
  ],
  pharmacy: [
    { method: 'GET',  path: '/api/admin/users' },
    { method: 'GET',  path: '/api/lab/orders' },
    { method: 'PUT',  path: '/api/lab/info', body: { name: 'hax' } },
  ],
  lab: [
    { method: 'GET',  path: '/api/admin/users' },
    { method: 'GET',  path: '/api/pharmacy/inventory' },
    { method: 'PUT',  path: '/api/pharmacy/info', body: { name: 'hax' } },
  ],
  hospital: [
    { method: 'GET',  path: '/api/admin/users' },
    { method: 'GET',  path: '/api/lab/orders' },
    { method: 'GET',  path: '/api/pharmacy/inventory' },
    { method: 'PUT',  path: '/api/lab/info', body: { name: 'hax' } },
  ],
};

for (const role of Object.keys(FORBIDDEN) as Role[]) {
  test(`RBAC: ${role} is forbidden from cross-role endpoints`, async () => {
    const { email, password } = getCredentials(role);
    const session = await loginViaApi(email, password);
    const ctx = await request.newContext({
      baseURL: API,
      extraHTTPHeaders: { Authorization: `Bearer ${session.accessToken}` },
    });
    for (const ep of FORBIDDEN[role]) {
      const res = await ctx.fetch(ep.path, { method: ep.method, data: ep.body });
      expect(res.status(), `${role} ${ep.method} ${ep.path} should be 401/403, got ${res.status()}`)
        .toBeGreaterThanOrEqual(400);
      expect([401, 403]).toContain(res.status());
    }
    await ctx.dispose();
  });
}

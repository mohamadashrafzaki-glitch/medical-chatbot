// API-layer RBAC matrix. Mirrors the Playwright variant but runs in Jest so
// it shows up in the backend security report.

const request = require('supertest');

const API = process.env.API_BASE || 'http://localhost:3000';
const PASS = process.env.TEST_PASS || 'TestPass!@#123';

const EMAILS = {
  patient:  'patient.e2e@medime.dev',
  doctor:   'doctor.e2e@medime.dev',
  pharmacy: 'pharmacy.e2e@medime.dev',
  lab:      'lab.e2e@medime.dev',
  hospital: 'hospital.e2e@medime.dev',
};

const FORBIDDEN = {
  patient:  [['GET','/api/admin/users'], ['GET','/api/lab/orders'], ['GET','/api/pharmacy/orders']],
  doctor:   [['GET','/api/admin/users'], ['GET','/api/lab/orders'], ['GET','/api/pharmacy/inventory']],
  pharmacy: [['GET','/api/admin/users'], ['GET','/api/lab/orders']],
  lab:      [['GET','/api/admin/users'], ['GET','/api/pharmacy/inventory']],
  hospital: [['GET','/api/admin/users'], ['GET','/api/lab/orders'], ['GET','/api/pharmacy/inventory']],
};

async function tokenFor(role) {
  const r = await request(API).post('/api/auth/login').send({ email: EMAILS[role], password: PASS });
  if (!r.ok) throw new Error(`login as ${role} failed: ${r.status} ${r.text}`);
  return r.body.accessToken;
}

describe.each(Object.keys(FORBIDDEN))('RBAC: %s', (role) => {
  let token;
  beforeAll(async () => { token = await tokenFor(role); });

  test.each(FORBIDDEN[role])('%s %s → 401/403', async (method, path) => {
    const r = await request(API)[method.toLowerCase()](path).set('Authorization', `Bearer ${token}`);
    expect([401, 403]).toContain(r.status);
  });
});

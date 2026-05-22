// API-layer RBAC matrix. Mirrors the Playwright variant but runs in Jest so
// it shows up in the backend security report.
//
// Audit coverage (2026-05): All 20 route files checked for missing authorize()
// calls. Critical fixes applied to admin.routes.js (24 unguarded routes),
// chat.routes.js (IDOR on session messages), reports.routes.js (IDOR on /:id).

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

// Routes that non-admin roles MUST be blocked from.
// All of these were previously unguarded despite living under /api/admin/.
const ADMIN_ONLY_ROUTES = [
  ['GET',    '/api/admin/users'],
  ['PUT',    '/api/admin/users/00000000-0000-0000-0000-000000000000/password'],
  ['PUT',    '/api/admin/users/00000000-0000-0000-0000-000000000000/profile'],
  ['PUT',    '/api/admin/users/00000000-0000-0000-0000-000000000000/toggle-active'],
  ['DELETE', '/api/admin/users/00000000-0000-0000-0000-000000000000'],
  ['PUT',    '/api/admin/verify-license/00000000-0000-0000-0000-000000000000'],
  ['GET',    '/api/admin/appointments'],
  ['PUT',    '/api/admin/appointments/00000000-0000-0000-0000-000000000000'],
  ['GET',    '/api/admin/entity-profile/00000000-0000-0000-0000-000000000000'],
  ['GET',    '/api/admin/entity-staff/00000000-0000-0000-0000-000000000000'],
  ['POST',   '/api/admin/entity-staff'],
  ['GET',    '/api/admin/subscriptions'],
  ['POST',   '/api/admin/subscriptions/activate'],
  ['GET',    '/api/admin/analytics'],
  ['GET',    '/api/admin/audit-logs'],
  ['GET',    '/api/admin/labs'],
  ['GET',    '/api/admin/deletion-requests'],
  ['GET',    '/api/admin/lab-orders'],
  ['PUT',    '/api/admin/users/00000000-0000-0000-0000-000000000000/permissions'],
];

const FORBIDDEN = {
  patient:  [...ADMIN_ONLY_ROUTES, ['GET','/api/lab/orders'], ['GET','/api/pharmacy/orders']],
  doctor:   [...ADMIN_ONLY_ROUTES, ['GET','/api/lab/orders'], ['GET','/api/pharmacy/inventory']],
  pharmacy: [...ADMIN_ONLY_ROUTES, ['GET','/api/lab/orders']],
  lab:      [...ADMIN_ONLY_ROUTES, ['GET','/api/pharmacy/inventory']],
  hospital: [...ADMIN_ONLY_ROUTES, ['GET','/api/lab/orders'], ['GET','/api/pharmacy/inventory']],
};

async function tokenFor(role) {
  const r = await request(API).post('/api/auth/login').send({ email: EMAILS[role], password: PASS });
  if (!r.ok) throw new Error(`login as ${role} failed: ${r.status} ${r.text}`);
  return r.body.accessToken;
}

describe.each(Object.keys(FORBIDDEN))('RBAC: %s cannot access admin/restricted routes', (role) => {
  let token;
  beforeAll(async () => { token = await tokenFor(role); });

  test.each(FORBIDDEN[role])('%s %s → 401/403', async (method, path) => {
    const r = await request(API)[method.toLowerCase()](path).set('Authorization', `Bearer ${token}`);
    expect([401, 403]).toContain(r.status);
  });
});

// Unauthenticated access must be blocked for all protected routes.
describe('RBAC: unauthenticated requests', () => {
  test.each([
    ['GET',  '/api/admin/users'],
    ['GET',  '/api/admin/analytics'],
    ['GET',  '/api/admin/audit-logs'],
    ['GET',  '/api/users/profile'],
    ['GET',  '/api/appointments'],
    ['GET',  '/api/notifications'],
  ])('%s %s without token → 401', async (method, path) => {
    const r = await request(API)[method.toLowerCase()](path);
    expect(r.status).toBe(401);
  });
});

// IDOR: chat session messages must only be readable by session owner.
describe('IDOR: chat session ownership', () => {
  let patientToken;
  let doctorToken;

  beforeAll(async () => {
    [patientToken, doctorToken] = await Promise.all([
      tokenFor('patient'),
      tokenFor('doctor'),
    ]);
  });

  test('doctor cannot read a patient chat session messages', async () => {
    // First create a session as patient
    const chatRes = await request(API)
      .post('/api/chat/message')
      .set('Authorization', `Bearer ${patientToken}`)
      .send({ message: 'RBAC audit test message' });
    // May fail if Gemini is down — skip session check in that case
    if (chatRes.status !== 200 && chatRes.status !== 201) return;

    const sessionId = chatRes.body.sessionId;
    if (!sessionId) return;

    const r = await request(API)
      .get(`/api/chat/sessions/${sessionId}/messages`)
      .set('Authorization', `Bearer ${doctorToken}`);
    expect([403, 404]).toContain(r.status);
  });
});

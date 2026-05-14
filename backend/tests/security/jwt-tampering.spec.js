// JWT tampering and abuse cases — all must be rejected.

const request = require('supertest');
const jwt = require('jsonwebtoken');

const API = process.env.API_BASE || 'http://localhost:3000';
const SECRET = process.env.JWT_SECRET;

function flipLastChar(token) {
  // Flip one char of the signature segment
  const parts = token.split('.');
  const sig = parts[2];
  const lastChar = sig[sig.length - 1];
  const swapped = lastChar === 'A' ? 'B' : 'A';
  parts[2] = sig.slice(0, -1) + swapped;
  return parts.join('.');
}

async function getValidPatientToken() {
  const email = process.env.TEST_PATIENT_EMAIL || 'patient.e2e@medime.dev';
  const password = process.env.TEST_PATIENT_PASS || 'TestPass!@#123';
  const res = await request(API).post('/api/auth/login').send({ email, password });
  if (!res.ok) throw new Error(`could not log in test patient: ${res.status} ${res.text}`);
  return res.body.accessToken;
}

describe('JWT tampering', () => {
  let validToken;

  beforeAll(async () => {
    validToken = await getValidPatientToken();
    if (!SECRET) throw new Error('JWT_SECRET env var required for tampering tests');
  });

  test('1. flipped signature → 401', async () => {
    const tampered = flipLastChar(validToken);
    const r = await request(API).get('/api/users/profile').set('Authorization', `Bearer ${tampered}`);
    expect(r.status).toBe(401);
  });

  test('2. re-signed with wrong secret → 401', async () => {
    const decoded = jwt.decode(validToken);
    const evil = jwt.sign(decoded, 'not-the-real-secret-' + Math.random());
    const r = await request(API).get('/api/users/profile').set('Authorization', `Bearer ${evil}`);
    expect(r.status).toBe(401);
  });

  test('3. role-escalated payload with original signature → 401', async () => {
    const [head, payload, sig] = validToken.split('.');
    const decoded = JSON.parse(Buffer.from(payload, 'base64').toString());
    decoded.role = 'admin';
    const evilPayload = Buffer.from(JSON.stringify(decoded)).toString('base64url');
    const evil = [head, evilPayload, sig].join('.');
    const r = await request(API).get('/api/admin/users').set('Authorization', `Bearer ${evil}`);
    expect(r.status).toBe(401);
  });

  test('4. expired token → 401 with TOKEN_EXPIRED code', async () => {
    const decoded = jwt.decode(validToken);
    const expired = jwt.sign(
      { userId: decoded.userId, role: decoded.role, iat: 1, exp: 2 },
      SECRET
    );
    const r = await request(API).get('/api/users/profile').set('Authorization', `Bearer ${expired}`);
    expect(r.status).toBe(401);
    // Optional shape check — only if the API returns a code field
    if (r.body?.code) expect(r.body.code).toMatch(/TOKEN_EXPIRED|EXPIRED/i);
  });

  test('5. token with no Authorization header → 401', async () => {
    const r = await request(API).get('/api/users/profile');
    expect(r.status).toBe(401);
  });
});

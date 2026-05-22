// Refresh token revocation — token must be rejected after logout.

const request = require('supertest');

const API = process.env.API_BASE || 'http://localhost:3000';
const EMAIL = process.env.TEST_PATIENT_EMAIL || 'patient.e2e@medime.dev';
const PASS = process.env.TEST_PATIENT_PASS || 'TestPass!@#123';

async function login() {
  const r = await request(API).post('/api/auth/login').send({ email: EMAIL, password: PASS });
  if (!r.ok) throw new Error(`login failed: ${r.status} ${r.text}`);
  return { accessToken: r.body.accessToken, refreshToken: r.body.refreshToken };
}

describe('Refresh token revocation', () => {
  test('1. refresh works before logout', async () => {
    const { refreshToken } = await login();
    const r = await request(API).post('/api/auth/refresh').send({ refreshToken });
    expect(r.status).toBe(200);
    expect(r.body).toHaveProperty('accessToken');
    expect(r.body).toHaveProperty('refreshToken');
  });

  test('2. refresh token is rejected after logout', async () => {
    const { accessToken, refreshToken } = await login();

    const logout = await request(API)
      .post('/api/auth/logout')
      .set('Authorization', `Bearer ${accessToken}`);
    expect(logout.status).toBe(200);

    const r = await request(API).post('/api/auth/refresh').send({ refreshToken });
    expect(r.status).toBe(401);
  });

  test('3. rotated-away refresh token is rejected (token rotation)', async () => {
    const { refreshToken: original } = await login();

    // First refresh — rotates the token
    const rotate = await request(API).post('/api/auth/refresh').send({ refreshToken: original });
    expect(rotate.status).toBe(200);

    // Old token no longer valid
    const r = await request(API).post('/api/auth/refresh').send({ refreshToken: original });
    expect(r.status).toBe(401);
  });

  test('4. missing refresh token body → 400', async () => {
    const r = await request(API).post('/api/auth/refresh').send({});
    expect(r.status).toBe(400);
  });
});

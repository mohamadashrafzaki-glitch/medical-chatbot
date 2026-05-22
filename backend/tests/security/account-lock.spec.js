// Account lock — 5 consecutive failed logins lock the account.
// On subsequent attempt the server must return 423 (or 401) with a lock message.
//
// Prereq: live server running at API_BASE (default http://localhost:3000).
// Each run registers a fresh throwaway patient account (unique timestamp email)
// so lock state from previous runs never bleeds in.

const request = require('supertest');

const API = process.env.API_BASE || 'http://localhost:3000';
const WRONG_PASS = 'WrongPassword!@#999';
const VALID_PASS = 'ValidPass!@#Test1';

describe('Account lock', () => {
  let testEmail;

  beforeAll(async () => {
    testEmail = `locktest.${Date.now()}@medime.dev`;
    const res = await request(API).post('/api/auth/register').send({
      email: testEmail,
      password: VALID_PASS,
      role: 'patient',
      firstName: 'LockTest',
      lastName: 'User',
    });
    if (res.status !== 201) {
      throw new Error(`Could not create lock-test user: ${res.status} ${JSON.stringify(res.body)}`);
    }
  });

  test('1: first wrong password → 401 not yet locked', async () => {
    const r = await request(API).post('/api/auth/login').send({ email: testEmail, password: WRONG_PASS });
    expect(r.status).toBe(401);
    expect(r.body.error).toMatch(/invalid credentials/i);
  });

  test('2: second wrong password → 401', async () => {
    const r = await request(API).post('/api/auth/login').send({ email: testEmail, password: WRONG_PASS });
    expect(r.status).toBe(401);
  });

  test('3: third wrong password → 401', async () => {
    const r = await request(API).post('/api/auth/login').send({ email: testEmail, password: WRONG_PASS });
    expect(r.status).toBe(401);
  });

  test('4: fourth wrong password → 401', async () => {
    const r = await request(API).post('/api/auth/login').send({ email: testEmail, password: WRONG_PASS });
    expect(r.status).toBe(401);
  });

  test('5: fifth wrong password → 401 and triggers lock', async () => {
    const r = await request(API).post('/api/auth/login').send({ email: testEmail, password: WRONG_PASS });
    expect(r.status).toBe(401);
  });

  test('6: sixth attempt with wrong password → 423 locked', async () => {
    const r = await request(API).post('/api/auth/login').send({ email: testEmail, password: WRONG_PASS });
    expect([401, 423]).toContain(r.status);
    expect(r.body.error).toMatch(/locked/i);
  });

  test('7: correct password also blocked while account is locked → 423', async () => {
    const r = await request(API).post('/api/auth/login').send({ email: testEmail, password: VALID_PASS });
    expect(r.status).toBe(423);
    expect(r.body.error).toMatch(/locked/i);
  });
});

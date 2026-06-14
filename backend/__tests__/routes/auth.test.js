require('../setup');

const request = require('supertest');
const express = require('express');

// ---------------------------------------------------------------------------
// Mocks — must be hoisted before any require() of the route under test.
// ---------------------------------------------------------------------------

jest.mock('../../config/database', () => ({
  query: jest.fn(),
  pool: { connect: jest.fn() },
}));

jest.mock('../../middleware/auth', () => ({
  authenticate: (req, _res, next) => {
    req.user = { id: 'user-123', email: 'test@example.com', role: 'patient', is_active: true };
    next();
  },
  authorize: (..._roles) => (_req, _res, next) => next(),
}));

jest.mock('../../middleware/rateLimiter', () => ({
  authRateLimiter: (_req, _res, next) => next(),
  globalRateLimiter: (_req, _res, next) => next(),
  chatRateLimiter: (_req, _res, next) => next(),
}));

jest.mock('../../middleware/validation', () => ({
  validate: () => (_req, _res, next) => next(),
  schemas: {},
}));

jest.mock('../../middleware/audit', () => ({
  auditLog: () => (_req, _res, next) => next(),
}));

jest.mock('../../utils/mailer', () => ({
  sendMail: jest.fn().mockResolvedValue(undefined),
}));

jest.mock('../../utils/mfa', () => ({
  encryptSecret: jest.fn((s) => `enc:${s}`),
  generateTotpSecret: jest.fn(() => ({ base32: 'TOTPSECRET123' })),
  generateQrCodeDataUrl: jest.fn().mockResolvedValue('data:image/png;base64,fake'),
  verifyTotp: jest.fn().mockReturnValue(true),
}));

jest.mock('../../utils/fcm', () => ({
  sendPushToUser: jest.fn().mockResolvedValue(undefined),
  sendPushNotification: jest.fn().mockResolvedValue(true),
}));

jest.mock('../../utils/realtime', () => ({
  emitToUser: jest.fn(),
}));

jest.mock('../../utils/jwt', () => ({
  generateAccessToken: jest.fn(() => 'access-token'),
  generateRefreshToken: jest.fn(() => 'refresh-token'),
  hashPassword: jest.fn().mockResolvedValue('hashed-password'),
  comparePassword: jest.fn().mockResolvedValue(true),
  hashToken: jest.fn((t) => `hash:${t}`),
  generateMfaToken: jest.fn(() => 'mfa-token'),
  verifyMfaToken: jest.fn(() => ({ userId: 'user-123' })),
}));

// jsonwebtoken is used directly in the /refresh route
jest.mock('jsonwebtoken', () => ({
  verify: jest.fn(),
  sign: jest.fn(() => 'signed-token'),
}));

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

const { query, pool } = require('../../config/database');
const { comparePassword, verifyMfaToken } = require('../../utils/jwt');

// Transactional client used by the new-user registration block (pool.connect()).
// Each test that hits the new-user path queues its INSERT/UPDATE results here.
let mockClient;
const { verifyTotp } = require('../../utils/mfa');
const jwt = require('jsonwebtoken');

function buildApp() {
  const app = express();
  app.use(express.json());
  app.use('/', require('../../routes/auth.routes'));
  // Simple error handler so 5xx details surface in tests
  app.use((err, _req, res, _next) => {
    res.status(err.status || 500).json({ error: err.message || 'Internal error' });
  });
  return app;
}

let app;

beforeEach(() => {
  jest.clearAllMocks();
  app = buildApp();
  // Reset the once-queue too (clearAllMocks keeps queued mockResolvedValueOnce),
  // so a guard-rejection test that queues nothing can't leak into the next test.
  query.mockReset();
  // Default: return empty rows (most "not found" paths)
  query.mockResolvedValue({ rows: [] });
  // Transactional client for the new-user register block. BEGIN/COMMIT/ROLLBACK
  // and every insert resolve to empty rows unless a test queues otherwise.
  mockClient = { query: jest.fn().mockResolvedValue({ rows: [] }), release: jest.fn() };
  pool.connect.mockResolvedValue(mockClient);
});

// ---------------------------------------------------------------------------
// GET /check-email
// ---------------------------------------------------------------------------

describe('GET /check-email', () => {
  it('returns 400 when email query param is missing', async () => {
    const res = await request(app).get('/check-email');
    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/email required/i);
  });

  it('returns available:true when no patient exists with that email', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(app).get('/check-email?email=new@example.com');
    expect(res.status).toBe(200);
    expect(res.body.available).toBe(true);
  });

  it('returns available:false when a patient already has that email', async () => {
    query.mockResolvedValueOnce({ rows: [{ 1: 1 }] });
    const res = await request(app).get('/check-email?email=taken@example.com');
    expect(res.status).toBe(200);
    expect(res.body.available).toBe(false);
  });
});

// ---------------------------------------------------------------------------
// POST /register
// ---------------------------------------------------------------------------

describe('POST /register', () => {
  it('blocks provider self-registration with 403', async () => {
    const res = await request(app)
      .post('/register')
      .send({ role: 'doctor', email: 'doc@example.com', password: 'pass1234' });
    expect(res.status).toBe(403);
    expect(res.body.error).toMatch(/Provider self-registration/);
  });

  it('returns 409 when patient email already exists', async () => {
    query.mockResolvedValueOnce({ rows: [{ id: 'existing-id', role: 'patient', is_email_verified: true }] });
    const res = await request(app)
      .post('/register')
      .send({ role: 'patient', email: 'existing@example.com', password: 'pass1234', firstName: 'A', lastName: 'B' });
    expect(res.status).toBe(409);
    expect(res.body.error).toMatch(/already have a patient account/i);
  });

  it('creates new patient and returns 201 with requiresEmailVerification', async () => {
    // check existing → none (uses pooled query)
    query.mockResolvedValueOnce({ rows: [] });
    // Transactional block: BEGIN, INSERT users (RETURNING), INSERT profile, UPDATE code, COMMIT
    mockClient.query
      .mockResolvedValueOnce({ rows: [] })                                                  // BEGIN
      .mockResolvedValueOnce({ rows: [{ id: 'new-id', email: 'new@example.com', role: 'patient' }] }) // INSERT users
      .mockResolvedValueOnce({ rows: [] })                                                  // INSERT user_profiles
      .mockResolvedValueOnce({ rows: [] })                                                  // UPDATE verification code
      .mockResolvedValueOnce({ rows: [] });                                                 // COMMIT

    const res = await request(app)
      .post('/register')
      .send({ role: 'patient', email: 'new@example.com', password: 'pass1234', firstName: 'Jane', lastName: 'Doe' });

    expect(res.status).toBe(201);
    expect(res.body.requiresEmailVerification).toBe(true);
    expect(res.body.email).toBe('new@example.com');
    // Atomicity: the user INSERT ran inside a transaction (BEGIN before COMMIT).
    const sqls = mockClient.query.mock.calls.map(([sql]) => sql);
    expect(sqls[0]).toBe('BEGIN');
    expect(sqls).toContain('COMMIT');
    expect(sqls.some(s => s.includes('INSERT INTO users'))).toBe(true);
    expect(mockClient.release).toHaveBeenCalled();
  });

  it('rolls back the transaction (no orphaned users row) when user_profiles INSERT fails', async () => {
    query.mockResolvedValueOnce({ rows: [] }); // check existing → none
    mockClient.query
      .mockResolvedValueOnce({ rows: [] })                                                  // BEGIN
      .mockResolvedValueOnce({ rows: [{ id: 'new-id', email: 'new@example.com', role: 'patient' }] }) // INSERT users
      .mockRejectedValueOnce(new Error('invalid input syntax for type date'))               // INSERT user_profiles fails
      .mockResolvedValueOnce({ rows: [] });                                                 // ROLLBACK

    const res = await request(app)
      .post('/register')
      .send({ role: 'patient', email: 'new@example.com', password: 'pass1234', firstName: 'Jane', lastName: 'Doe' });

    expect(res.status).toBe(500);
    const sqls = mockClient.query.mock.calls.map(([sql]) => sql);
    expect(sqls).toContain('ROLLBACK');
    expect(sqls).not.toContain('COMMIT'); // never committed → users row not persisted
    expect(mockClient.release).toHaveBeenCalled();
  });

  it('rejects a malformed (DD/MM) dateOfBirth with 400 and inserts NO users row', async () => {
    // No query mocks queued: the guard must reject BEFORE any DB call.
    const res = await request(app)
      .post('/register')
      .send({ role: 'patient', email: 'dob@example.com', password: 'pass1234', firstName: 'Jane', lastName: 'Doe', dateOfBirth: '31/12/1990' });

    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/dateOfBirth must be ISO 8601/i);
    // Guard runs before any DB work: no transaction opened, no users INSERT.
    expect(pool.connect).not.toHaveBeenCalled();
    expect(mockClient.query).not.toHaveBeenCalled();
    expect(query.mock.calls.some(([sql]) => /INSERT INTO users/.test(sql))).toBe(false);
  });

  it('rejects an impossible calendar dateOfBirth (2024-02-30) with 400', async () => {
    const res = await request(app)
      .post('/register')
      .send({ role: 'patient', email: 'dob2@example.com', password: 'pass1234', firstName: 'Jane', lastName: 'Doe', dateOfBirth: '2024-02-30' });
    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/dateOfBirth must be ISO 8601/i);
    expect(pool.connect).not.toHaveBeenCalled();
  });

  it('accepts a valid YYYY-MM-DD dateOfBirth and creates the patient (201)', async () => {
    query.mockResolvedValueOnce({ rows: [] }); // check existing → none
    mockClient.query
      .mockResolvedValueOnce({ rows: [] })                                                  // BEGIN
      .mockResolvedValueOnce({ rows: [{ id: 'dob-id', email: 'good@example.com', role: 'patient' }] }) // INSERT users
      .mockResolvedValueOnce({ rows: [] })                                                  // INSERT user_profiles
      .mockResolvedValueOnce({ rows: [] })                                                  // UPDATE verification code
      .mockResolvedValueOnce({ rows: [] });                                                 // COMMIT

    const res = await request(app)
      .post('/register')
      .send({ role: 'patient', email: 'good@example.com', password: 'pass1234', firstName: 'Jane', lastName: 'Doe', dateOfBirth: '1990-12-31' });

    expect(res.status).toBe(201);
    expect(res.body.requiresEmailVerification).toBe(true);
    // the valid date was passed straight through to the profile INSERT (no coercion)
    const profileInsert = mockClient.query.mock.calls.find(([sql]) => sql.includes('INSERT INTO user_profiles'));
    expect(profileInsert).toBeDefined();
    expect(profileInsert[1]).toContain('1990-12-31');
  });

  it('persists biological_sex="male" in the user_profiles INSERT when biologicalSex="male"', async () => {
    query.mockResolvedValueOnce({ rows: [] }); // check existing → none
    mockClient.query
      .mockResolvedValueOnce({ rows: [] })                                                  // BEGIN
      .mockResolvedValueOnce({ rows: [{ id: 'sex-id', email: 'sex@example.com', role: 'patient' }] }) // INSERT users
      .mockResolvedValueOnce({ rows: [] })                                                  // INSERT user_profiles
      .mockResolvedValueOnce({ rows: [] })                                                  // UPDATE verification code
      .mockResolvedValueOnce({ rows: [] });                                                 // COMMIT

    const res = await request(app)
      .post('/register')
      .send({ role: 'patient', email: 'sex@example.com', password: 'pass1234', firstName: 'Jane', lastName: 'Doe', biologicalSex: 'male' });

    expect(res.status).toBe(201);
    const profileInsert = mockClient.query.mock.calls.find(([sql]) => sql.includes('INSERT INTO user_profiles'));
    expect(profileInsert).toBeDefined();
    expect(profileInsert[0]).toMatch(/biological_sex/);
    expect(profileInsert[1]).toContain('male'); // normalized value reached the DB params
  });

  it('maps biologicalSex="other" → "undisclosed" in the user_profiles INSERT', async () => {
    query.mockResolvedValueOnce({ rows: [] }); // check existing → none
    mockClient.query
      .mockResolvedValueOnce({ rows: [] })                                                  // BEGIN
      .mockResolvedValueOnce({ rows: [{ id: 'oth-id', email: 'oth@example.com', role: 'patient' }] }) // INSERT users
      .mockResolvedValueOnce({ rows: [] })                                                  // INSERT user_profiles
      .mockResolvedValueOnce({ rows: [] })                                                  // UPDATE verification code
      .mockResolvedValueOnce({ rows: [] });                                                 // COMMIT

    const res = await request(app)
      .post('/register')
      .send({ role: 'patient', email: 'oth@example.com', password: 'pass1234', firstName: 'Jane', lastName: 'Doe', biologicalSex: 'other' });

    expect(res.status).toBe(201);
    const profileInsert = mockClient.query.mock.calls.find(([sql]) => sql.includes('INSERT INTO user_profiles'));
    expect(profileInsert[1]).toContain('undisclosed'); // "other" is not in the CHECK set → mapped
    expect(profileInsert[1]).not.toContain('other');   // raw "other" never reaches the DB
  });

  it('never sends a biological_sex value outside the CHECK set (junk → NULL, not raw)', async () => {
    query.mockResolvedValueOnce({ rows: [] }); // check existing → none
    mockClient.query
      .mockResolvedValueOnce({ rows: [] })                                                  // BEGIN
      .mockResolvedValueOnce({ rows: [{ id: 'jnk-id', email: 'jnk@example.com', role: 'patient' }] }) // INSERT users
      .mockResolvedValueOnce({ rows: [] })                                                  // INSERT user_profiles
      .mockResolvedValueOnce({ rows: [] })                                                  // UPDATE verification code
      .mockResolvedValueOnce({ rows: [] });                                                 // COMMIT

    const res = await request(app)
      .post('/register')
      .send({ role: 'patient', email: 'jnk@example.com', password: 'pass1234', firstName: 'Jane', lastName: 'Doe', biologicalSex: 'XYZ-not-valid' });

    expect(res.status).toBe(201);
    const profileInsert = mockClient.query.mock.calls.find(([sql]) => sql.includes('INSERT INTO user_profiles'));
    // biological_sex is the 6th column / param[5]; an out-of-set value collapses to null.
    expect(profileInsert[1][5]).toBeNull();
    const ALLOWED = new Set(['male', 'female', 'intersex', 'undisclosed', null]);
    expect(ALLOWED.has(profileInsert[1][5])).toBe(true);
    expect(profileInsert[1]).not.toContain('XYZ-not-valid');
  });

  it('re-sends OTP and returns 201 for existing non-patient unverified user', async () => {
    // existing.rows → non-patient, not verified
    query.mockResolvedValueOnce({ rows: [{ id: 'other-id', role: 'doctor', is_email_verified: false }] });
    // upsert user_profiles
    query.mockResolvedValueOnce({ rows: [] });
    // update verification code
    query.mockResolvedValueOnce({ rows: [] });

    const res = await request(app)
      .post('/register')
      .send({ role: 'patient', email: 'doc@medime.dev', password: 'pass1234', firstName: 'John', lastName: 'Smith' });

    expect(res.status).toBe(201);
    expect(res.body.requiresEmailVerification).toBe(true);
  });
});

// ---------------------------------------------------------------------------
// POST /login
// ---------------------------------------------------------------------------

describe('POST /login', () => {
  const baseUser = {
    id: 'u1',
    email: 'user@example.com',
    password_hash: 'hash',
    role: 'patient',
    is_active: true,
    failed_login_attempts: 0,
    locked_until: null,
    is_email_verified: true,
    mfa_enabled: false,
    mfa_preference: null,
    first_name: 'Test',
    last_name: 'User',
  };

  it('returns 401 when user not found', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(app)
      .post('/login')
      .send({ email: 'nobody@example.com', password: 'pass' });
    expect(res.status).toBe(401);
    expect(res.body.error).toBe('Invalid credentials');
  });

  it('returns 423 when account is locked', async () => {
    const lockedUntil = new Date(Date.now() + 60000).toISOString();
    query.mockResolvedValueOnce({ rows: [{ ...baseUser, locked_until: lockedUntil }] });
    const res = await request(app)
      .post('/login')
      .send({ email: 'user@example.com', password: 'pass' });
    expect(res.status).toBe(423);
    expect(res.body.error).toMatch(/locked/i);
  });

  it('returns 403 when account is deactivated', async () => {
    query.mockResolvedValueOnce({ rows: [{ ...baseUser, is_active: false }] });
    const res = await request(app)
      .post('/login')
      .send({ email: 'user@example.com', password: 'pass' });
    expect(res.status).toBe(403);
    expect(res.body.error).toMatch(/deactivated/i);
  });

  it('returns 401 on invalid password and increments failed attempts', async () => {
    comparePassword.mockResolvedValueOnce(false);
    query.mockResolvedValueOnce({ rows: [{ ...baseUser }] });
    query.mockResolvedValueOnce({ rows: [] }); // update failed_login_attempts
    const res = await request(app)
      .post('/login')
      .send({ email: 'user@example.com', password: 'wrong' });
    expect(res.status).toBe(401);
    expect(res.body.error).toBe('Invalid credentials');
  });

  it('does not set locked_until when failed attempts < 5', async () => {
    comparePassword.mockResolvedValueOnce(false);
    query.mockResolvedValueOnce({ rows: [{ ...baseUser, failed_login_attempts: 3 }] });
    query.mockResolvedValueOnce({ rows: [] });
    await request(app).post('/login').send({ email: 'user@example.com', password: 'wrong' });
    const updateParams = query.mock.calls[1][1];
    expect(updateParams[0]).toBe(4); // attempts incremented to 4
    expect(updateParams[1]).toBeNull(); // locked_until not set
  });

  it('sets locked_until on 5th consecutive wrong password', async () => {
    comparePassword.mockResolvedValueOnce(false);
    query.mockResolvedValueOnce({ rows: [{ ...baseUser, failed_login_attempts: 4 }] });
    query.mockResolvedValueOnce({ rows: [] });
    const before = Date.now();
    const res = await request(app).post('/login').send({ email: 'user@example.com', password: 'wrong' });
    expect(res.status).toBe(401);
    const updateParams = query.mock.calls[1][1];
    expect(updateParams[0]).toBe(5); // attempts = 5
    expect(updateParams[1]).not.toBeNull(); // locked_until is set
    expect(new Date(updateParams[1]).getTime()).toBeGreaterThan(before); // future timestamp
  });

  it('returns 423 after account is locked by the 5th failure', async () => {
    const lockedUntil = new Date(Date.now() + 15 * 60 * 1000).toISOString();
    query.mockResolvedValueOnce({ rows: [{ ...baseUser, locked_until: lockedUntil }] });
    const res = await request(app)
      .post('/login')
      .send({ email: 'user@example.com', password: 'any' });
    expect(res.status).toBe(423);
    expect(res.body.error).toMatch(/locked/i);
  });

  it('returns 403 when email not verified', async () => {
    query.mockResolvedValueOnce({ rows: [{ ...baseUser, is_email_verified: false }] });
    query.mockResolvedValueOnce({ rows: [] }); // reset failed attempts
    const res = await request(app)
      .post('/login')
      .send({ email: 'user@example.com', password: 'pass' });
    expect(res.status).toBe(403);
    expect(res.body.error).toBe('email_not_verified');
  });

  it('returns 206 and mfaToken when MFA is enabled', async () => {
    query.mockResolvedValueOnce({ rows: [{ ...baseUser, is_email_verified: true, mfa_enabled: true, mfa_preference: 'totp' }] });
    query.mockResolvedValueOnce({ rows: [] }); // reset failed attempts
    const res = await request(app)
      .post('/login')
      .send({ email: 'user@example.com', password: 'pass' });
    expect(res.status).toBe(206);
    expect(res.body.requiresMfa).toBe(true);
    expect(res.body.mfaToken).toBe('mfa-token');
  });

  it('returns 200 with tokens on successful login', async () => {
    query.mockResolvedValueOnce({ rows: [{ ...baseUser }] });
    query.mockResolvedValueOnce({ rows: [] }); // reset failed attempts
    query.mockResolvedValueOnce({ rows: [] }); // update refresh_token_hash
    const res = await request(app)
      .post('/login')
      .send({ email: 'user@example.com', password: 'pass' });
    expect(res.status).toBe(200);
    expect(res.body.accessToken).toBe('access-token');
    expect(res.body.refreshToken).toBe('refresh-token');
    expect(res.body.user.email).toBe('user@example.com');
    // snake_case required — Flutter UserProfileDto.fromJson reads first_name/last_name
    expect(res.body.user.first_name).toBe('Test');
    expect(res.body.user.last_name).toBe('User');
    expect(res.body.user).not.toHaveProperty('firstName');
    expect(res.body.user).not.toHaveProperty('lastName');
  });

  // ------- patient-vs-web 403 block ----------------------------------------

  it('blocks patient login from admin.medime.dev via Origin header → 403', async () => {
    query.mockResolvedValueOnce({ rows: [{ ...baseUser, role: 'patient' }] });
    const res = await request(app)
      .post('/login')
      .set('Origin', 'https://admin.medime.dev')
      .send({ email: 'user@example.com', password: 'pass' });
    expect(res.status).toBe(403);
    expect(res.body.error).toMatch(/restricted to the MediMe mobile application/i);
  });

  it('blocks patient login from provider.medime.dev via Origin header → 403', async () => {
    query.mockResolvedValueOnce({ rows: [{ ...baseUser, role: 'patient' }] });
    const res = await request(app)
      .post('/login')
      .set('Origin', 'https://provider.medime.dev')
      .send({ email: 'user@example.com', password: 'pass' });
    expect(res.status).toBe(403);
    expect(res.body.error).toMatch(/restricted to the MediMe mobile application/i);
  });

  it('blocks patient login from medime.dev via Referer header → 403', async () => {
    query.mockResolvedValueOnce({ rows: [{ ...baseUser, role: 'patient' }] });
    const res = await request(app)
      .post('/login')
      .set('Referer', 'https://medime.dev/login')
      .send({ email: 'user@example.com', password: 'pass' });
    expect(res.status).toBe(403);
    expect(res.body.error).toMatch(/restricted to the MediMe mobile application/i);
  });

  it('does not block patient login with no Origin/Referer (mobile path) → 200', async () => {
    query.mockResolvedValueOnce({ rows: [{ ...baseUser, role: 'patient' }] });
    query.mockResolvedValueOnce({ rows: [] }); // reset failed attempts
    query.mockResolvedValueOnce({ rows: [] }); // update refresh_token_hash
    const res = await request(app)
      .post('/login')
      .send({ email: 'user@example.com', password: 'pass' });
    expect(res.status).toBe(200);
    expect(res.body.accessToken).toBe('access-token');
  });

  it('does not block doctor login from admin.medime.dev (non-patient) → 200', async () => {
    const doctorUser = { ...baseUser, role: 'doctor' };
    query.mockResolvedValueOnce({ rows: [doctorUser] });
    query.mockResolvedValueOnce({ rows: [] }); // reset failed attempts
    query.mockResolvedValueOnce({ rows: [] }); // update refresh_token_hash
    const res = await request(app)
      .post('/login')
      .set('Origin', 'https://admin.medime.dev')
      .send({ email: 'user@example.com', password: 'pass' });
    expect(res.status).toBe(200);
    expect(res.body.accessToken).toBe('access-token');
  });
});

// ---------------------------------------------------------------------------
// POST /verify-email
// ---------------------------------------------------------------------------

describe('POST /verify-email', () => {
  it('returns 400 when email or code is missing', async () => {
    const res = await request(app).post('/verify-email').send({ email: 'x@y.com' });
    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/Email and code required/i);
  });

  it('returns 400 when no user found for that email', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(app).post('/verify-email').send({ email: 'nobody@example.com', code: '123456' });
    expect(res.status).toBe(400);
    expect(res.body.error).toBe('Invalid code');
  });

  it('returns 400 when verification code is wrong', async () => {
    query.mockResolvedValueOnce({
      rows: [{
        id: 'u1',
        role: 'patient',
        is_active: true,
        email_verification_code: '999999',
        email_verification_expires_at: new Date(Date.now() + 60000).toISOString(),
        is_email_verified: false,
      }],
    });
    const res = await request(app).post('/verify-email').send({ email: 'u@example.com', code: '000000' });
    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/Invalid or expired/i);
  });

  it('returns 403 when account is deactivated — blocks re-auth via verify-email', async () => {
    query.mockResolvedValueOnce({
      rows: [{
        id: 'u1',
        role: 'patient',
        is_active: false,
        email_verification_code: '123456',
        email_verification_expires_at: new Date(Date.now() + 60000).toISOString(),
        is_email_verified: true,
      }],
    });
    const res = await request(app).post('/verify-email').send({ email: 'u@example.com', code: '123456' });
    expect(res.status).toBe(403);
    expect(res.body.error).toMatch(/deactivated/i);
  });

  it('returns 200 with tokens on valid code', async () => {
    query.mockResolvedValueOnce({
      rows: [{
        id: 'u1',
        role: 'patient',
        email_verification_code: '123456',
        email_verification_expires_at: new Date(Date.now() + 60000).toISOString(),
        is_email_verified: false,
      }],
    });
    query.mockResolvedValueOnce({ rows: [] }); // mark verified
    query.mockResolvedValueOnce({ rows: [] }); // update refresh token
    query.mockResolvedValueOnce({ rows: [{ first_name: 'Jane', last_name: 'Doe' }] }); // get profile
    const res = await request(app).post('/verify-email').send({ email: 'u@example.com', code: '123456' });
    expect(res.status).toBe(200);
    expect(res.body.accessToken).toBe('access-token');
    expect(res.body.refreshToken).toBe('refresh-token');
    // snake_case required — Flutter UserProfileDto.fromJson reads first_name/last_name
    expect(res.body.user.first_name).toBe('Jane');
    expect(res.body.user.last_name).toBe('Doe');
    expect(res.body.user.is_email_verified).toBe(true);
    expect(res.body.user.role).toBe('patient');
  });
});

// ---------------------------------------------------------------------------
// POST /refresh
// ---------------------------------------------------------------------------

describe('POST /refresh', () => {
  it('returns 400 when refreshToken is missing', async () => {
    const res = await request(app).post('/refresh').send({});
    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/Refresh token required/i);
  });

  it('returns 401 when jwt.verify throws (invalid token)', async () => {
    jwt.verify.mockImplementationOnce(() => { throw new Error('invalid'); });
    const res = await request(app).post('/refresh').send({ refreshToken: 'bad-token' });
    expect(res.status).toBe(401);
    expect(res.body.error).toMatch(/Invalid refresh token/i);
  });

  it('returns 401 when no matching live session row exists', async () => {
    jwt.verify.mockReturnValueOnce({ userId: 'u1' });
    query.mockResolvedValueOnce({ rows: [] }); // SELECT user_sessions JOIN users → none
    const res = await request(app).post('/refresh').send({ refreshToken: 'some-token' });
    expect(res.status).toBe(401);
  });

  it('returns 401 when account is deactivated — blocks deleted-account re-auth', async () => {
    jwt.verify.mockReturnValueOnce({ userId: 'u1' });
    query.mockResolvedValueOnce({ rows: [{ session_id: 's1', user_id: 'u1', role: 'patient', is_active: false }] });
    const res = await request(app).post('/refresh').send({ refreshToken: 'some-valid-token' });
    expect(res.status).toBe(401);
    expect(res.body.error).toMatch(/deactivated/i);
  });

  it('returns 200 with new tokens on valid refresh and rotates only that session row', async () => {
    jwt.verify.mockReturnValueOnce({ userId: 'u1' });
    query.mockResolvedValueOnce({ rows: [{ session_id: 's1', user_id: 'u1', role: 'patient', is_active: true }] }); // SELECT session
    query.mockResolvedValueOnce({ rows: [] }); // UPDATE user_sessions (rotate)
    const res = await request(app).post('/refresh').send({ refreshToken: 'some-valid-token' });
    expect(res.status).toBe(200);
    expect(res.body.accessToken).toBe('access-token');
    expect(res.body.refreshToken).toBe('refresh-token');
    const rotateCall = query.mock.calls.find(([sql]) => sql.includes('UPDATE user_sessions'));
    expect(rotateCall).toBeDefined();
    expect(rotateCall[0]).toMatch(/last_used_at = now\(\)/);
    // rotate by session id only; presented hash kept as graced predecessor
    expect(rotateCall[1]).toEqual(['hash:refresh-token', 'hash:some-valid-token', null, 's1']);
  });
});

// ---------------------------------------------------------------------------
// POST /logout
// ---------------------------------------------------------------------------

describe('POST /logout', () => {
  it('returns 200 and deletes ALL sessions when no refresh token in body (full logout)', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(app).post('/logout');
    expect(res.status).toBe(200);
    expect(res.body.message).toMatch(/Logged out/i);
    expect(query).toHaveBeenCalledWith(
      'DELETE FROM user_sessions WHERE user_id = $1',
      ['user-123']
    );
  });

  it('deletes only the calling session when a refresh token is supplied (single-device)', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(app).post('/logout').send({ refreshToken: 'device-A-token' });
    expect(res.status).toBe(200);
    const delCall = query.mock.calls.find(([sql]) => sql.includes('DELETE FROM user_sessions WHERE refresh_token_hash'));
    expect(delCall).toBeDefined();
    expect(delCall[1]).toEqual(['hash:device-A-token', 'user-123']);
  });
});

// ---------------------------------------------------------------------------
// Multi-session behaviour (no cross-device eviction)
// ---------------------------------------------------------------------------

describe('Multi-session auth (user_sessions)', () => {
  const baseUser = {
    id: 'u1', email: 'user@example.com', password_hash: 'hash', role: 'patient',
    is_active: true, failed_login_attempts: 0, locked_until: null,
    is_email_verified: true, mfa_enabled: false, mfa_preference: null,
    first_name: 'Test', last_name: 'User',
  };

  it('two sequential logins insert two session rows and BOTH refresh tokens still validate', async () => {
    const { generateRefreshToken, hashToken } = require('../../utils/jwt');

    // --- Login #1 (device A) ---
    generateRefreshToken.mockReturnValueOnce('refresh-A');
    query.mockResolvedValueOnce({ rows: [{ ...baseUser }] }); // SELECT user
    query.mockResolvedValueOnce({ rows: [] });                // reset failed attempts
    query.mockResolvedValueOnce({ rows: [] });                // createSession INSERT (device A)
    const loginA = await request(app).post('/login')
      .set('User-Agent', 'DeviceA').send({ email: 'user@example.com', password: 'pass' });
    expect(loginA.status).toBe(200);
    expect(loginA.body.refreshToken).toBe('refresh-A');

    // --- Login #2 (device B) — must NOT evict device A ---
    generateRefreshToken.mockReturnValueOnce('refresh-B');
    query.mockResolvedValueOnce({ rows: [{ ...baseUser }] }); // SELECT user
    query.mockResolvedValueOnce({ rows: [] });                // reset failed attempts
    query.mockResolvedValueOnce({ rows: [] });                // createSession INSERT (device B)
    const loginB = await request(app).post('/login')
      .set('User-Agent', 'DeviceB').send({ email: 'user@example.com', password: 'pass' });
    expect(loginB.status).toBe(200);
    expect(loginB.body.refreshToken).toBe('refresh-B');

    // Two distinct session INSERTs happened — no UPDATE of a shared users column.
    const sessionInserts = query.mock.calls.filter(([sql]) => sql.includes('INSERT INTO user_sessions'));
    expect(sessionInserts).toHaveLength(2);
    expect(query.mock.calls.some(([sql]) => sql.includes('UPDATE users SET refresh_token_hash'))).toBe(false);

    // Both refresh tokens validate independently (separate rows survive).
    jwt.verify.mockReturnValueOnce({ userId: 'u1' });
    query.mockResolvedValueOnce({ rows: [{ session_id: 'sA', user_id: 'u1', role: 'patient', is_active: true }] });
    query.mockResolvedValueOnce({ rows: [] });
    const refA = await request(app).post('/refresh').send({ refreshToken: 'refresh-A' });
    expect(refA.status).toBe(200);

    jwt.verify.mockReturnValueOnce({ userId: 'u1' });
    query.mockResolvedValueOnce({ rows: [{ session_id: 'sB', user_id: 'u1', role: 'patient', is_active: true }] });
    query.mockResolvedValueOnce({ rows: [] });
    const refB = await request(app).post('/refresh').send({ refreshToken: 'refresh-B' });
    expect(refB.status).toBe(200);

    generateRefreshToken.mockReturnValue('refresh-token'); // restore default
  });

  it('logout with a refresh token removes only the calling session (other session still refreshes)', async () => {
    // Device A logs out by sending its own refresh token.
    query.mockResolvedValueOnce({ rows: [] }); // DELETE that one session
    const out = await request(app).post('/logout').send({ refreshToken: 'refresh-A' });
    expect(out.status).toBe(200);
    const delCall = query.mock.calls.find(([sql]) => sql.includes('DELETE FROM user_sessions WHERE refresh_token_hash'));
    expect(delCall[1]).toEqual(['hash:refresh-A', 'user-123']);

    // Device B's session row is untouched → its refresh still works.
    jwt.verify.mockReturnValueOnce({ userId: 'u1' });
    query.mockResolvedValueOnce({ rows: [{ session_id: 'sB', user_id: 'u1', role: 'patient', is_active: true }] });
    query.mockResolvedValueOnce({ rows: [] });
    const refB = await request(app).post('/refresh').send({ refreshToken: 'refresh-B' });
    expect(refB.status).toBe(200);
  });

  it('refresh rotates the row so the OLD refresh token then fails', async () => {
    // Rotation: old token 'refresh-old' is exchanged; row now holds 'hash:refresh-token'.
    jwt.verify.mockReturnValueOnce({ userId: 'u1' });
    query.mockResolvedValueOnce({ rows: [{ session_id: 's1', user_id: 'u1', role: 'patient', is_active: true }] });
    query.mockResolvedValueOnce({ rows: [] }); // UPDATE rotate
    const rotated = await request(app).post('/refresh').send({ refreshToken: 'refresh-old' });
    expect(rotated.status).toBe(200);

    // Re-presenting the OLD token: no live row matches its hash → 401.
    jwt.verify.mockReturnValueOnce({ userId: 'u1' });
    query.mockResolvedValueOnce({ rows: [] }); // SELECT by old hash → none (rotated away)
    const reused = await request(app).post('/refresh').send({ refreshToken: 'refresh-old' });
    expect(reused.status).toBe(401);
    expect(reused.body.error).toMatch(/Invalid refresh token/i);
  });
});

// ---------------------------------------------------------------------------
// Per-device sessions + rotation grace window (BUG-APP-019)
// ---------------------------------------------------------------------------

describe('Per-device sessions and rotation grace (BUG-APP-019)', () => {
  const baseUser = {
    id: 'u1', email: 'user@example.com', password_hash: 'hash', role: 'patient',
    is_active: true, failed_login_attempts: 0, locked_until: null,
    is_email_verified: true, mfa_enabled: false, mfa_preference: null,
    first_name: 'Test', last_name: 'User',
  };
  const mfaUser = {
    id: 'u1', email: 'u@example.com', role: 'patient', mfa_secret_encrypted: 'enc:S',
    mfa_enabled: true, fcm_token: 'device-token-abc', first_name: 'A', last_name: 'B',
  };

  it('login with deviceId replaces that device\'s session row (DELETE + INSERT) and issues tokens', async () => {
    query.mockResolvedValueOnce({ rows: [{ ...baseUser }] }); // SELECT user
    query.mockResolvedValueOnce({ rows: [] });                // reset failed attempts
    query.mockResolvedValueOnce({ rows: [] });                // createSession DELETE (same device)
    query.mockResolvedValueOnce({ rows: [] });                // createSession INSERT
    const res = await request(app).post('/login')
      .send({ email: 'user@example.com', password: 'pass', deviceId: '  device-A  ' });
    expect(res.status).toBe(200);
    expect(res.body.accessToken).toBe('access-token');
    // old row for (user_id, device_id) removed first — deviceId trimmed
    const delCall = query.mock.calls.find(([sql]) =>
      sql.includes('DELETE FROM user_sessions WHERE user_id = $1 AND device_id = $2'));
    expect(delCall).toBeDefined();
    expect(delCall[1]).toEqual(['u1', 'device-A']);
    // fresh row carries device_id
    const insertCall = query.mock.calls.find(([sql]) => sql.includes('INSERT INTO user_sessions'));
    expect(insertCall).toBeDefined();
    expect(insertCall[0]).toMatch(/device_id/);
    expect(insertCall[1][4]).toBe('device-A');
  });

  it('login without deviceId keeps plain insert behaviour (no DELETE)', async () => {
    query.mockResolvedValueOnce({ rows: [{ ...baseUser }] }); // SELECT user
    query.mockResolvedValueOnce({ rows: [] });                // reset failed attempts
    query.mockResolvedValueOnce({ rows: [] });                // createSession INSERT
    const res = await request(app).post('/login')
      .send({ email: 'user@example.com', password: 'pass', deviceId: 12345 }); // non-string ignored
    expect(res.status).toBe(200);
    expect(query.mock.calls.some(([sql]) =>
      sql.includes('DELETE FROM user_sessions WHERE user_id = $1 AND device_id = $2'))).toBe(false);
    const insertCall = query.mock.calls.find(([sql]) => sql.includes('INSERT INTO user_sessions'));
    expect(insertCall[1][4]).toBeNull(); // device_id NULL
  });

  it('mfa/verify with deviceId matching a live session skips the approval gate and replaces the row', async () => {
    verifyMfaToken.mockReturnValueOnce({ userId: 'u1' });
    query.mockResolvedValueOnce({ rows: [{ ...mfaUser }] }); // SELECT user
    verifyTotp.mockReturnValueOnce(true);
    query.mockResolvedValueOnce({ rows: [{ 1: 1 }] });       // same-device live session → present
    query.mockResolvedValueOnce({ rows: [] });               // createSession DELETE (same device)
    query.mockResolvedValueOnce({ rows: [] });               // createSession INSERT
    query.mockResolvedValueOnce({ rows: [] });               // update last_login_at
    const res = await request(app).post('/mfa/verify')
      .send({ mfaToken: 'tok', totpCode: '123456', deviceId: 'device-A' });
    expect(res.status).toBe(200);
    expect(res.body.accessToken).toBe('access-token');
    expect(res.body).not.toHaveProperty('requiresApproval');
    // same-device re-auth never creates an approval request
    expect(query.mock.calls.some(([sql]) => sql.includes('INSERT INTO login_approvals'))).toBe(false);
    // stale row for this device replaced (DELETE + INSERT)
    const delCall = query.mock.calls.find(([sql]) =>
      sql.includes('DELETE FROM user_sessions WHERE user_id = $1 AND device_id = $2'));
    expect(delCall).toBeDefined();
    expect(delCall[1]).toEqual(['u1', 'device-A']);
    const insertCall = query.mock.calls.find(([sql]) => sql.includes('INSERT INTO user_sessions'));
    expect(insertCall[1][4]).toBe('device-A');
  });

  it('mfa/verify with deviceId and only OTHER-device live sessions still fires the approval gate', async () => {
    verifyMfaToken.mockReturnValueOnce({ userId: 'u1' });
    query.mockResolvedValueOnce({ rows: [{ ...mfaUser }] }); // SELECT user
    verifyTotp.mockReturnValueOnce(true);
    query.mockResolvedValueOnce({ rows: [] });               // same-device live session → none
    query.mockResolvedValueOnce({ rows: [{ fcm_token: 'other-device-token' }] }); // OTHER-device live session
    query.mockResolvedValueOnce({ rows: [{ id: 'approval-9', created_at: new Date().toISOString() }] }); // INSERT login_approvals
    const res = await request(app).post('/mfa/verify')
      .send({ mfaToken: 'tok', totpCode: '123456', deviceId: 'device-A' });
    expect(res.status).toBe(200);
    expect(res.body.requiresApproval).toBe(true);
    expect(res.body.approvalId).toBe('approval-9');
    expect(res.body).not.toHaveProperty('accessToken');
    // the liveSession existence query excludes the caller's own device_id
    // and legacy NULL-device sessions
    const liveCall = query.mock.calls.find(([sql]) =>
      sql.includes('FROM user_sessions') && sql.includes('IS DISTINCT FROM'));
    expect(liveCall).toBeDefined();
    expect(liveCall[0]).toMatch(/device_id IS NOT NULL/);
    expect(liveCall[1]).toEqual(['u1', 'device-A']);
  });

  it('mfa/verify without deviceId skips the approval gate when only legacy NULL-device sessions exist', async () => {
    verifyMfaToken.mockReturnValueOnce({ userId: 'u1' });
    query.mockResolvedValueOnce({ rows: [{ ...mfaUser }] }); // SELECT user
    verifyTotp.mockReturnValueOnce(true);
    query.mockResolvedValueOnce({ rows: [] });               // liveSession lookup → none (NULL-device rows excluded)
    query.mockResolvedValueOnce({ rows: [] });               // createSession INSERT
    query.mockResolvedValueOnce({ rows: [] });               // update last_login_at
    const res = await request(app).post('/mfa/verify')
      .send({ mfaToken: 'tok', totpCode: '123456' });
    expect(res.status).toBe(200);
    expect(res.body.accessToken).toBe('access-token');
    expect(res.body).not.toHaveProperty('requiresApproval');
    expect(query.mock.calls.some(([sql]) => sql.includes('INSERT INTO login_approvals'))).toBe(false);
    // legacy NULL-device sessions are exempt from the gate
    const liveCall = query.mock.calls.find(([sql]) =>
      sql.includes('fcm_token FROM user_sessions'));
    expect(liveCall).toBeDefined();
    expect(liveCall[0]).toMatch(/device_id IS NOT NULL/);
    expect(liveCall[1]).toEqual(['u1']);
  });

  it('refresh with the previous hash inside the 60s grace window returns 200 with a new token pair', async () => {
    jwt.verify.mockReturnValueOnce({ userId: 'u1' });
    query.mockResolvedValueOnce({ rows: [] }); // current-hash lookup → none (already rotated)
    query.mockResolvedValueOnce({ rows: [{ session_id: 's1', user_id: 'u1', role: 'patient', is_active: true }] }); // grace lookup
    query.mockResolvedValueOnce({ rows: [] }); // UPDATE re-rotate
    const res = await request(app).post('/refresh').send({ refreshToken: 'stale-token' });
    expect(res.status).toBe(200);
    expect(res.body.accessToken).toBe('access-token');
    expect(res.body.refreshToken).toBe('refresh-token');
    // grace lookup is bounded by prev_rotated_at and session expiry
    const graceCall = query.mock.calls.find(([sql]) => sql.includes('prev_refresh_token_hash = $1'));
    expect(graceCall).toBeDefined();
    expect(graceCall[0]).toMatch(/INTERVAL '60 seconds'/);
    expect(graceCall[0]).toMatch(/expires_at > now\(\)/);
    // re-rotation keeps the presented hash as the single graced predecessor
    const rotateCall = query.mock.calls.find(([sql]) => sql.includes('UPDATE user_sessions'));
    expect(rotateCall[1]).toEqual(['hash:refresh-token', 'hash:stale-token', null, 's1']);
  });

  it('refresh with the previous hash outside the grace window returns 401', async () => {
    jwt.verify.mockReturnValueOnce({ userId: 'u1' });
    query.mockResolvedValueOnce({ rows: [] }); // current-hash lookup → none
    query.mockResolvedValueOnce({ rows: [] }); // grace lookup → none (prev_rotated_at too old)
    const res = await request(app).post('/refresh').send({ refreshToken: 'long-stale-token' });
    expect(res.status).toBe(401);
    expect(res.body.error).toMatch(/Invalid refresh token/i);
    expect(query.mock.calls.some(([sql]) => sql.includes('UPDATE user_sessions'))).toBe(false);
  });

  it('refresh with deviceId backfills a NULL device_id on the matched row', async () => {
    jwt.verify.mockReturnValueOnce({ userId: 'u1' });
    query.mockResolvedValueOnce({ rows: [{ session_id: 's1', user_id: 'u1', role: 'patient', is_active: true }] }); // current-hash match
    query.mockResolvedValueOnce({ rows: [] }); // UPDATE rotate
    const res = await request(app).post('/refresh')
      .send({ refreshToken: 'some-valid-token', deviceId: 'device-A' });
    expect(res.status).toBe(200);
    const rotateCall = query.mock.calls.find(([sql]) => sql.includes('UPDATE user_sessions'));
    expect(rotateCall[0]).toMatch(/device_id = COALESCE\(device_id, \$3\)/);
    expect(rotateCall[1]).toEqual(['hash:refresh-token', 'hash:some-valid-token', 'device-A', 's1']);
  });
});

// ---------------------------------------------------------------------------
// POST /forgot-password
// ---------------------------------------------------------------------------

describe('POST /forgot-password', () => {
  it('returns 400 when email is missing', async () => {
    const res = await request(app).post('/forgot-password').send({});
    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/Email required/i);
  });

  it('returns 200 even when no user found (privacy)', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(app).post('/forgot-password').send({ email: 'nobody@example.com' });
    expect(res.status).toBe(200);
    expect(res.body.message).toMatch(/If an account/i);
  });

  it('returns 200 and sends reset email when user exists', async () => {
    query.mockResolvedValueOnce({ rows: [{ id: 'u1', email: 'user@example.com' }] });
    query.mockResolvedValueOnce({ rows: [] }); // delete old tokens
    query.mockResolvedValueOnce({ rows: [] }); // insert new token
    const res = await request(app).post('/forgot-password').send({ email: 'user@example.com' });
    expect(res.status).toBe(200);
    expect(res.body.message).toMatch(/If an account/i);
  });

  it('deletes all previous tokens for the user before issuing a new one', async () => {
    query.mockResolvedValueOnce({ rows: [{ id: 'u1', email: 'user@example.com' }] });
    query.mockResolvedValueOnce({ rows: [] }); // delete old tokens
    query.mockResolvedValueOnce({ rows: [] }); // insert new token
    await request(app).post('/forgot-password').send({ email: 'user@example.com' });
    expect(query).toHaveBeenCalledWith(
      expect.stringContaining('DELETE FROM password_reset_tokens WHERE user_id'),
      ['u1']
    );
  });

  it('inserts new token with expires_at ~1 hour in the future', async () => {
    const before = Date.now();
    query.mockResolvedValueOnce({ rows: [{ id: 'u1', email: 'user@example.com' }] });
    query.mockResolvedValueOnce({ rows: [] }); // delete old tokens
    query.mockResolvedValueOnce({ rows: [] }); // insert new token
    await request(app).post('/forgot-password').send({ email: 'user@example.com' });
    const insertCall = query.mock.calls.find(([sql]) =>
      sql.includes('INSERT INTO password_reset_tokens')
    );
    expect(insertCall).toBeDefined();
    const expiresAt = insertCall[1][2]; // third param: expires_at
    const diff = new Date(expiresAt).getTime() - before;
    expect(diff).toBeGreaterThanOrEqual(59 * 60 * 1000); // at least 59 min
    expect(diff).toBeLessThanOrEqual(61 * 60 * 1000);    // at most 61 min
  });
});

// ---------------------------------------------------------------------------
// POST /reset-password
// ---------------------------------------------------------------------------

describe('POST /reset-password', () => {
  it('returns 400 when token or newPassword is missing', async () => {
    const res = await request(app).post('/reset-password').send({ token: 'abc' });
    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/Token and new password/i);
  });

  it('returns 400 when password is too short', async () => {
    const res = await request(app).post('/reset-password').send({ token: 'abc', newPassword: 'short' });
    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/8 characters/i);
  });

  it('returns 400 when token is invalid or expired', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(app).post('/reset-password').send({ token: 'bad-token', newPassword: 'newpass123' });
    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/invalid or has expired/i);
  });

  it('rejects a used token (used_at IS NULL enforced by DB query)', async () => {
    // DB returns empty because used_at IS NOT NULL — same 400 path
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(app)
      .post('/reset-password')
      .send({ token: 'already-used-token', newPassword: 'newpass123' });
    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/invalid or has expired/i);
    // Verify the lookup SQL checks used_at IS NULL and expires_at > NOW()
    const lookupCall = query.mock.calls.find(([sql]) =>
      sql.includes('password_reset_tokens')
    );
    expect(lookupCall[0]).toMatch(/used_at IS NULL/);
    expect(lookupCall[0]).toMatch(/expires_at > NOW\(\)/);
  });

  it('returns 200 on valid token and updates password', async () => {
    query.mockResolvedValueOnce({ rows: [{ id: 'tok1', user_id: 'u1' }] });
    query.mockResolvedValueOnce({ rows: [] }); // update password_hash
    query.mockResolvedValueOnce({ rows: [] }); // mark token used
    const res = await request(app)
      .post('/reset-password')
      .send({ token: 'valid-token', newPassword: 'newpass123' });
    expect(res.status).toBe(200);
    expect(res.body.message).toMatch(/Password reset successfully/i);
  });

  it('marks token as used after successful reset', async () => {
    query.mockResolvedValueOnce({ rows: [{ id: 'tok1', user_id: 'u1' }] });
    query.mockResolvedValueOnce({ rows: [] }); // update password_hash
    query.mockResolvedValueOnce({ rows: [] }); // mark token used
    await request(app)
      .post('/reset-password')
      .send({ token: 'valid-token', newPassword: 'newpass123' });
    expect(query).toHaveBeenCalledWith(
      expect.stringContaining('used_at = NOW()'),
      ['tok1']
    );
  });

  it('cannot reuse a token after the first successful reset (used_at enforced)', async () => {
    // First reset succeeds
    query.mockResolvedValueOnce({ rows: [{ id: 'tok1', user_id: 'u1' }] });
    query.mockResolvedValueOnce({ rows: [] });
    query.mockResolvedValueOnce({ rows: [] });
    const first = await request(app)
      .post('/reset-password')
      .send({ token: 'one-time-token', newPassword: 'firstpass123' });
    expect(first.status).toBe(200);

    // Second attempt with same token: DB returns empty (used_at IS NOT NULL)
    query.mockResolvedValueOnce({ rows: [] });
    const second = await request(app)
      .post('/reset-password')
      .send({ token: 'one-time-token', newPassword: 'secondpass123' });
    expect(second.status).toBe(400);
    expect(second.body.error).toMatch(/invalid or has expired/i);
  });
});

// ---------------------------------------------------------------------------
// POST /send-verification
// ---------------------------------------------------------------------------

describe('POST /send-verification', () => {
  it('returns 400 when email is missing', async () => {
    const res = await request(app).post('/send-verification').send({});
    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/Email required/i);
  });

  it('returns 200 privacy message when no user exists', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(app).post('/send-verification').send({ email: 'nobody@example.com' });
    expect(res.status).toBe(200);
    expect(res.body.message).toMatch(/If the account exists/i);
  });

  it('returns 200 when email already verified', async () => {
    query.mockResolvedValueOnce({ rows: [{ id: 'u1', is_email_verified: true }] });
    const res = await request(app).post('/send-verification').send({ email: 'verified@example.com' });
    expect(res.status).toBe(200);
    expect(res.body.message).toMatch(/already verified/i);
  });

  it('sends code and returns 200 for unverified user', async () => {
    query.mockResolvedValueOnce({ rows: [{ id: 'u1', is_email_verified: false }] });
    query.mockResolvedValueOnce({ rows: [] }); // update code
    const res = await request(app).post('/send-verification').send({ email: 'unverified@example.com' });
    expect(res.status).toBe(200);
    expect(res.body.message).toMatch(/If the account exists/i);
  });
});

// ---------------------------------------------------------------------------
// POST /mfa/setup
// ---------------------------------------------------------------------------

describe('POST /mfa/setup', () => {
  it('returns 200 with qrCodeDataUrl and manualEntryKey', async () => {
    query.mockResolvedValueOnce({ rows: [] }); // update mfa_secret_encrypted
    const res = await request(app).post('/mfa/setup');
    expect(res.status).toBe(200);
    expect(res.body.qrCodeDataUrl).toContain('data:image');
    expect(res.body.manualEntryKey).toBe('TOTPSECRET123');
  });
});

// ---------------------------------------------------------------------------
// POST /mfa/enable
// ---------------------------------------------------------------------------

describe('POST /mfa/enable', () => {
  it('returns 400 when totpCode is missing', async () => {
    const res = await request(app).post('/mfa/enable').send({});
    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/TOTP code required/i);
  });

  it('returns 400 when no mfa_secret_encrypted stored', async () => {
    query.mockResolvedValueOnce({ rows: [{ mfa_secret_encrypted: null }] });
    const res = await request(app).post('/mfa/enable').send({ totpCode: '123456' });
    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/setup first/i);
  });

  it('returns 400 when TOTP code is invalid', async () => {
    query.mockResolvedValueOnce({ rows: [{ mfa_secret_encrypted: 'enc:SECRET' }] });
    verifyTotp.mockReturnValueOnce(false);
    const res = await request(app).post('/mfa/enable').send({ totpCode: '000000' });
    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/Invalid TOTP/i);
  });

  it('returns 200 when TOTP is valid and enables MFA', async () => {
    query.mockResolvedValueOnce({ rows: [{ mfa_secret_encrypted: 'enc:SECRET' }] });
    verifyTotp.mockReturnValueOnce(true);
    query.mockResolvedValueOnce({ rows: [] }); // enable mfa
    const res = await request(app).post('/mfa/enable').send({ totpCode: '123456' });
    expect(res.status).toBe(200);
    expect(res.body.message).toMatch(/MFA enabled/i);
  });
});

// ---------------------------------------------------------------------------
// POST /mfa/verify
// ---------------------------------------------------------------------------

describe('POST /mfa/verify', () => {
  it('returns 400 when mfaToken or totpCode is missing', async () => {
    const res = await request(app).post('/mfa/verify').send({ mfaToken: 'tok' });
    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/mfaToken and totpCode required/i);
  });

  it('returns 401 when mfaToken is invalid', async () => {
    verifyMfaToken.mockImplementationOnce(() => { throw new Error('invalid'); });
    const res = await request(app).post('/mfa/verify').send({ mfaToken: 'bad', totpCode: '123456' });
    expect(res.status).toBe(401);
    expect(res.body.error).toMatch(/Invalid or expired MFA token/i);
  });

  it('returns 401 when TOTP code is wrong', async () => {
    verifyMfaToken.mockReturnValueOnce({ userId: 'u1' });
    query.mockResolvedValueOnce({
      rows: [{ id: 'u1', email: 'u@example.com', role: 'patient', mfa_secret_encrypted: 'enc:S', mfa_enabled: true, first_name: 'A', last_name: 'B' }],
    });
    verifyTotp.mockReturnValueOnce(false);
    const res = await request(app).post('/mfa/verify').send({ mfaToken: 'tok', totpCode: '000000' });
    expect(res.status).toBe(401);
    expect(res.body.error).toMatch(/Invalid TOTP/i);
  });

  it('returns 200 with tokens on valid MFA verification', async () => {
    verifyMfaToken.mockReturnValueOnce({ userId: 'u1' });
    query.mockResolvedValueOnce({
      rows: [{ id: 'u1', email: 'u@example.com', role: 'patient', mfa_secret_encrypted: 'enc:S', mfa_enabled: true, first_name: 'A', last_name: 'B' }],
    });
    verifyTotp.mockReturnValueOnce(true);
    query.mockResolvedValueOnce({ rows: [] }); // update refresh token hash
    const res = await request(app).post('/mfa/verify').send({ mfaToken: 'tok', totpCode: '123456' });
    expect(res.status).toBe(200);
    expect(res.body.accessToken).toBe('access-token');
    expect(res.body.refreshToken).toBe('refresh-token');
    // user object must use snake_case keys so Flutter UserProfileDto.fromJson parses correctly
    expect(res.body.user.first_name).toBe('A');
    expect(res.body.user.last_name).toBe('B');
    expect(res.body.user.is_email_verified).toBe(true);
    expect(res.body.user.role).toBe('patient');
    expect(res.body.user.email).toBe('u@example.com');
  });

  it('returns 400 when MFA not enabled or secret missing', async () => {
    verifyMfaToken.mockReturnValueOnce({ userId: 'u1' });
    query.mockResolvedValueOnce({
      rows: [{ id: 'u1', email: 'u@example.com', role: 'patient', mfa_secret_encrypted: null, mfa_enabled: true, first_name: 'A', last_name: 'B' }],
    });
    const res = await request(app).post('/mfa/verify').send({ mfaToken: 'tok', totpCode: '123456' });
    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/MFA not enabled/i);
  });

  it('returns 401 when user not found after mfa token decode', async () => {
    verifyMfaToken.mockReturnValueOnce({ userId: 'u-missing' });
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(app).post('/mfa/verify').send({ mfaToken: 'tok', totpCode: '123456' });
    expect(res.status).toBe(401);
    expect(res.body.error).toMatch(/User not found/i);
  });

  it('skips device approval and issues tokens when user has no live session', async () => {
    verifyMfaToken.mockReturnValueOnce({ userId: 'u1' });
    query.mockResolvedValueOnce({
      rows: [{ id: 'u1', email: 'u@example.com', role: 'patient', mfa_secret_encrypted: 'enc:S', mfa_enabled: true, fcm_token: null, first_name: 'A', last_name: 'B' }],
    });
    verifyTotp.mockReturnValueOnce(true);
    query.mockResolvedValueOnce({ rows: [] }); // SELECT live session → none
    query.mockResolvedValueOnce({ rows: [] }); // createSession INSERT
    query.mockResolvedValueOnce({ rows: [] }); // update last_login_at
    const res = await request(app).post('/mfa/verify').send({ mfaToken: 'tok', totpCode: '123456' });
    expect(res.status).toBe(200);
    expect(res.body.accessToken).toBe('access-token');
    expect(res.body).not.toHaveProperty('requiresApproval');
    // a per-device session row was inserted (not the legacy users column)
    const sessionInsert = query.mock.calls.find(([sql]) => sql.includes('INSERT INTO user_sessions'));
    expect(sessionInsert).toBeDefined();
  });

  it('requires device approval when user has at least one live session', async () => {
    verifyMfaToken.mockReturnValueOnce({ userId: 'u1' });
    query.mockResolvedValueOnce({
      rows: [{ id: 'u1', email: 'u@example.com', role: 'patient', mfa_secret_encrypted: 'enc:S', mfa_enabled: true, fcm_token: 'device-token-abc', first_name: 'A', last_name: 'B' }],
    });
    verifyTotp.mockReturnValueOnce(true);
    query.mockResolvedValueOnce({ rows: [{ fcm_token: 'device-token-abc' }] }); // SELECT live session → present
    query.mockResolvedValueOnce({ rows: [{ id: 'approval-1', created_at: new Date().toISOString() }] }); // INSERT login_approvals
    const res = await request(app).post('/mfa/verify').send({ mfaToken: 'tok', totpCode: '123456' });
    expect(res.status).toBe(200);
    expect(res.body.requiresApproval).toBe(true);
    expect(res.body.approvalId).toBe('approval-1');
    expect(res.body).not.toHaveProperty('accessToken');
    // gate fired off a live-session lookup
    const liveCall = query.mock.calls.find(([sql]) => sql.includes('FROM user_sessions') && sql.includes('expires_at > now()'));
    expect(liveCall).toBeDefined();
    // pending approval row inserted with 2-minute TTL
    const insertCall = query.mock.calls.find(([sql]) => sql.includes('INSERT INTO login_approvals'));
    expect(insertCall).toBeDefined();
    expect(insertCall[0]).toMatch(/'pending'/);
    expect(insertCall[0]).toMatch(/INTERVAL '2 minutes'/);
  });
});

// ---------------------------------------------------------------------------
// Login-approval device gate: approve / deny / poll
// ---------------------------------------------------------------------------

describe('POST /login-approval/:id/approve', () => {
  it('returns 200 when a pending, owned, unexpired row is approved', async () => {
    query.mockResolvedValueOnce({ rows: [{ id: 'approval-1' }] }); // UPDATE ... RETURNING
    const res = await request(app).post('/login-approval/approval-1/approve');
    expect(res.status).toBe(200);
    expect(res.body.ok).toBe(true);
    const updateCall = query.mock.calls[0];
    expect(updateCall[0]).toMatch(/SET status = 'approved'/);
    expect(updateCall[0]).toMatch(/status = 'pending'/);
    expect(updateCall[0]).toMatch(/expires_at > NOW\(\)/);
    expect(updateCall[1]).toEqual(['approval-1', 'user-123']); // ownership-bound
  });

  it('returns 400 when the row is missing, expired, or not owned by the caller', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(app).post('/login-approval/approval-x/approve');
    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/invalid, expired, or already handled/i);
  });
});

describe('POST /login-approval/:id/deny', () => {
  it('returns 200 when a pending, owned, unexpired row is denied', async () => {
    query.mockResolvedValueOnce({ rows: [{ id: 'approval-1' }] });
    const res = await request(app).post('/login-approval/approval-1/deny');
    expect(res.status).toBe(200);
    expect(res.body.ok).toBe(true);
    const updateCall = query.mock.calls[0];
    expect(updateCall[0]).toMatch(/SET status = 'denied'/);
    expect(updateCall[1]).toEqual(['approval-1', 'user-123']);
  });

  it('returns 400 when the row is missing, expired, or not owned by the caller', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(app).post('/login-approval/approval-x/deny');
    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/invalid, expired, or already handled/i);
  });
});

describe('GET /login-approval/:id', () => {
  const future = () => new Date(Date.now() + 60000).toISOString();
  const past = () => new Date(Date.now() - 60000).toISOString();

  it('returns 404 when the approval row does not exist', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(app).get('/login-approval/missing');
    expect(res.status).toBe(404);
  });

  it('returns status pending when still pending and not expired', async () => {
    query.mockResolvedValueOnce({ rows: [{ id: 'a1', user_id: 'u1', status: 'pending', expires_at: future() }] });
    const res = await request(app).get('/login-approval/a1');
    expect(res.status).toBe(200);
    expect(res.body.status).toBe('pending');
  });

  it('marks pending->expired and returns expired when past TTL', async () => {
    query.mockResolvedValueOnce({ rows: [{ id: 'a1', user_id: 'u1', status: 'pending', expires_at: past() }] });
    query.mockResolvedValueOnce({ rows: [] }); // UPDATE -> expired
    const res = await request(app).get('/login-approval/a1');
    expect(res.status).toBe(200);
    expect(res.body.status).toBe('expired');
    const updateCall = query.mock.calls.find(([sql]) => sql.includes("status = 'expired'"));
    expect(updateCall).toBeDefined();
  });

  it('returns denied when the row was denied', async () => {
    query.mockResolvedValueOnce({ rows: [{ id: 'a1', user_id: 'u1', status: 'denied', expires_at: future() }] });
    const res = await request(app).get('/login-approval/a1');
    expect(res.status).toBe(200);
    expect(res.body.status).toBe('denied');
  });

  it('issues tokens once and consumes the row when approved', async () => {
    query.mockResolvedValueOnce({ rows: [{ id: 'a1', user_id: 'u1', status: 'approved', expires_at: future() }] }); // SELECT approval
    query.mockResolvedValueOnce({ rows: [{ id: 'u1', email: 'u@example.com', role: 'patient', first_name: 'A', last_name: 'B' }] }); // SELECT user
    query.mockResolvedValueOnce({ rows: [] }); // UPDATE refresh hash
    query.mockResolvedValueOnce({ rows: [] }); // UPDATE last_login
    query.mockResolvedValueOnce({ rows: [] }); // DELETE approval (consume)
    const res = await request(app).get('/login-approval/a1');
    expect(res.status).toBe(200);
    expect(res.body.status).toBe('approved');
    expect(res.body.accessToken).toBe('access-token');
    expect(res.body.refreshToken).toBe('refresh-token');
    expect(res.body.user.first_name).toBe('A');
    // single-use: row deleted after issuing tokens
    const deleteCall = query.mock.calls.find(([sql]) => sql.includes('DELETE FROM login_approvals'));
    expect(deleteCall).toBeDefined();
    expect(deleteCall[1]).toEqual(['a1']);
  });
});

// ---------------------------------------------------------------------------
// DELETE /mfa
// ---------------------------------------------------------------------------

describe('DELETE /mfa', () => {
  it('returns 200 and disables MFA', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(app).delete('/mfa');
    expect(res.status).toBe(200);
    expect(res.body.message).toMatch(/MFA disabled/i);
    expect(query).toHaveBeenCalledWith(
      expect.stringContaining('mfa_enabled = FALSE'),
      ['user-123']
    );
  });
});

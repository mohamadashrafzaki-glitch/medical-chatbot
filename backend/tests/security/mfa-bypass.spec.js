// MFA security spec — bypass scenarios and TOTP replay-attack prevention.
//
// Section A: unit tests against mfa.js (no live server, no DB).
// Section B: verifyMfaToken bypass scenarios (pure JWT, no DB).
// Section C: route-level integration tests via mock Express app.

// Override AES key before mfa.js loads — setup.js sets a 32-char value which
// fails the 64-char validation inside _key(). A 64-char all-'a' hex string is valid.
process.env.AES_ENCRYPTION_KEY = 'aa'.repeat(32);

const speakeasy = require('speakeasy');
const jwt = require('jsonwebtoken');

const { encryptSecret, verifyTotp } = require('../../utils/mfa');
const { generateMfaToken, verifyMfaToken, generateAccessToken } = require('../../utils/jwt');

// ── Section A: TOTP utility ──────────────────────────────────────────────────

describe('verifyTotp — TOTP code verification', () => {
  test('valid current-window code → true', async () => {
    const secret = speakeasy.generateSecret({ length: 20 });
    const enc = encryptSecret(secret.base32);
    const code = speakeasy.totp({ secret: secret.base32, encoding: 'base32' });
    expect(await verifyTotp(enc, code)).toBe(true);
  });

  test('wrong code → false', async () => {
    const secret = speakeasy.generateSecret({ length: 20 });
    const enc = encryptSecret(secret.base32);
    expect(await verifyTotp(enc, '000000')).toBe(false);
  });

  test('replay attack — same code used twice → second call returns false', async () => {
    const secret = speakeasy.generateSecret({ length: 20 });
    const enc = encryptSecret(secret.base32);
    const code = speakeasy.totp({ secret: secret.base32, encoding: 'base32' });

    expect(await verifyTotp(enc, code)).toBe(true);  // legitimate first use
    expect(await verifyTotp(enc, code)).toBe(false); // replay must be rejected
  });

  test('replay is per-secret — different secret shares no replay cache', async () => {
    const s1 = speakeasy.generateSecret({ length: 20 });
    const s2 = speakeasy.generateSecret({ length: 20 });
    const enc1 = encryptSecret(s1.base32);
    const enc2 = encryptSecret(s2.base32);

    const code1 = speakeasy.totp({ secret: s1.base32, encoding: 'base32' });
    const code2 = speakeasy.totp({ secret: s2.base32, encoding: 'base32' });

    // First use on s1 succeeds
    expect(await verifyTotp(enc1, code1)).toBe(true);
    // Replay on s1 is blocked
    expect(await verifyTotp(enc1, code1)).toBe(false);

    // s2's valid code is unaffected by s1's replay cache
    expect(await verifyTotp(enc2, code2)).toBe(true);
  });
});

// ── Section B: MFA token bypass ──────────────────────────────────────────────

describe('verifyMfaToken — MFA token bypass prevention', () => {
  const JWT_SECRET = process.env.JWT_SECRET;

  test('valid mfaToken → returns decoded payload with userId', () => {
    const token = generateMfaToken('user-42');
    const decoded = verifyMfaToken(token);
    expect(decoded.userId).toBe('user-42');
    expect(decoded.type).toBe('mfa_pending');
  });

  test('tampered signature → throws', () => {
    const token = generateMfaToken('user-42');
    const parts = token.split('.');
    const last = parts[2];
    parts[2] = (last[last.length - 1] === 'A' ? last.slice(0, -1) + 'B' : last.slice(0, -1) + 'A');
    expect(() => verifyMfaToken(parts.join('.'))).toThrow();
  });

  test('signed with wrong secret → throws', () => {
    const evil = jwt.sign({ userId: 'evil', type: 'mfa_pending' }, 'wrong-secret', { expiresIn: '5m' });
    expect(() => verifyMfaToken(evil)).toThrow();
  });

  test('expired mfaToken → throws', () => {
    const expired = jwt.sign(
      { userId: 'user-1', type: 'mfa_pending', iat: 1, exp: 2 },
      JWT_SECRET,
    );
    expect(() => verifyMfaToken(expired)).toThrow();
  });

  test('wrong type field (not mfa_pending) → throws', () => {
    const wrongType = jwt.sign({ userId: 'user-1', type: 'access' }, JWT_SECRET, { expiresIn: '5m' });
    expect(() => verifyMfaToken(wrongType)).toThrow(/Invalid token type/);
  });

  test('regular access token used as mfaToken → throws (no type field)', () => {
    const access = generateAccessToken('user-1', 'patient');
    expect(() => verifyMfaToken(access)).toThrow(/Invalid token type/);
  });
});

// ── Section C: route-level integration ───────────────────────────────────────

jest.mock('../../config/database', () => ({ query: jest.fn() }));
jest.mock('../../middleware/rateLimiter', () => ({
  authRateLimiter: (_req, _res, next) => next(),
  globalRateLimiter: (_req, _res, next) => next(),
}));
jest.mock('../../middleware/validation', () => ({
  validate: () => (_req, _res, next) => next(),
  schemas: {},
}));
jest.mock('../../middleware/audit', () => ({ auditLog: () => (_req, _res, next) => next() }));
jest.mock('../../utils/mailer', () => ({ sendMail: jest.fn().mockResolvedValue(undefined) }));
jest.mock('../../utils/fcm', () => ({ sendPushToUser: jest.fn().mockResolvedValue(undefined) }));

const request = require('supertest');
const express = require('express');
const { query } = require('../../config/database');

function buildApp() {
  const app = express();
  app.use(express.json());
  app.use('/', require('../../routes/auth.routes'));
  app.use((err, _req, res, _next) =>
    res.status(err.status || 500).json({ error: err.message || 'Internal error' })
  );
  return app;
}

describe('POST /mfa/verify — route-level bypass scenarios', () => {
  let app;
  // A fresh TOTP secret for route-level tests
  const routeSecret = speakeasy.generateSecret({ length: 20 });
  const encryptedRouteSecret = encryptSecret(routeSecret.base32);

  function validUser() {
    return {
      id: 'user-route-1',
      email: 'mfa@test.com',
      role: 'doctor',
      mfa_enabled: true,
      mfa_secret_encrypted: encryptedRouteSecret,
      first_name: 'Test',
      last_name: 'User',
    };
  }

  beforeEach(() => {
    jest.clearAllMocks();
    app = buildApp();
    query.mockResolvedValue({ rows: [] });
  });

  test('missing mfaToken → 400', async () => {
    const r = await request(app).post('/mfa/verify').send({ totpCode: '123456' });
    expect(r.status).toBe(400);
  });

  test('missing totpCode → 400', async () => {
    const r = await request(app).post('/mfa/verify').send({ mfaToken: 'anything' });
    expect(r.status).toBe(400);
  });

  test('tampered mfaToken → 401', async () => {
    const token = generateMfaToken('user-route-1');
    const parts = token.split('.');
    const sig = parts[2];
    parts[2] = (sig[sig.length - 1] === 'A' ? sig.slice(0, -1) + 'B' : sig.slice(0, -1) + 'A');
    const tampered = parts.join('.');
    const r = await request(app).post('/mfa/verify').send({ mfaToken: tampered, totpCode: '123456' });
    expect(r.status).toBe(401);
  });

  test('expired mfaToken → 401', async () => {
    const expired = jwt.sign(
      { userId: 'user-route-1', type: 'mfa_pending', iat: 1, exp: 2 },
      process.env.JWT_SECRET,
    );
    const r = await request(app).post('/mfa/verify').send({ mfaToken: expired, totpCode: '123456' });
    expect(r.status).toBe(401);
  });

  test('valid mfaToken but wrong TOTP → 401', async () => {
    const mfaToken = generateMfaToken('user-route-1');
    query.mockResolvedValueOnce({ rows: [validUser()] });
    const r = await request(app).post('/mfa/verify').send({ mfaToken, totpCode: '000000' });
    expect(r.status).toBe(401);
  });

  test('valid mfaToken and valid TOTP → 200 with tokens', async () => {
    // Generate a fresh secret for this test to avoid replay-cache interference
    const localSecret = speakeasy.generateSecret({ length: 20 });
    const localEnc = encryptSecret(localSecret.base32);
    const code = speakeasy.totp({ secret: localSecret.base32, encoding: 'base32' });
    const mfaToken = generateMfaToken('user-route-ok');

    query.mockResolvedValueOnce({ rows: [{ ...validUser(), id: 'user-route-ok', mfa_secret_encrypted: localEnc }] });
    query.mockResolvedValueOnce({ rows: [] }); // UPDATE refresh_token_hash

    const r = await request(app).post('/mfa/verify').send({ mfaToken, totpCode: code });
    expect(r.status).toBe(200);
    expect(r.body).toHaveProperty('accessToken');
    expect(r.body).toHaveProperty('refreshToken');
  });

  test('TOTP replay via route — second use of same code → 401', async () => {
    const replaySecret = speakeasy.generateSecret({ length: 20 });
    const replayEnc = encryptSecret(replaySecret.base32);
    const code = speakeasy.totp({ secret: replaySecret.base32, encoding: 'base32' });
    const user = { ...validUser(), id: 'user-replay', mfa_secret_encrypted: replayEnc };

    // First request — legitimate use
    query.mockResolvedValueOnce({ rows: [user] });
    query.mockResolvedValueOnce({ rows: [] });
    const r1 = await request(app).post('/mfa/verify').send({
      mfaToken: generateMfaToken('user-replay'),
      totpCode: code,
    });
    expect(r1.status).toBe(200);

    // Second request — replay attack with identical code
    query.mockResolvedValueOnce({ rows: [user] });
    const r2 = await request(app).post('/mfa/verify').send({
      mfaToken: generateMfaToken('user-replay'),
      totpCode: code,
    });
    expect(r2.status).toBe(401);
  });

  test('MFA not enabled for user → 400', async () => {
    const mfaToken = generateMfaToken('user-no-mfa');
    query.mockResolvedValueOnce({ rows: [{ ...validUser(), id: 'user-no-mfa', mfa_enabled: false, mfa_secret_encrypted: null }] });
    const r = await request(app).post('/mfa/verify').send({ mfaToken, totpCode: '123456' });
    expect(r.status).toBe(400);
  });

  test('user not found after valid mfaToken → 401', async () => {
    const mfaToken = generateMfaToken('ghost-user');
    query.mockResolvedValueOnce({ rows: [] }); // user not found
    const r = await request(app).post('/mfa/verify').send({ mfaToken, totpCode: '123456' });
    expect(r.status).toBe(401);
  });
});

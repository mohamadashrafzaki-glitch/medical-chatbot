require('../setup');

const request = require('supertest');
const express = require('express');

// ---------------------------------------------------------------------------
// Mocks
// ---------------------------------------------------------------------------

jest.mock('../../config/database', () => ({
  query: jest.fn(),
  pool: { connect: jest.fn() },
}));

// authenticate injects req.user; router.use(authenticate) is at the top of users.routes
jest.mock('../../middleware/auth', () => ({
  authenticate: (req, _res, next) => {
    req.user = { id: 'user-123', email: 'test@example.com', role: 'patient', is_active: true };
    next();
  },
  authorize: (..._roles) => (_req, _res, next) => next(),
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

jest.mock('../../utils/jwt', () => ({
  hashPassword: jest.fn().mockResolvedValue('hashed-password'),
  comparePassword: jest.fn().mockResolvedValue(true),
}));

jest.mock('../../utils/initAdmin', () => ({
  SUPER_ADMIN_EMAIL: 'superadmin@medime.dev',
}));

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

const { query } = require('../../config/database');
const { comparePassword } = require('../../utils/jwt');

function buildApp() {
  const app = express();
  app.use(express.json());
  app.use('/', require('../../routes/users.routes'));
  app.use((err, _req, res, _next) => {
    res.status(err.status || 500).json({ error: err.message || 'Internal error' });
  });
  return app;
}

let app;

beforeEach(() => {
  jest.clearAllMocks();
  app = buildApp();
  query.mockResolvedValue({ rows: [] });
});

// ---------------------------------------------------------------------------
// GET /profile
// ---------------------------------------------------------------------------

describe('GET /profile', () => {
  it('returns 404 when profile not found', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(app).get('/profile');
    expect(res.status).toBe(404);
    expect(res.body.error).toMatch(/Profile not found/i);
  });

  it('returns 200 with profile data for a patient', async () => {
    query.mockResolvedValueOnce({
      rows: [{
        id: 'user-123',
        email: 'test@example.com',
        role: 'patient',
        is_email_verified: true,
        preferred_language: 'en',
        created_at: new Date().toISOString(),
        first_name: 'Jane',
        last_name: 'Doe',
        phone: '555-0100',
        date_of_birth: '1990-01-01',
        gender: 'female',
        blood_type: 'A+',
        avatar_url: null,
        city: 'Cairo',
        country: 'EG',
        allergies: null,
        chronic_diseases: null,
        previous_operations: null,
        transplants: null,
        organ_donor: false,
        emergency_contact_name: 'John Doe',
        emergency_contact_relationship: 'Spouse',
        emergency_contact_phone: '+1555000000',
      }],
    });
    const res = await request(app).get('/profile');
    expect(res.status).toBe(200);
    expect(res.body.email).toBe('test@example.com');
    expect(res.body.first_name).toBe('Jane');
    expect(res.body.emergency_contact_name).toBe('John Doe');
    expect(res.body.emergency_contact_relationship).toBe('Spouse');
    expect(res.body.emergency_contact_phone).toBe('+1555000000');
  });

  it('returns 200 with emergency contact fields in profile', async () => {
    query.mockResolvedValueOnce({
      rows: [{
        id: 'user-123',
        email: 'test@example.com',
        role: 'patient',
        is_email_verified: true,
        preferred_language: 'en',
        created_at: new Date().toISOString(),
        first_name: 'Jane',
        last_name: 'Doe',
        phone: null,
        date_of_birth: null,
        gender: null,
        blood_type: 'B+',
        avatar_url: null,
        city: null,
        country: null,
        allergies: null,
        chronic_diseases: 'Diabetes',
        previous_operations: 'Appendix removal 2010',
        transplants: null,
        organ_donor: true,
        emergency_contact_name: 'Sara Smith',
        emergency_contact_relationship: 'Sister',
        emergency_contact_phone: '+20100000000',
      }],
    });
    const res = await request(app).get('/profile');
    expect(res.status).toBe(200);
    expect(res.body.blood_type).toBe('B+');
    expect(res.body.chronic_diseases).toBe('Diabetes');
    expect(res.body.previous_operations).toBe('Appendix removal 2010');
    expect(res.body.organ_donor).toBe(true);
    expect(res.body.emergency_contact_name).toBe('Sara Smith');
  });

  it('returns 200 and attaches subscription_tier for a doctor role', async () => {
    // base profile with doctor role
    query.mockResolvedValueOnce({
      rows: [{
        id: 'user-123',
        email: 'doc@example.com',
        role: 'doctor',
        is_email_verified: true,
        preferred_language: 'en',
        created_at: new Date().toISOString(),
        first_name: 'Dr',
        last_name: 'House',
        phone: null,
        date_of_birth: null,
        gender: 'male',
        blood_type: null,
        avatar_url: null,
        city: null,
        country: null,
        allergies: null,
        chronic_diseases: null,
      }],
    });
    // tier query for doctors table
    query.mockResolvedValueOnce({ rows: [{ subscription_tier: 'premium', specialization: 'Cardiology', consultation_price: 200 }] });

    const res = await request(app).get('/profile');
    expect(res.status).toBe(200);
    expect(res.body.subscription_tier).toBe('premium');
    expect(res.body.specialization).toBe('Cardiology');
  });
});

// ---------------------------------------------------------------------------
// PUT /profile
// ---------------------------------------------------------------------------

describe('PUT /profile', () => {
  it('returns 200 after updating profile fields', async () => {
    query.mockResolvedValueOnce({ rows: [] }); // UPDATE user_profiles
    const res = await request(app)
      .put('/profile')
      .send({ firstName: 'Jane', lastName: 'Smith', city: 'Alexandria', country: 'EG' });
    expect(res.status).toBe(200);
    expect(res.body.message).toMatch(/Profile updated/i);
  });

  it('also updates preferred_language when provided', async () => {
    query.mockResolvedValueOnce({ rows: [] }); // UPDATE user_profiles
    query.mockResolvedValueOnce({ rows: [] }); // UPDATE users SET preferred_language
    const res = await request(app)
      .put('/profile')
      .send({ firstName: 'Jane', language: 'ar' });
    expect(res.status).toBe(200);
    // Two queries should have been called
    expect(query).toHaveBeenCalledTimes(2);
  });

  it('updates emergency contact fields', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(app)
      .put('/profile')
      .send({
        emergencyContactName: 'John Doe',
        emergencyContactRelationship: 'Spouse',
        emergencyContactPhone: '+1555000000',
      });
    expect(res.status).toBe(200);
    expect(res.body.message).toMatch(/Profile updated/i);
    const sql = query.mock.calls[0][0];
    expect(sql).toContain('emergency_contact_name');
    expect(sql).toContain('emergency_contact_relationship');
    expect(sql).toContain('emergency_contact_phone');
  });

  it('updates medical alert fields (camelCase keys)', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(app)
      .put('/profile')
      .send({
        bloodType: 'O+',
        chronicDiseases: 'Diabetes',
        previousOperations: 'Appendix 2010',
        transplants: '',
        organDonor: true,
      });
    expect(res.status).toBe(200);
    const sql = query.mock.calls[0][0];
    expect(sql).toContain('chronic_diseases');
    expect(sql).toContain('previous_operations');
    expect(sql).toContain('organ_donor');
  });

  it('converts empty strings to null so COALESCE preserves existing values', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    await request(app)
      .put('/profile')
      .send({ firstName: '', dateOfBirth: '', gender: '', city: '', country: '' });
    const params = query.mock.calls[0][1];
    // positions: firstName=$1, lastName=$2, phone=$3, dateOfBirth=$4, gender=$5, bloodType=$6, city=$7, country=$8
    expect(params[0]).toBeNull(); // firstName '' → null
    expect(params[3]).toBeNull(); // dateOfBirth '' → null
    expect(params[4]).toBeNull(); // gender '' → null
    expect(params[6]).toBeNull(); // city '' → null
    expect(params[7]).toBeNull(); // country '' → null
  });

  it('patient (mobile app) can update profile — no portal block', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(app)
      .put('/profile')
      .send({ firstName: 'Carol', lastName: 'White' });
    expect(res.status).toBe(200);
    expect(res.body.message).toMatch(/Profile updated/i);
  });
});

// ---------------------------------------------------------------------------
// GET /insurance
// ---------------------------------------------------------------------------

describe('GET /insurance', () => {
  it('returns 200 with empty array when no insurance records exist', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(app).get('/insurance');
    expect(res.status).toBe(200);
    expect(Array.isArray(res.body)).toBe(true);
    expect(res.body.length).toBe(0);
  });

  it('returns 200 with insurance records', async () => {
    query.mockResolvedValueOnce({
      rows: [{ id: 'ins-1', provider: 'AXA', member_id: 'M123', coverage_percentage: 80 }],
    });
    const res = await request(app).get('/insurance');
    expect(res.status).toBe(200);
    expect(res.body[0].provider).toBe('AXA');
  });
});

// ---------------------------------------------------------------------------
// POST /insurance
// ---------------------------------------------------------------------------

describe('POST /insurance', () => {
  it('returns 201 with the created insurance record', async () => {
    query.mockResolvedValueOnce({
      rows: [{ id: 'ins-new', user_id: 'user-123', provider: 'Bupa', member_id: 'B456', coverage_percentage: 70 }],
    });
    const res = await request(app)
      .post('/insurance')
      .send({ provider: 'Bupa', memberId: 'B456', coveragePercentage: 70 });
    expect(res.status).toBe(201);
    expect(res.body.provider).toBe('Bupa');
    expect(res.body.member_id).toBe('B456');
  });
});

// ---------------------------------------------------------------------------
// PUT /insurance/:id
// ---------------------------------------------------------------------------

describe('PUT /insurance/:id', () => {
  it('returns 200 with the updated insurance record', async () => {
    query.mockResolvedValueOnce({
      rows: [{
        id: 'ins-1',
        user_id: 'user-123',
        provider: 'Bupa',
        member_id: 'B999',
        coverage_percentage: 90,
        is_primary: true,
      }],
    });
    const res = await request(app)
      .put('/insurance/ins-1')
      .send({ provider: 'Bupa', memberId: 'B999', coveragePercentage: 90, isPrimary: true });
    expect(res.status).toBe(200);
    expect(res.body.provider).toBe('Bupa');
    expect(res.body.member_id).toBe('B999');
    expect(res.body.coverage_percentage).toBe(90);
  });

  it('returns 200 when only some fields are provided (partial update)', async () => {
    query.mockResolvedValueOnce({
      rows: [{
        id: 'ins-1',
        user_id: 'user-123',
        provider: 'AXA',
        member_id: 'M123',
        coverage_percentage: 80,
        is_primary: false,
      }],
    });
    const res = await request(app)
      .put('/insurance/ins-1')
      .send({ coveragePercentage: 80 });
    expect(res.status).toBe(200);
    expect(res.body.coverage_percentage).toBe(80);
    const [sql, params] = query.mock.calls[0];
    expect(sql).toMatch(/COALESCE/);
    expect(params[0]).toBeNull();   // provider → null (COALESCE keeps existing)
    expect(params[1]).toBeNull();   // memberId → null
    expect(params[2]).toBe(80);     // coveragePercentage
    expect(params[3]).toBeNull();   // isPrimary → null
  });

  it('returns 404 when insurance record not found for this user', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(app)
      .put('/insurance/nonexistent-id')
      .send({ provider: 'AXA' });
    expect(res.status).toBe(404);
    expect(res.body.error).toMatch(/Insurance record not found/i);
  });

  it('passes user_id from auth token to restrict ownership', async () => {
    query.mockResolvedValueOnce({ rows: [{ id: 'ins-1', user_id: 'user-123', provider: 'AXA', member_id: 'M1', coverage_percentage: 70, is_primary: false }] });
    await request(app).put('/insurance/ins-1').send({ provider: 'AXA' });
    const params = query.mock.calls[0][1];
    expect(params[5]).toBe('user-123');  // user_id from req.user.id
  });
});

// ---------------------------------------------------------------------------
// GET /payment-methods
// ---------------------------------------------------------------------------

describe('GET /payment-methods', () => {
  it('returns 200 with payment methods list', async () => {
    query.mockResolvedValueOnce({
      rows: [{ id: 'pm-1', card_type: 'visa', last_four: '4242', is_default: true }],
    });
    const res = await request(app).get('/payment-methods');
    expect(res.status).toBe(200);
    expect(res.body[0].card_type).toBe('visa');
  });
});

// ---------------------------------------------------------------------------
// PUT /change-password
// ---------------------------------------------------------------------------

describe('PUT /change-password', () => {
  it('returns 400 when currentPassword or newPassword is missing', async () => {
    const res = await request(app)
      .put('/change-password')
      .send({ currentPassword: 'old' });
    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/Both currentPassword and newPassword/i);
  });

  it('returns 400 when new password is too short', async () => {
    const res = await request(app)
      .put('/change-password')
      .send({ currentPassword: 'oldpass', newPassword: 'short' });
    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/8 characters/i);
  });

  it('returns 400 when current password is incorrect', async () => {
    query.mockResolvedValueOnce({ rows: [{ password_hash: 'hash' }] });
    comparePassword.mockResolvedValueOnce(false);
    const res = await request(app)
      .put('/change-password')
      .send({ currentPassword: 'wrongpass', newPassword: 'newpass123' });
    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/Current password is incorrect/i);
  });

  it('returns 200 when password is changed successfully', async () => {
    query.mockResolvedValueOnce({ rows: [{ password_hash: 'hash' }] });
    comparePassword.mockResolvedValueOnce(true);
    query.mockResolvedValueOnce({ rows: [] }); // update password_hash
    const res = await request(app)
      .put('/change-password')
      .send({ currentPassword: 'correctpass', newPassword: 'newpass123' });
    expect(res.status).toBe(200);
    expect(res.body.message).toMatch(/Password updated/i);
  });
});

// ---------------------------------------------------------------------------
// PATCH /email
// ---------------------------------------------------------------------------

describe('PATCH /email', () => {
  it('returns 400 when newEmail is missing or invalid', async () => {
    const res = await request(app).patch('/email').send({});
    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/Valid newEmail required/i);
  });

  it('returns 409 when email is already taken by another user', async () => {
    query.mockResolvedValueOnce({ rows: [{ id: 'other-user' }] }); // conflict check
    const res = await request(app).patch('/email').send({ newEmail: 'taken@example.com' });
    expect(res.status).toBe(409);
    expect(res.body.error).toMatch(/already in use/i);
  });

  it('returns 200 and sends OTP when email change is initiated', async () => {
    query.mockResolvedValueOnce({ rows: [] }); // no conflict
    query.mockResolvedValueOnce({ rows: [] }); // update pending_email
    const res = await request(app).patch('/email').send({ newEmail: 'new@example.com' });
    expect(res.status).toBe(200);
    expect(res.body.message).toMatch(/Verification code sent/i);
  });
});

// ---------------------------------------------------------------------------
// DELETE /me
// ---------------------------------------------------------------------------

describe('DELETE /me', () => {
  it('returns 200 and soft-deactivates the authenticated user', async () => {
    query.mockResolvedValueOnce({ rowCount: 1, rows: [] }); // UPDATE users
    query.mockResolvedValueOnce({ rows: [] });               // DELETE refresh_tokens
    const res = await request(app).delete('/me');
    expect(res.status).toBe(200);
    expect(res.body.message).toMatch(/Account deleted/i);
    const [sql, params] = query.mock.calls[0];
    expect(sql).toMatch(/UPDATE users/i);
    expect(sql).toMatch(/is_active\s*=\s*false/i);
    expect(sql).toMatch(/refresh_token_hash\s*=\s*NULL/i);
    expect(sql).toMatch(/fcm_token\s*=\s*NULL/i);
    expect(params[0]).toBe('user-123');
  });

  it('obfuscates email to free it for re-registration', async () => {
    query.mockResolvedValueOnce({ rowCount: 1, rows: [] });
    query.mockResolvedValueOnce({ rows: [] });
    await request(app).delete('/me');
    const [, params] = query.mock.calls[0];
    expect(params[1]).toMatch(/^deleted_user-123@deleted\.invalid$/);
  });

  it('deletes refresh_tokens table entries for the user', async () => {
    query.mockResolvedValueOnce({ rowCount: 1, rows: [] });
    query.mockResolvedValueOnce({ rows: [] });
    await request(app).delete('/me');
    const [sql, params] = query.mock.calls[1];
    expect(sql).toMatch(/DELETE FROM refresh_tokens WHERE user_id/i);
    expect(params[0]).toBe('user-123');
  });

  it('does not issue a hard DELETE FROM users statement', async () => {
    query.mockResolvedValueOnce({ rowCount: 1, rows: [] });
    query.mockResolvedValueOnce({ rows: [] });
    await request(app).delete('/me');
    const [sql] = query.mock.calls[0];
    expect(sql).not.toMatch(/^\s*DELETE FROM users/i);
  });

  it('returns 404 when user is not found', async () => {
    query.mockResolvedValueOnce({ rowCount: 0, rows: [] });
    const res = await request(app).delete('/me');
    expect(res.status).toBe(404);
    expect(res.body.error).toMatch(/User not found/i);
  });
});

// ---------------------------------------------------------------------------
// PUT /fcm-token
// ---------------------------------------------------------------------------

describe('PUT /fcm-token', () => {
  it('returns 200 after updating the FCM token', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(app).put('/fcm-token').send({ fcmToken: 'fcm-abc-xyz' });
    expect(res.status).toBe(200);
    expect(res.body.message).toMatch(/FCM token updated/i);
  });
});

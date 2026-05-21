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

// Default authenticated user is a doctor so authorize('doctor') passes
jest.mock('../../middleware/auth', () => ({
  authenticate: (req, _res, next) => {
    req.user = { id: 'doctor-123', email: 'doc@example.com', role: 'doctor', is_active: true };
    next();
  },
  // authorize returns passthrough for all roles used in tests
  authorize: (..._roles) => (_req, _res, next) => next(),
}));

jest.mock('../../middleware/validation', () => ({
  validate: () => (_req, _res, next) => next(),
  schemas: {},
}));

jest.mock('../../middleware/audit', () => ({
  auditLog: () => (_req, _res, next) => next(),
}));

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

const { query } = require('../../config/database');

const SAMPLE_DOCTOR = {
  id: 'doc-1',
  specialization: 'Cardiology',
  bio: 'Experienced cardiologist',
  consultation_price: 150,
  currency: 'USD',
  education: 'Harvard Medical School',
  fellowship: null,
  experience_years: 10,
  is_available_today: true,
  rating: 4.8,
  license_verified: 'verified',
  first_name: 'Adam',
  last_name: 'Smith',
  avatar_url: null,
  facility_name: 'Cairo Medical Center',
  facility_type: 'clinic',
  city: 'Cairo',
  country: 'EG',
};

function buildApp() {
  const app = express();
  app.use(express.json());
  app.use('/', require('../../routes/doctors.routes'));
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
// GET / — search doctors
// ---------------------------------------------------------------------------

describe('GET / (search doctors)', () => {
  it('returns 200 with empty array when no doctors match', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(app).get('/');
    expect(res.status).toBe(200);
    expect(Array.isArray(res.body)).toBe(true);
    expect(res.body.length).toBe(0);
  });

  it('returns 200 with doctor list when doctors exist', async () => {
    query.mockResolvedValueOnce({ rows: [SAMPLE_DOCTOR] });
    const res = await request(app).get('/');
    expect(res.status).toBe(200);
    expect(res.body.length).toBe(1);
    expect(res.body[0].first_name).toBe('Adam');
    expect(res.body[0].specialization).toBe('Cardiology');
  });

  it('passes specialty filter to query', async () => {
    query.mockResolvedValueOnce({ rows: [SAMPLE_DOCTOR] });
    const res = await request(app).get('/?specialty=Cardiology');
    expect(res.status).toBe(200);
    // Verify the SQL contained the specialty filter
    expect(query).toHaveBeenCalledWith(
      expect.stringContaining("LOWER(d.specialization) = LOWER($1)"),
      ['Cardiology']
    );
  });

  it('passes city and country filters to query', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(app).get('/?city=Cairo&country=EG');
    expect(res.status).toBe(200);
    expect(query).toHaveBeenCalledWith(
      expect.stringContaining('LOWER(dl.city)'),
      ['Cairo', 'EG']
    );
  });

  it('passes search filter to query', async () => {
    query.mockResolvedValueOnce({ rows: [SAMPLE_DOCTOR] });
    const res = await request(app).get('/?search=adam');
    expect(res.status).toBe(200);
    expect(query).toHaveBeenCalledWith(
      expect.stringContaining('LIKE'),
      ['%adam%']
    );
  });
});

// ---------------------------------------------------------------------------
// GET /specialties
// ---------------------------------------------------------------------------

describe('GET /specialties', () => {
  it('returns 200 with empty array when no specialties exist', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(app).get('/specialties');
    expect(res.status).toBe(200);
    expect(Array.isArray(res.body)).toBe(true);
    expect(res.body.length).toBe(0);
  });

  it('returns 200 with list of specialty strings', async () => {
    query.mockResolvedValueOnce({ rows: [{ specialization: 'Cardiology' }, { specialization: 'Neurology' }] });
    const res = await request(app).get('/specialties');
    expect(res.status).toBe(200);
    expect(res.body).toEqual(['Cardiology', 'Neurology']);
  });
});

// ---------------------------------------------------------------------------
// GET /me — doctor's own profile
// ---------------------------------------------------------------------------

describe('GET /me', () => {
  it('returns 404 when doctor profile does not exist', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(app).get('/me');
    expect(res.status).toBe(404);
    expect(res.body.error).toMatch(/Doctor profile not found/i);
  });

  it('returns 200 with the doctor\'s own profile', async () => {
    query.mockResolvedValueOnce({
      rows: [{
        ...SAMPLE_DOCTOR,
        user_id: 'doctor-123',
        email: 'doc@example.com',
        account_created_at: new Date().toISOString(),
        phone: '555-0200',
      }],
    });
    const res = await request(app).get('/me');
    expect(res.status).toBe(200);
    expect(res.body.email).toBe('doc@example.com');
    expect(res.body.specialization).toBe('Cardiology');
  });
});

// ---------------------------------------------------------------------------
// PUT /me — doctor updates own profile
// ---------------------------------------------------------------------------

describe('PUT /me', () => {
  it('returns 200 after updating doctor profile fields', async () => {
    query.mockResolvedValueOnce({ rows: [] }); // UPDATE doctors
    const res = await request(app)
      .put('/me')
      .send({ bio: 'Updated bio', consultationPrice: 200 });
    expect(res.status).toBe(200);
    expect(res.body.message).toMatch(/Profile updated/i);
  });

  it('also updates user_profiles when name or phone provided', async () => {
    query.mockResolvedValueOnce({ rows: [] }); // UPDATE doctors
    query.mockResolvedValueOnce({ rows: [] }); // UPDATE user_profiles
    const res = await request(app)
      .put('/me')
      .send({ firstName: 'Adam', lastName: 'Jones', phone: '555-9999' });
    expect(res.status).toBe(200);
    expect(query).toHaveBeenCalledTimes(2);
  });

  it('only updates doctors table when no profile fields provided', async () => {
    query.mockResolvedValueOnce({ rows: [] }); // UPDATE doctors only
    const res = await request(app)
      .put('/me')
      .send({ bio: 'Brief bio', experienceYears: 12 });
    expect(res.status).toBe(200);
    expect(query).toHaveBeenCalledTimes(1);
  });
});

// ---------------------------------------------------------------------------
// GET /:id — public doctor profile by ID
// ---------------------------------------------------------------------------

describe('GET /:id', () => {
  it('returns 404 when doctor ID is not found', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(app).get('/nonexistent-id');
    expect(res.status).toBe(404);
    expect(res.body.error).toMatch(/Doctor not found/i);
  });

  it('returns 200 with the doctor\'s public profile and locations', async () => {
    query.mockResolvedValueOnce({
      rows: [{
        ...SAMPLE_DOCTOR,
        locations: [{ id: 'loc-1', name: 'Cairo Medical Center', type: 'clinic', city: 'Cairo' }],
      }],
    });
    const res = await request(app).get('/doc-1');
    expect(res.status).toBe(200);
    expect(res.body.first_name).toBe('Adam');
    expect(Array.isArray(res.body.locations)).toBe(true);
  });
});

// ---------------------------------------------------------------------------
// GET /:id/availability
// ---------------------------------------------------------------------------

describe('GET /:id/availability', () => {
  it('returns 200 with empty slots when no availability configured', async () => {
    query.mockResolvedValueOnce({ rows: [] }); // availability slots
    query.mockResolvedValueOnce({ rows: [] }); // booked appointments
    const res = await request(app).get('/doc-1/availability?date=2026-06-10');
    expect(res.status).toBe(200);
    expect(res.body.date).toBe('2026-06-10');
    expect(Array.isArray(res.body.slots)).toBe(true);
    expect(res.body.slots.length).toBe(0);
  });

  it('returns computed available slots excluding booked times', async () => {
    query.mockResolvedValueOnce({
      rows: [{
        start_time: '09:00:00',
        end_time: '10:00:00',
        slot_duration_minutes: 30,
      }],
    });
    // 09:00 is booked, 09:30 is free
    query.mockResolvedValueOnce({ rows: [{ start_time: '09:00:00' }] });
    const res = await request(app).get('/doc-1/availability?date=2026-06-10');
    expect(res.status).toBe(200);
    expect(res.body.slots).toContain('09:30:00');
    expect(res.body.slots).not.toContain('09:00:00');
  });
});

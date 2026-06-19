'use strict';

const request = require('supertest');
const express = require('express');

// ── Mocks ────────────────────────────────────────────────────────────────────
jest.mock('../../config/database', () => ({
  query: jest.fn(),
  pool: { connect: jest.fn() },
}));

// authenticate is a variable mock so individual tests set req.user (id + role).
const mockAuthenticate = jest.fn((req, _res, next) => {
  req.user = { id: 'user-123', role: 'patient', is_active: true };
  next();
});

jest.mock('../../middleware/auth', () => ({
  get authenticate() { return mockAuthenticate; },
  // Real-ish authorize: 403 when req.user.role is not in the allowed set.
  authorize: (...roles) => (req, res, next) =>
    roles.includes(req.user && req.user.role) ? next() : res.status(403).json({ error: 'Forbidden' }),
}));

const { query } = require('../../config/database');
const followupsRouter = require('../../routes/followups.routes');

function makeApp() {
  const app = express();
  app.use(express.json());
  app.use('/', followupsRouter);
  app.use((err, _req, res, _next) => res.status(500).json({ error: err.message }));
  return app;
}

let app;

beforeEach(() => {
  jest.clearAllMocks();
  mockAuthenticate.mockImplementation((req, _res, next) => {
    req.user = { id: 'user-123', role: 'patient', is_active: true };
    next();
  });
  query.mockResolvedValue({ rows: [] });
  app = makeApp();
});

// ── GET / (patient scope, default) ─────────────────────────────────────────────

describe('GET /api/followups — patient scope', () => {
  test('200 — returns the patient own upcoming follow-ups', async () => {
    const rows = [
      { fire_at: '2026-07-01T09:00:00.000Z', appointment_id: 'apt-1', first_name: 'Jane', last_name: 'Doe' },
    ];
    query.mockResolvedValueOnce({ rows });

    const res = await request(app).get('/');

    expect(res.status).toBe(200);
    expect(res.body).toEqual(rows);

    const sql = query.mock.calls[0][0];
    expect(sql).toContain('FROM followup_reminders fr');
    expect(sql).toContain('fr.patient_id = $1');
    expect(sql).toContain('fr.fired = false');
    expect(query.mock.calls[0][1]).toEqual(['user-123']);
  });

  test('403 — a doctor cannot read the patient scope', async () => {
    mockAuthenticate.mockImplementation((req, _res, next) => {
      req.user = { id: 'doc-user', role: 'doctor', is_active: true };
      next();
    });

    const res = await request(app).get('/');
    expect(res.status).toBe(403);
  });
});

// ── GET /?scope=doctor ──────────────────────────────────────────────────────────

describe('GET /api/followups?scope=doctor — doctor scope', () => {
  beforeEach(() => {
    mockAuthenticate.mockImplementation((req, _res, next) => {
      req.user = { id: 'doc-user', role: 'doctor', is_active: true };
      next();
    });
  });

  test('200 — resolves doctors.id then returns follow-ups for that doctor', async () => {
    const rows = [
      { fire_at: '2026-07-02T10:00:00.000Z', appointment_id: 'apt-9', first_name: 'Pat', last_name: 'Smith' },
    ];
    query
      .mockResolvedValueOnce({ rows: [{ id: 'doc-1' }] })  // doctor lookup
      .mockResolvedValueOnce({ rows });                    // follow-ups

    const res = await request(app).get('/?scope=doctor');

    expect(res.status).toBe(200);
    expect(res.body).toEqual(rows);

    expect(query.mock.calls[0][0]).toContain('FROM doctors WHERE user_id = $1');
    const sql = query.mock.calls[1][0];
    expect(sql).toContain('FROM followup_reminders fr');
    expect(sql).toContain('a.doctor_id = $1');
    expect(sql).toContain('fr.fired = false');
    expect(query.mock.calls[1][1]).toEqual(['doc-1']);
  });

  test('403 — a patient cannot read the doctor scope', async () => {
    mockAuthenticate.mockImplementation((req, _res, next) => {
      req.user = { id: 'user-123', role: 'patient', is_active: true };
      next();
    });

    const res = await request(app).get('/?scope=doctor');
    expect(res.status).toBe(403);
  });

  test('403 — when the doctor row does not exist', async () => {
    query.mockResolvedValueOnce({ rows: [] }); // doctor lookup empty

    const res = await request(app).get('/?scope=doctor');
    expect(res.status).toBe(403);
  });
});

'use strict';

const request = require('supertest');
const express = require('express');

// ── Mocks ────────────────────────────────────────────────────────────────────

jest.mock('../../config/database', () => ({
  query: jest.fn(),
  pool: { connect: jest.fn() },
}));

// The route calls authenticate inline (not via router.use), so mock it the
// same way: inject req.user and call next().
jest.mock('../../middleware/auth', () => ({
  authenticate: (req, _res, next) => {
    req.user = { id: 'user-123', email: 'test@example.com', role: 'patient', is_active: true };
    next();
  },
  authorize: (..._roles) => (_req, _res, next) => next(),
}));

const { query } = require('../../config/database');

// ── App factory ──────────────────────────────────────────────────────────────

function makeApp() {
  const app = express();
  app.use(express.json());
  app.use('/', require('../../routes/medical-history.routes'));
  // The route itself handles errors with res.status(500) — no need for an
  // additional error handler, but include one for unexpected throws.
  app.use((err, _req, res, _next) => res.status(500).json({ error: err.message }));
  return app;
}

// ── Tests ────────────────────────────────────────────────────────────────────

describe('GET / — medical history', () => {
  let app;

  beforeEach(() => {
    jest.clearAllMocks();
    app = makeApp();
  });

  test('200 — returns array of history events for authenticated user', async () => {
    query.mockResolvedValueOnce({
      rows: [
        {
          id: 'mh-1',
          event_type: 'appointment',
          event_date: '10 Jun 2026',
          doctor_name: 'Dr. Jane Doe',
          diagnosis: 'Flu',
          notes: 'Rest and fluids',
          document_url: null,
          created_at: '2026-06-10T09:00:00.000Z',
        },
        {
          id: 'mh-2',
          event_type: 'lab_result',
          event_date: '09 Jun 2026',
          doctor_name: null,
          diagnosis: null,
          notes: 'Results uploaded',
          document_url: 'https://r2.example.com/result.pdf',
          created_at: '2026-06-09T14:30:00.000Z',
        },
      ],
    });

    const res = await request(app).get('/');

    expect(res.status).toBe(200);
    expect(Array.isArray(res.body)).toBe(true);
    expect(res.body).toHaveLength(2);
    expect(res.body[0]).toMatchObject({
      id: 'mh-1',
      event_type: 'appointment',
      doctor_name: 'Dr. Jane Doe',
    });
  });

  test('200 — returns empty array when no history exists', async () => {
    query.mockResolvedValueOnce({ rows: [] });

    const res = await request(app).get('/');

    expect(res.status).toBe(200);
    expect(res.body).toEqual([]);
  });

  test('queries medical_histories with correct patient_id', async () => {
    query.mockResolvedValueOnce({ rows: [] });

    await request(app).get('/');

    expect(query).toHaveBeenCalledTimes(1);
    const [sql, params] = query.mock.calls[0];
    expect(sql).toMatch(/FROM medical_histories/);
    expect(sql).toMatch(/patient_id = \$1/);
    expect(params).toEqual(['user-123']);
  });

  test('result is ordered DESC by event_date', async () => {
    query.mockResolvedValueOnce({ rows: [] });

    await request(app).get('/');

    const [sql] = query.mock.calls[0];
    expect(sql).toMatch(/ORDER BY event_date DESC/);
  });

  test('query is limited to 100 rows', async () => {
    query.mockResolvedValueOnce({ rows: [] });

    await request(app).get('/');

    const [sql] = query.mock.calls[0];
    expect(sql).toMatch(/LIMIT 100/);
  });

  test('response includes all expected fields', async () => {
    query.mockResolvedValueOnce({
      rows: [{
        id: 'mh-3',
        event_type: 'referral',
        event_date: '08 Jun 2026',
        doctor_name: 'Dr. Smith',
        diagnosis: null,
        notes: 'Lab referral',
        document_url: null,
        created_at: '2026-06-08T08:00:00.000Z',
      }],
    });

    const res = await request(app).get('/');

    const row = res.body[0];
    expect(row).toHaveProperty('id');
    expect(row).toHaveProperty('event_type');
    expect(row).toHaveProperty('event_date');
    expect(row).toHaveProperty('doctor_name');
    expect(row).toHaveProperty('diagnosis');
    expect(row).toHaveProperty('notes');
    expect(row).toHaveProperty('document_url');
    expect(row).toHaveProperty('created_at');
  });

  test('500 — db error returns JSON error with status 500', async () => {
    query.mockRejectedValueOnce(new Error('DB error'));

    const res = await request(app).get('/');

    expect(res.status).toBe(500);
    expect(res.body).toMatchObject({ error: 'Failed to load medical history.' });
  });

  test('500 error body is JSON (not HTML)', async () => {
    query.mockRejectedValueOnce(new Error('something went wrong'));

    const res = await request(app).get('/');

    expect(res.headers['content-type']).toMatch(/application\/json/);
    expect(res.status).toBe(500);
  });

  test('200 — event_date is formatted as DD Mon YYYY string (not raw ISO)', async () => {
    query.mockResolvedValueOnce({
      rows: [{ id: 'mh-4', event_type: 'appointment', event_date: '10 Jun 2026', doctor_name: null, diagnosis: null, notes: null, document_url: null, created_at: '2026-06-10T00:00:00.000Z' }],
    });

    const res = await request(app).get('/');

    // TO_CHAR is handled by Postgres; mock returns the already-formatted string.
    // This test confirms the route passes through the DB value unmodified.
    expect(res.body[0].event_date).toBe('10 Jun 2026');
  });

  test('200 — multiple event types returned without filtering', async () => {
    const rows = [
      { id: 'mh-a', event_type: 'appointment',  event_date: '10 Jun 2026', doctor_name: 'Dr. A', diagnosis: 'Cold', notes: null, document_url: null, created_at: '2026-06-10T00:00:00Z' },
      { id: 'mh-b', event_type: 'lab_result',   event_date: '09 Jun 2026', doctor_name: null,    diagnosis: null,   notes: 'CBC done', document_url: 'https://r2.example.com/r.pdf', created_at: '2026-06-09T00:00:00Z' },
      { id: 'mh-c', event_type: 'prescription', event_date: '08 Jun 2026', doctor_name: 'Dr. B', diagnosis: null,   notes: 'Amoxicillin', document_url: null, created_at: '2026-06-08T00:00:00Z' },
    ];
    query.mockResolvedValueOnce({ rows });

    const res = await request(app).get('/');

    expect(res.status).toBe(200);
    expect(res.body).toHaveLength(3);
    const types = res.body.map(r => r.event_type);
    expect(types).toContain('appointment');
    expect(types).toContain('lab_result');
    expect(types).toContain('prescription');
  });

  test('200 — document_url is null for non-lab events', async () => {
    query.mockResolvedValueOnce({
      rows: [{ id: 'mh-5', event_type: 'followup', event_date: '07 Jun 2026', doctor_name: 'Dr. C', diagnosis: null, notes: 'Followup in 7 days', document_url: null, created_at: '2026-06-07T00:00:00Z' }],
    });

    const res = await request(app).get('/');

    expect(res.body[0].document_url).toBeNull();
  });
});

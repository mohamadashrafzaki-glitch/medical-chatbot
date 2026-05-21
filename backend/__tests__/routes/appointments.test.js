'use strict';

const request = require('supertest');
const express = require('express');

// ── Mocks ────────────────────────────────────────────────────────────────────
// All mocks must be declared before any require() of production modules.

jest.mock('../../config/database', () => ({
  query: jest.fn(),
  pool: { connect: jest.fn() },
}));

// authenticate is a variable mock so individual tests can override req.user
// by re-assigning authenticate.mockImplementation before the request.
const mockAuthenticate = jest.fn((req, _res, next) => {
  req.user = { id: 'user-123', email: 'test@example.com', role: 'patient', is_active: true };
  next();
});

jest.mock('../../middleware/auth', () => ({
  get authenticate() { return mockAuthenticate; },
  authorize: (..._roles) => (_req, _res, next) => next(),
}));

jest.mock('../../middleware/validation', () => ({
  validate: () => (_req, _res, next) => next(),
  schemas: {},
}));

jest.mock('../../utils/fcm', () => ({
  sendPushToUser: jest.fn().mockResolvedValue(true),
}));

const { query, pool } = require('../../config/database');
const { sendPushToUser } = require('../../utils/fcm');

// ── Helpers ──────────────────────────────────────────────────────────────────

// Route module is loaded once (cached). Re-use across all describe blocks.
const appointmentsRouter = require('../../routes/appointments.routes');

function makeApp() {
  const app = express();
  app.use(express.json());
  app.set('io', { to: () => ({ emit: jest.fn() }) });
  app.use('/', appointmentsRouter);
  app.use((err, _req, res, _next) => res.status(500).json({ error: err.message }));
  return app;
}

// A pool client mock whose query() always resolves (so ROLLBACK.catch() never throws).
function makeMockClient() {
  return {
    query: jest.fn().mockResolvedValue({ rows: [] }),
    release: jest.fn(),
  };
}

let app;

beforeEach(() => {
  jest.clearAllMocks();
  // Restore default patient authenticate
  mockAuthenticate.mockImplementation((req, _res, next) => {
    req.user = { id: 'user-123', email: 'test@example.com', role: 'patient', is_active: true };
    next();
  });
  // Give module-level query a safe default so unexpected calls return rows:[]
  // rather than undefined (which would cause .rows access to throw).
  query.mockResolvedValue({ rows: [] });
  app = makeApp();
});

// ── POST /book ────────────────────────────────────────────────────────────────

describe('POST /book', () => {
  let mockClient;

  beforeEach(() => {
    mockClient = makeMockClient();
    pool.connect.mockResolvedValue(mockClient);
  });

  test('201 — books slot when no conflict', async () => {
    mockClient.query
      .mockResolvedValueOnce({ rows: [{ consultation_price: '100', currency: 'USD', first_name: 'Dr', last_name: 'Smith' }] }) // doctor
      .mockResolvedValueOnce({ rows: [] })                                                                                       // insurance
      .mockResolvedValueOnce({ rows: [] })                                                                                       // BEGIN
      .mockResolvedValueOnce({ rows: [] })                                                                                       // conflict check
      .mockResolvedValueOnce({ rows: [{ id: 'apt-1', confirmation_id: 'MED-ABC123' }] })                                        // INSERT appt
      .mockResolvedValueOnce({ rows: [] })                                                                                       // INSERT schedule_items
      .mockResolvedValueOnce({ rows: [] })                                                                                       // INSERT notifications
      .mockResolvedValueOnce({ rows: [] });                                                                                      // COMMIT

    const res = await request(app).post('/book').send({
      doctorId: 'doc-1',
      locationId: 'loc-1',
      appointmentDate: '2026-06-10',
      startTime: '09:00',
      appointmentType: 'Consultation',
      notes: 'test notes',
    });

    expect(res.status).toBe(201);
    expect(res.body).toMatchObject({ id: 'apt-1', confirmation_id: 'MED-ABC123' });
    expect(mockClient.release).toHaveBeenCalled();
  });

  test('409 — returns conflict when slot already booked', async () => {
    mockClient.query
      .mockResolvedValueOnce({ rows: [{ consultation_price: '100', currency: 'USD', first_name: 'Dr', last_name: 'Smith' }] })
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [{ id: 'existing' }] }); // conflict!

    const res = await request(app).post('/book').send({
      doctorId: 'doc-1',
      appointmentDate: '2026-06-10',
      startTime: '09:00',
    });

    expect(res.status).toBe(409);
    expect(res.body.error).toMatch(/already booked/i);
    const sqlCalls = mockClient.query.mock.calls.map(c => c[0]);
    expect(sqlCalls).toContain('ROLLBACK');
    expect(mockClient.release).toHaveBeenCalled();
  });

  test('404 — doctor not found', async () => {
    mockClient.query.mockResolvedValueOnce({ rows: [] }); // no doctor

    const res = await request(app).post('/book').send({
      doctorId: 'bad-doc',
      appointmentDate: '2026-06-10',
      startTime: '09:00',
    });

    expect(res.status).toBe(404);
    expect(res.body.error).toMatch(/doctor not found/i);
  });

  test('201 — applies 50% insurance coverage and fires push', async () => {
    mockClient.query
      .mockResolvedValueOnce({ rows: [{ consultation_price: '200', currency: 'USD', first_name: 'Jane', last_name: 'Doe' }] })
      .mockResolvedValueOnce({ rows: [{ coverage_percentage: 50 }] })
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [{ id: 'apt-2', confirmation_id: 'MED-XYZ' }] })
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [] });

    const res = await request(app).post('/book').send({
      doctorId: 'doc-2',
      appointmentDate: '2026-06-11',
      startTime: '10:00',
    });

    expect(res.status).toBe(201);
    expect(sendPushToUser).toHaveBeenCalledWith(
      'user-123', 'Appointment Confirmed', expect.stringContaining('2026-06-11'),
    );
  });

  test('500 — db INSERT error triggers ROLLBACK and propagates error', async () => {
    mockClient.query
      .mockResolvedValueOnce({ rows: [{ consultation_price: '100', currency: 'USD', first_name: 'A', last_name: 'B' }] })
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [] })
      .mockRejectedValueOnce(new Error('DB insert failed')); // INSERT throws
    // Subsequent ROLLBACK call uses the default mockResolvedValue({ rows: [] })

    const res = await request(app).post('/book').send({
      doctorId: 'doc-1',
      appointmentDate: '2026-06-10',
      startTime: '09:00',
    });

    expect(res.status).toBe(500);
    expect(res.body.error).toBe('DB insert failed');
    expect(mockClient.release).toHaveBeenCalled();
  });
});

// ── GET / ────────────────────────────────────────────────────────────────────

describe('GET /', () => {
  test('200 — patient gets own appointments', async () => {
    query.mockResolvedValueOnce({ rows: [{ id: 'apt-1', status: 'confirmed' }] });

    const res = await request(app).get('/');

    expect(res.status).toBe(200);
    expect(Array.isArray(res.body)).toBe(true);
    expect(res.body[0].id).toBe('apt-1');
  });

  test('200 — returns empty array when patient has no appointments', async () => {
    query.mockResolvedValueOnce({ rows: [] });

    const res = await request(app).get('/');

    expect(res.status).toBe(200);
    expect(res.body).toEqual([]);
  });

  test('200 — upcoming=true adds date filter and ASC order', async () => {
    query.mockResolvedValueOnce({ rows: [] });

    const res = await request(app).get('/?upcoming=true');

    expect(res.status).toBe(200);
    const [sql] = query.mock.calls[0];
    expect(sql).toMatch(/ORDER BY a\.appointment_date ASC/);
    expect(sql).toMatch(/CURRENT_DATE/);
  });

  test('200 — limit param is appended to query', async () => {
    query.mockResolvedValueOnce({ rows: [] });

    await request(app).get('/?limit=1');

    const [sql] = query.mock.calls[0];
    expect(sql).toMatch(/LIMIT/);
  });

  test('200 — doctor role queries by doctor_id', async () => {
    mockAuthenticate.mockImplementationOnce((req, _res, next) => {
      req.user = { id: 'doc-user', role: 'doctor', is_active: true };
      next();
    });

    query
      .mockResolvedValueOnce({ rows: [{ id: 'doc-1' }] })
      .mockResolvedValueOnce({ rows: [{ id: 'apt-1', status: 'confirmed' }] });

    const res = await request(app).get('/');

    expect(res.status).toBe(200);
    // First query targets the doctors table
    const firstSql = query.mock.calls[0][0];
    expect(firstSql).toMatch(/SELECT id FROM doctors/);
  });

  test('403 — doctor role but no doctor record', async () => {
    mockAuthenticate.mockImplementationOnce((req, _res, next) => {
      req.user = { id: 'doc-user', role: 'doctor', is_active: true };
      next();
    });

    query.mockResolvedValueOnce({ rows: [] }); // no doctor row

    const res = await request(app).get('/');

    expect(res.status).toBe(403);
  });

  test('500 — db error propagates via error handler', async () => {
    query.mockRejectedValueOnce(new Error('connection lost'));

    const res = await request(app).get('/');

    expect(res.status).toBe(500);
    expect(res.body.error).toBe('connection lost');
  });
});

// ── PUT /:id/status ───────────────────────────────────────────────────────────

describe('PUT /:id/status', () => {
  test('400 — rejects invalid status values without hitting DB', async () => {
    const res = await request(app).put('/apt-1/status').send({ status: 'deleted' });
    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/invalid status/i);
    expect(query).not.toHaveBeenCalled();
  });

  test('403 — user has no doctor record', async () => {
    query.mockResolvedValueOnce({ rows: [] }); // SELECT FROM doctors → empty

    const res = await request(app).put('/apt-1/status').send({ status: 'confirmed' });
    expect(res.status).toBe(403);
    expect(res.body.error).toMatch(/not a doctor/i);
  });

  test('404 — appointment not found or not owned by doctor', async () => {
    query
      .mockResolvedValueOnce({ rows: [{ id: 'doc-1' }] }) // doctor found
      .mockResolvedValueOnce({ rows: [] });                // UPDATE → no rows

    const res = await request(app).put('/apt-1/status').send({ status: 'no_show' });
    expect(res.status).toBe(404);
  });

  test('200 — valid status update returns updated appointment', async () => {
    query
      .mockResolvedValueOnce({ rows: [{ id: 'doc-1' }] })
      .mockResolvedValueOnce({ rows: [{ id: 'apt-1', status: 'completed' }] });

    const res = await request(app).put('/apt-1/status').send({ status: 'completed' });

    expect(res.status).toBe(200);
    expect(res.body).toMatchObject({ id: 'apt-1', status: 'completed' });
  });

  test('500 — db error propagates', async () => {
    query.mockRejectedValueOnce(new Error('lock timeout'));

    const res = await request(app).put('/apt-1/status').send({ status: 'confirmed' });
    expect(res.status).toBe(500);
  });
});

// ── PUT /:id/complete-visit ───────────────────────────────────────────────────

describe('PUT /:id/complete-visit', () => {
  let mockClient;

  beforeEach(() => {
    mockClient = makeMockClient();
    pool.connect.mockResolvedValue(mockClient);
  });

  // Queues 5 common DB calls: doctor lookup, appointment lookup, BEGIN, UPDATE completed, INSERT medical_histories
  function queueBase() {
    mockClient.query
      .mockResolvedValueOnce({ rows: [{ id: 'doc-1', user_id: 'user-123' }] })
      .mockResolvedValueOnce({ rows: [{ id: 'apt-1', patient_id: 'pat-1', appointment_date: '2026-06-10', doc_first: 'Jane', doc_last: 'Doe' }] })
      .mockResolvedValueOnce({ rows: [] })   // BEGIN
      .mockResolvedValueOnce({ rows: [] })   // UPDATE SET completed
      .mockResolvedValueOnce({ rows: [] });  // INSERT medical_histories
  }

  // Returns all SQL strings passed to mockClient.query
  function sqlCalls() {
    return mockClient.query.mock.calls.map(c => (typeof c[0] === 'string' ? c[0] : ''));
  }

  test('200 — nextAction=none: marks completed, writes medical_histories, no referral/reminder', async () => {
    queueBase();
    mockClient.query.mockResolvedValueOnce({ rows: [] }); // COMMIT

    const res = await request(app)
      .put('/apt-1/complete-visit')
      .send({ nextAction: 'none', diagnosis: 'Flu' });

    expect(res.status).toBe(200);
    expect(res.body).toMatchObject({ message: 'Visit completed', nextAction: 'none', referralId: null });
    expect(sendPushToUser).toHaveBeenCalledWith('pat-1', 'Visit Complete', expect.any(String));

    const calls = sqlCalls();
    expect(calls.some(s => s.includes('UPDATE appointments SET status'))).toBe(true);
    expect(calls.some(s => s.includes('INSERT INTO medical_histories'))).toBe(true);
    expect(calls.some(s => s.includes('INSERT INTO referrals'))).toBe(false);
    expect(calls.some(s => s.includes('INSERT INTO followup_reminders'))).toBe(false);
  });

  test('200 — nextAction=followup: writes medical_histories and followup_reminders row; referralId null', async () => {
    queueBase();
    mockClient.query
      .mockResolvedValueOnce({ rows: [] })   // INSERT followup_reminders
      .mockResolvedValueOnce({ rows: [] })   // INSERT notifications
      .mockResolvedValueOnce({ rows: [] });  // COMMIT

    const res = await request(app)
      .put('/apt-1/complete-visit')
      .send({ nextAction: 'followup' });

    expect(res.status).toBe(200);
    expect(res.body.nextAction).toBe('followup');
    expect(res.body.referralId).toBeNull();

    const calls = sqlCalls();
    expect(calls.some(s => s.includes('INSERT INTO medical_histories'))).toBe(true);
    expect(calls.some(s => s.includes('INSERT INTO followup_reminders'))).toBe(true);
    expect(calls.some(s => s.includes('INSERT INTO referrals'))).toBe(false);

    const reminderCall = mockClient.query.mock.calls.find(c =>
      typeof c[0] === 'string' && c[0].includes('INSERT INTO followup_reminders')
    );
    expect(reminderCall[1][0]).toBe('pat-1');        // patient_id
    expect(reminderCall[1][1]).toBe('apt-1');        // appointment_id
    expect(reminderCall[1][2]).toBeInstanceOf(Date); // fire_at ~7 days from now
  });

  test('200 — nextAction=lab: writes medical_histories, referrals(type=lab), lab_orders, and all lab_order_items', async () => {
    queueBase();
    mockClient.query
      .mockResolvedValueOnce({ rows: [{ id: 'ref-1' }] })   // INSERT referrals
      .mockResolvedValueOnce({ rows: [] })                   // UPDATE referrals SET to_lab_id
      .mockResolvedValueOnce({ rows: [{ id: 'order-1' }] }) // INSERT lab_orders
      .mockResolvedValueOnce({ rows: [] })                   // INSERT lab_order_items (CBC)
      .mockResolvedValueOnce({ rows: [] })                   // INSERT lab_order_items (Lipids)
      .mockResolvedValueOnce({ rows: [] })                   // INSERT notifications
      .mockResolvedValueOnce({ rows: [] });                  // COMMIT

    const res = await request(app)
      .put('/apt-1/complete-visit')
      .send({ nextAction: 'lab', labId: 'lab-1', tests: ['CBC', 'Lipids'], diagnosis: 'High cholesterol' });

    expect(res.status).toBe(200);
    expect(res.body.referralId).toBe('ref-1');
    expect(res.body.nextAction).toBe('lab');

    const calls = sqlCalls();
    expect(calls.some(s => s.includes('INSERT INTO medical_histories'))).toBe(true);
    expect(calls.some(s => s.includes('INSERT INTO referrals'))).toBe(true);
    expect(calls.some(s => s.includes('INSERT INTO lab_orders'))).toBe(true);
    expect(calls.some(s => s.includes('INSERT INTO followup_reminders'))).toBe(false);

    const referralCall = mockClient.query.mock.calls.find(c =>
      typeof c[0] === 'string' && c[0].includes('INSERT INTO referrals')
    );
    expect(referralCall[1][3]).toBe('lab'); // type param at index 3

    const itemCalls = mockClient.query.mock.calls.filter(c =>
      typeof c[0] === 'string' && c[0].includes('INSERT INTO lab_order_items')
    );
    expect(itemCalls).toHaveLength(2);
    expect(itemCalls.map(c => c[1][1])).toEqual(expect.arrayContaining(['CBC', 'Lipids']));
  });

  test('200 — nextAction=lab without labId: creates referral but skips lab_orders', async () => {
    queueBase();
    mockClient.query
      .mockResolvedValueOnce({ rows: [{ id: 'ref-2' }] }) // INSERT referrals
      .mockResolvedValueOnce({ rows: [] })                 // INSERT notifications
      .mockResolvedValueOnce({ rows: [] });                // COMMIT

    const res = await request(app)
      .put('/apt-1/complete-visit')
      .send({ nextAction: 'lab', tests: ['CBC'] });

    expect(res.status).toBe(200);
    expect(res.body.referralId).toBe('ref-2');

    const calls = sqlCalls();
    expect(calls.some(s => s.includes('INSERT INTO referrals'))).toBe(true);
    expect(calls.some(s => s.includes('INSERT INTO lab_orders'))).toBe(false);
    expect(calls.some(s => s.includes('INSERT INTO lab_order_items'))).toBe(false);
  });

  test('200 — nextAction=xray: writes medical_histories, referrals(type=xray); skips lab_orders', async () => {
    queueBase();
    mockClient.query
      .mockResolvedValueOnce({ rows: [{ id: 'ref-xray' }] }) // INSERT referrals
      .mockResolvedValueOnce({ rows: [] })                    // INSERT notifications
      .mockResolvedValueOnce({ rows: [] });                   // COMMIT

    const res = await request(app)
      .put('/apt-1/complete-visit')
      .send({ nextAction: 'xray', diagnosis: 'Chest pain' });

    expect(res.status).toBe(200);
    expect(res.body.referralId).toBe('ref-xray');
    expect(res.body.nextAction).toBe('xray');

    const calls = sqlCalls();
    expect(calls.some(s => s.includes('INSERT INTO medical_histories'))).toBe(true);
    expect(calls.some(s => s.includes('INSERT INTO referrals'))).toBe(true);
    expect(calls.some(s => s.includes('INSERT INTO lab_orders'))).toBe(false);
    expect(calls.some(s => s.includes('INSERT INTO followup_reminders'))).toBe(false);

    const referralCall = mockClient.query.mock.calls.find(c =>
      typeof c[0] === 'string' && c[0].includes('INSERT INTO referrals')
    );
    expect(referralCall[1][3]).toBe('xray'); // type param at index 3
  });

  test('403 — user is not a doctor; no DB writes beyond doctor lookup', async () => {
    mockClient.query.mockResolvedValueOnce({ rows: [] }); // no doctor row

    const res = await request(app).put('/apt-1/complete-visit').send({ nextAction: 'none' });

    expect(res.status).toBe(403);
    expect(sqlCalls().some(s => s.includes('INSERT INTO medical_histories'))).toBe(false);
  });

  test('404 — appointment not found', async () => {
    mockClient.query
      .mockResolvedValueOnce({ rows: [{ id: 'doc-1', user_id: 'user-123' }] })
      .mockResolvedValueOnce({ rows: [] }); // no appointment

    const res = await request(app).put('/apt-1/complete-visit').send({ nextAction: 'none' });

    expect(res.status).toBe(404);
    expect(mockClient.release).toHaveBeenCalled();
  });

  test('500 — db error during transaction triggers ROLLBACK and releases client', async () => {
    mockClient.query
      .mockResolvedValueOnce({ rows: [{ id: 'doc-1', user_id: 'user-123' }] })
      .mockResolvedValueOnce({ rows: [{ id: 'apt-1', patient_id: 'pat-1', appointment_date: '2026-06-10', doc_first: 'Jane', doc_last: 'Doe' }] })
      .mockResolvedValueOnce({ rows: [] })                    // BEGIN
      .mockRejectedValueOnce(new Error('DB write failed'));   // UPDATE throws

    const res = await request(app).put('/apt-1/complete-visit').send({ nextAction: 'none' });

    expect(res.status).toBe(500);
    expect(res.body.error).toBe('DB write failed');
    expect(sqlCalls()).toContain('ROLLBACK');
    expect(mockClient.release).toHaveBeenCalled();
  });
});

// ── PUT /referrals/:id/upload ─────────────────────────────────────────────────

describe('PUT /referrals/:id/upload', () => {
  test('200 — uploads result, inserts history, notifies patient', async () => {
    query
      .mockResolvedValueOnce({ rows: [{ patient_id: 'pat-1', type: 'lab' }] }) // UPDATE referrals
      .mockResolvedValueOnce({ rows: [] })  // INSERT notifications
      .mockResolvedValueOnce({ rows: [] }); // INSERT medical_histories

    const res = await request(app)
      .put('/referrals/ref-1/upload')
      .send({ resultsPayloadUrl: 'https://r2.example.com/result.pdf' });

    expect(res.status).toBe(200);
    expect(res.body).toMatchObject({ message: 'Results uploaded', referralId: 'ref-1' });
    expect(sendPushToUser).toHaveBeenCalledWith('pat-1', 'Test Results Ready', expect.any(String));
  });

  test('400 — missing resultsPayloadUrl', async () => {
    const res = await request(app).put('/referrals/ref-1/upload').send({});
    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/resultsPayloadUrl required/i);
    expect(query).not.toHaveBeenCalled();
  });

  test('404 — referral not found', async () => {
    query.mockResolvedValueOnce({ rows: [] }); // UPDATE returns empty → 404

    const res = await request(app)
      .put('/referrals/ref-1/upload')
      .send({ resultsPayloadUrl: 'https://r2.example.com/result.pdf' });

    expect(res.status).toBe(404);
    expect(res.body.error).toMatch(/referral not found/i);
  });

  test('500 — db error propagates', async () => {
    query.mockRejectedValueOnce(new Error('write error'));

    const res = await request(app)
      .put('/referrals/ref-1/upload')
      .send({ resultsPayloadUrl: 'https://r2.example.com/result.pdf' });

    expect(res.status).toBe(500);
  });
});

// ── PUT /:id/cancel ───────────────────────────────────────────────────────────

describe('PUT /:id/cancel', () => {
  test('200 — cancels appointment and fires push notification', async () => {
    query
      .mockResolvedValueOnce({ rows: [{ patient_id: 'pat-1' }] }) // ownership check
      .mockResolvedValueOnce({ rows: [] });                         // UPDATE SET cancelled

    const res = await request(app).put('/apt-1/cancel');

    expect(res.status).toBe(200);
    expect(res.body.message).toBe('Appointment cancelled');
    expect(sendPushToUser).toHaveBeenCalledWith('pat-1', 'Appointment Cancelled', expect.any(String));
  });

  test('404 — appointment not found or not owned', async () => {
    query.mockResolvedValueOnce({ rows: [] }); // ownership check → empty

    const res = await request(app).put('/apt-1/cancel');
    expect(res.status).toBe(404);
    expect(res.body.error).toMatch(/not found/i);
  });

  test('500 — db error propagates', async () => {
    query.mockRejectedValueOnce(new Error('db timeout'));

    const res = await request(app).put('/apt-1/cancel');
    expect(res.status).toBe(500);
  });
});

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
  validateQuery: () => (_req, _res, next) => next(),
  schemas: {},
}));

jest.mock('../../utils/fcm', () => ({
  sendPushToUser: jest.fn().mockResolvedValue(true),
}));

jest.mock('../../utils/realtime', () => ({
  emitToUser: jest.fn(),
}));

const { query, pool } = require('../../config/database');
const { sendPushToUser } = require('../../utils/fcm');
const { emitToUser } = require('../../utils/realtime');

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
  // Invalid-status 400s are enforced by validate(schemas.appointmentStatus) (Joi),
  // which is mocked here — so an invalid value reaches the handler and fails the doctor check.
  test('403 — invalid status passes mocked Joi validation and falls through to doctor lookup', async () => {
    query.mockResolvedValueOnce({ rows: [] }); // no doctor record
    const res = await request(app).put('/apt-1/status').send({ status: 'deleted' });
    expect(res.status).toBe(403);
    expect(res.body.error).toMatch(/not a doctor/i);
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
    expect(res.body.referralIds).toEqual([]);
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
      .mockResolvedValueOnce({ rows: [] })   // INSERT medical_histories (followup event)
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

    // The followup branch also writes a 'followup' medical_histories event so
    // the patient timeline surfaces it (mirrors referral/prescription paths).
    const mhCalls = mockClient.query.mock.calls.filter(c =>
      typeof c[0] === 'string' && c[0].includes('INSERT INTO medical_histories')
    );
    const followupMh = mhCalls.find(c => Array.isArray(c[1]) && c[1].includes('Follow-up recommended'));
    expect(followupMh).toBeDefined();
    expect(followupMh[1][0]).toBe('pat-1');                 // patient_id
    expect(followupMh[1][1]).toBeInstanceOf(Date);          // event_date = fire_at
    expect(followupMh[1][2]).toBe('apt-1');                 // appointment_id

    // The followup branch also materializes a real pending 'Follow-up' appointment
    // (start_time NULL) so it surfaces in the doctor's schedule/list.
    const apptInsert = mockClient.query.mock.calls.find(c =>
      typeof c[0] === 'string'
      && c[0].includes('INSERT INTO appointments')
      && c[0].includes("'pending', 'Follow-up'")
    );
    expect(apptInsert).toBeDefined();
    expect(apptInsert[0]).toMatch(/start_time/);
    expect(apptInsert[0]).toMatch(/NULL/);
    expect(apptInsert[1][0]).toBe('pat-1'); // patient_id
  });

  test('200 — nextAction=lab: writes medical_histories, referrals(type=lab), lab_orders, and all lab_order_items', async () => {
    queueBase();
    mockClient.query
      .mockResolvedValueOnce({ rows: [{ id: 'ref-1' }] })   // INSERT referrals
      .mockResolvedValueOnce({ rows: [{ id: 'lab-1' }] })   // SELECT labs (labId validation)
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
    expect(res.body.referralIds).toEqual(['ref-1']);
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

  test('200 — nextAction=lab with invalid labId: referral stays pending, no to_lab_id / lab_orders, visit still completes', async () => {
    queueBase();
    mockClient.query
      .mockResolvedValueOnce({ rows: [{ id: 'ref-bad' }] }) // INSERT referrals
      .mockResolvedValueOnce({ rows: [] })                   // SELECT labs → labId invalid
      .mockResolvedValueOnce({ rows: [] })                   // INSERT notifications
      .mockResolvedValueOnce({ rows: [] });                  // COMMIT

    const res = await request(app)
      .put('/apt-1/complete-visit')
      .send({ nextAction: 'lab', labId: 'ghost-lab', tests: ['CBC'] });

    expect(res.status).toBe(200);
    expect(res.body.referralId).toBe('ref-bad');

    const calls = sqlCalls();
    expect(calls.some(s => s.includes('UPDATE referrals SET to_lab_id'))).toBe(false);
    expect(calls.some(s => s.includes('INSERT INTO lab_orders'))).toBe(false);
    expect(calls).toContain('COMMIT');
  });

  test('200 — nextAction=xray with labId: assigns to_lab_id and creates XRAY lab_order', async () => {
    queueBase();
    mockClient.query
      .mockResolvedValueOnce({ rows: [{ id: 'ref-x1' }] })       // INSERT referrals
      .mockResolvedValueOnce({ rows: [{ id: 'lab-1' }] })        // SELECT labs (labId validation)
      .mockResolvedValueOnce({ rows: [] })                        // UPDATE referrals SET to_lab_id
      .mockResolvedValueOnce({ rows: [{ id: 'order-x1' }] })     // INSERT lab_orders
      .mockResolvedValueOnce({ rows: [] })                        // INSERT lab_order_items
      .mockResolvedValueOnce({ rows: [] })                        // INSERT notifications
      .mockResolvedValueOnce({ rows: [] });                       // COMMIT

    const res = await request(app)
      .put('/apt-1/complete-visit')
      .send({ nextAction: 'xray', labId: 'lab-1', tests: ['Chest X-Ray'] });

    expect(res.status).toBe(200);
    expect(res.body.referralId).toBe('ref-x1');

    const assignCall = mockClient.query.mock.calls.find(c =>
      typeof c[0] === 'string' && c[0].includes('UPDATE referrals SET to_lab_id')
    );
    expect(assignCall).toBeDefined();
    expect(assignCall[1]).toEqual(['lab-1', 'ref-x1']);

    const orderCall = mockClient.query.mock.calls.find(c =>
      typeof c[0] === 'string' && c[0].includes('INSERT INTO lab_orders')
    );
    expect(orderCall).toBeDefined();
    expect(orderCall[1][3]).toMatch(/^XRAY-/); // order_number param

    const referralCall = mockClient.query.mock.calls.find(c =>
      typeof c[0] === 'string' && c[0].includes('INSERT INTO referrals')
    );
    expect(referralCall[1][3]).toBe('xray');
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

  test('200 — referrals[lab,xray]: creates 2 referrals, 2 lab_orders, 2 referral medical_histories; referralIds length 2', async () => {
    queueBase();
    mockClient.query
      // referral #1 (lab)
      .mockResolvedValueOnce({ rows: [{ id: 'ref-A' }] })   // INSERT referrals
      .mockResolvedValueOnce({ rows: [{ id: 'lab-1' }] })   // SELECT labs
      .mockResolvedValueOnce({ rows: [] })                   // UPDATE referrals SET to_lab_id
      .mockResolvedValueOnce({ rows: [{ id: 'order-A' }] }) // INSERT lab_orders
      .mockResolvedValueOnce({ rows: [] })                   // INSERT lab_order_items (CBC)
      .mockResolvedValueOnce({ rows: [] })                   // INSERT medical_histories (referral #1)
      // referral #2 (xray)
      .mockResolvedValueOnce({ rows: [{ id: 'ref-B' }] })   // INSERT referrals
      .mockResolvedValueOnce({ rows: [{ id: 'lab-2' }] })   // SELECT labs
      .mockResolvedValueOnce({ rows: [] })                   // UPDATE referrals SET to_lab_id
      .mockResolvedValueOnce({ rows: [{ id: 'order-B' }] }) // INSERT lab_orders
      .mockResolvedValueOnce({ rows: [] })                   // INSERT lab_order_items (Chest X-Ray)
      .mockResolvedValueOnce({ rows: [] })                   // INSERT medical_histories (referral #2)
      .mockResolvedValueOnce({ rows: [] })                   // INSERT notifications
      .mockResolvedValueOnce({ rows: [] });                  // COMMIT

    const res = await request(app)
      .put('/apt-1/complete-visit')
      .send({
        diagnosis: 'Workup',
        referrals: [
          { type: 'lab', labId: 'lab-1', tests: ['CBC'] },
          { type: 'xray', labId: 'lab-2', tests: ['Chest X-Ray'] }
        ]
      });

    expect(res.status).toBe(200);
    expect(res.body.referralIds).toHaveLength(2);
    expect(res.body.referralIds).toEqual(['ref-A', 'ref-B']);
    expect(res.body.referralId).toBe('ref-A'); // back-compat: first id

    const refCalls = mockClient.query.mock.calls.filter(c =>
      typeof c[0] === 'string' && c[0].includes('INSERT INTO referrals')
    );
    expect(refCalls).toHaveLength(2);
    expect(refCalls[0][1][3]).toBe('lab');  // type param
    expect(refCalls[1][1][3]).toBe('xray');

    const orderCalls = mockClient.query.mock.calls.filter(c =>
      typeof c[0] === 'string' && c[0].includes('INSERT INTO lab_orders')
    );
    expect(orderCalls).toHaveLength(2);

    const refHistoryCalls = mockClient.query.mock.calls.filter(c =>
      typeof c[0] === 'string' && c[0].includes('INSERT INTO medical_histories') && c[0].includes("'referral'")
    );
    expect(refHistoryCalls).toHaveLength(2);

    // Single referral_result_ready emit for the whole set
    expect(emitToUser).toHaveBeenCalledWith(
      expect.anything(),
      'pat-1',
      'referral_result_ready',
      { appointmentId: 'apt-1', referralIds: ['ref-A', 'ref-B'] }
    );
    expect(sendPushToUser).toHaveBeenCalledWith('pat-1', 'Visit Complete', expect.stringContaining('2 referrals'));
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

  describe('Socket.IO event emission', () => {
    test('emits appointment_completed — nextAction=none', async () => {
      queueBase();
      mockClient.query.mockResolvedValueOnce({ rows: [] }); // COMMIT

      await request(app)
        .put('/apt-1/complete-visit')
        .send({ nextAction: 'none', diagnosis: 'Flu' });

      expect(emitToUser).toHaveBeenCalledWith(
        expect.anything(),
        'pat-1',
        'appointment_completed',
        { appointmentId: 'apt-1', nextAction: 'none' }
      );
    });

    test('emits appointment_completed — nextAction=followup', async () => {
      queueBase();
      mockClient.query
        .mockResolvedValueOnce({ rows: [] }) // INSERT followup_reminders
        .mockResolvedValueOnce({ rows: [] }) // INSERT notifications
        .mockResolvedValueOnce({ rows: [] }); // COMMIT

      await request(app)
        .put('/apt-1/complete-visit')
        .send({ nextAction: 'followup' });

      expect(emitToUser).toHaveBeenCalledWith(
        expect.anything(),
        'pat-1',
        'appointment_completed',
        { appointmentId: 'apt-1', nextAction: 'followup' }
      );
    });

    test('emits appointment_completed — nextAction=lab', async () => {
      queueBase();
      mockClient.query
        .mockResolvedValueOnce({ rows: [{ id: 'ref-1' }] }) // INSERT referrals
        .mockResolvedValueOnce({ rows: [] })                 // INSERT notifications
        .mockResolvedValueOnce({ rows: [] });                // COMMIT

      await request(app)
        .put('/apt-1/complete-visit')
        .send({ nextAction: 'lab', tests: ['CBC'] });

      expect(emitToUser).toHaveBeenCalledWith(
        expect.anything(),
        'pat-1',
        'appointment_completed',
        { appointmentId: 'apt-1', nextAction: 'lab' }
      );
    });
  });
});

// ── POST /:id/reschedule ──────────────────────────────────────────────────────

describe('POST /:id/reschedule', () => {
  let mockClient;

  beforeEach(() => {
    mockClient = makeMockClient();
    pool.connect.mockResolvedValue(mockClient);
  });

  // Queues the happy-path DB calls: appt lookup, BEGIN, conflict check (free),
  // UPDATE appointments, DELETE reminders, INSERT reminders, COMMIT.
  function queueReschedule() {
    mockClient.query
      .mockResolvedValueOnce({ rows: [{ id: 'apt-1', doctor_id: 'doc-1', status: 'confirmed' }] })
      .mockResolvedValueOnce({ rows: [] })  // BEGIN
      .mockResolvedValueOnce({ rows: [] })  // conflict check → slot free
      .mockResolvedValueOnce({ rows: [] })  // UPDATE appointments
      .mockResolvedValueOnce({ rows: [] })  // DELETE reminders
      .mockResolvedValueOnce({ rows: [] })  // INSERT reminders
      .mockResolvedValueOnce({ rows: [] }); // COMMIT
  }

  function findUpdateCall() {
    return mockClient.query.mock.calls.find(c =>
      typeof c[0] === 'string' && c[0].includes('UPDATE appointments SET appointment_date')
    );
  }

  test('200 — reschedule with notes persists notes via COALESCE param', async () => {
    queueReschedule();

    const res = await request(app)
      .post('/apt-1/reschedule')
      .send({ newDate: '2026-07-01', newTime: '11:00', notes: 'bring previous lab results' });

    expect(res.status).toBe(200);
    expect(res.body.message).toBe('Appointment rescheduled');

    const updateCall = findUpdateCall();
    expect(updateCall).toBeDefined();
    expect(updateCall[0]).toMatch(/notes = COALESCE\(\$4, notes\)/);
    expect(updateCall[1]).toEqual(['2026-07-01', '11:00', 'apt-1', 'bring previous lab results']);
  });

  test('200 — reschedule without notes passes null so existing notes are kept', async () => {
    queueReschedule();

    const res = await request(app)
      .post('/apt-1/reschedule')
      .send({ newDate: '2026-07-02', newTime: '14:00' });

    expect(res.status).toBe(200);

    const updateCall = findUpdateCall();
    expect(updateCall).toBeDefined();
    // null + COALESCE → existing notes value untouched
    expect(updateCall[1]).toEqual(['2026-07-02', '14:00', 'apt-1', null]);
  });

  test('400 — missing newDate/newTime', async () => {
    const res = await request(app).post('/apt-1/reschedule').send({ notes: 'x' });
    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/newDate and newTime required/i);
  });

  test('409 — slot conflict rolls back', async () => {
    mockClient.query
      .mockResolvedValueOnce({ rows: [{ id: 'apt-1', doctor_id: 'doc-1', status: 'confirmed' }] })
      .mockResolvedValueOnce({ rows: [] })                 // BEGIN
      .mockResolvedValueOnce({ rows: [{ id: 'taken' }] }); // conflict!

    const res = await request(app)
      .post('/apt-1/reschedule')
      .send({ newDate: '2026-07-01', newTime: '11:00', notes: 'should not persist' });

    expect(res.status).toBe(409);
    const calls = mockClient.query.mock.calls.map(c => (typeof c[0] === 'string' ? c[0] : ''));
    expect(calls).toContain('ROLLBACK');
    expect(findUpdateCall()).toBeUndefined();
    expect(mockClient.release).toHaveBeenCalled();
  });
});

// ── PUT /:id/set-time ─────────────────────────────────────────────────────────

describe('PUT /:id/set-time', () => {
  let mockClient;

  beforeEach(() => {
    mockClient = makeMockClient();
    pool.connect.mockResolvedValue(mockClient);
    // Default: authenticate as a doctor
    mockAuthenticate.mockImplementation((req, _res, next) => {
      req.user = { id: 'user-123', email: 'doc@example.com', role: 'doctor', is_active: true };
      next();
    });
  });

  function findUpdateCall() {
    return mockClient.query.mock.calls.find(c =>
      typeof c[0] === 'string' && c[0].includes('UPDATE appointments') && c[0].includes('SET start_time')
    );
  }

  test('200 — doctor sets start_time on own appointment, inserts reminders', async () => {
    mockClient.query
      .mockResolvedValueOnce({ rows: [{ id: 'doc-1' }] })                                        // doctors lookup
      .mockResolvedValueOnce({ rows: [{ id: 'apt-1', doctor_id: 'doc-1', patient_id: 'pat-1', appointment_date: '2026-07-01', status: 'pending' }] }) // appt lookup
      .mockResolvedValueOnce({ rows: [] })  // BEGIN
      .mockResolvedValueOnce({ rows: [] })  // conflict check → free
      .mockResolvedValueOnce({ rows: [{ id: 'apt-1', start_time: '10:00', status: 'pending' }] }) // UPDATE RETURNING
      .mockResolvedValueOnce({ rows: [] })  // DELETE reminders
      .mockResolvedValueOnce({ rows: [] })  // INSERT reminders
      .mockResolvedValueOnce({ rows: [] }); // COMMIT

    const res = await request(app)
      .put('/apt-1/set-time')
      .send({ startTime: '10:00' });

    expect(res.status).toBe(200);
    expect(res.body.start_time).toBe('10:00');
    const calls = mockClient.query.mock.calls.map(c => (typeof c[0] === 'string' ? c[0] : ''));
    expect(calls.some(s => s.includes('INSERT INTO appointment_reminders'))).toBe(true);
    expect(findUpdateCall()).toBeDefined();
    expect(emitToUser).toHaveBeenCalledWith(
      expect.anything(), 'pat-1', 'appointment_status_changed', expect.objectContaining({ id: 'apt-1' })
    );
  });

  test('409 — slot conflict rolls back, no UPDATE', async () => {
    mockClient.query
      .mockResolvedValueOnce({ rows: [{ id: 'doc-1' }] })                                        // doctors lookup
      .mockResolvedValueOnce({ rows: [{ id: 'apt-1', doctor_id: 'doc-1', patient_id: 'pat-1', appointment_date: '2026-07-01', status: 'pending' }] }) // appt lookup
      .mockResolvedValueOnce({ rows: [] })                  // BEGIN
      .mockResolvedValueOnce({ rows: [{ id: 'taken' }] });  // conflict!

    const res = await request(app)
      .put('/apt-1/set-time')
      .send({ startTime: '10:00' });

    expect(res.status).toBe(409);
    const calls = mockClient.query.mock.calls.map(c => (typeof c[0] === 'string' ? c[0] : ''));
    expect(calls).toContain('ROLLBACK');
    expect(findUpdateCall()).toBeUndefined();
    expect(mockClient.release).toHaveBeenCalled();
  });

  test('404 — doctor cannot set time on an appointment they do not own', async () => {
    mockClient.query
      .mockResolvedValueOnce({ rows: [{ id: 'doc-1' }] }) // doctors lookup
      .mockResolvedValueOnce({ rows: [] });               // appt lookup → not theirs

    const res = await request(app)
      .put('/apt-other/set-time')
      .send({ startTime: '10:00' });

    expect(res.status).toBe(404);
    expect(findUpdateCall()).toBeUndefined();
  });

  test('404 — staff: appointment must exist (no silent cross-clinic allow)', async () => {
    mockAuthenticate.mockImplementation((req, _res, next) => {
      req.user = { id: 'staff-1', email: 'staff@example.com', role: 'staff', is_active: true };
      next();
    });
    mockClient.query.mockResolvedValueOnce({ rows: [] }); // appt lookup → not found

    const res = await request(app)
      .put('/apt-x/set-time')
      .send({ startTime: '10:00' });

    expect(res.status).toBe(404);
    expect(findUpdateCall()).toBeUndefined();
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

  // Missing-resultsPayloadUrl 400s are enforced by validate(schemas.referralUpload) (Joi),
  // which is mocked here — so the empty body reaches the handler and the UPDATE matches no rows.
  test('404 — empty body passes mocked Joi validation; UPDATE matches no referral', async () => {
    query.mockResolvedValueOnce({ rows: [] }); // UPDATE returns no rows
    const res = await request(app).put('/referrals/ref-1/upload').send({});
    expect(res.status).toBe(404);
    expect(res.body.error).toMatch(/referral not found/i);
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

// ── POST /book — double-booking concurrency guard (load test) ─────────────────
//
// Verifies that the SELECT … FOR UPDATE pessimistic lock prevents multiple
// concurrent requests from booking the same slot.  Uses Promise.all to fire N
// requests simultaneously and asserts that exactly one succeeds (201) while the
// rest are rejected with 409.
//
// The mock simulates the PostgreSQL lock: the first pool client to reach the
// conflict-check query sees an empty result (slot free) and commits; every
// subsequent client sees an existing row (slot taken by the winner).

describe('POST /book — double-booking concurrency guard (load test)', () => {
  const SLOT = {
    doctorId: 'doc-load',
    locationId: 'loc-1',
    appointmentDate: '2026-07-15',
    startTime: '14:00',
    appointmentType: 'Consultation',
  };

  test('FOR UPDATE clause is present in conflict-check SQL', async () => {
    const client = makeMockClient();
    pool.connect.mockResolvedValue(client);

    client.query
      .mockResolvedValueOnce({ rows: [{ consultation_price: '100', currency: 'USD', first_name: 'Dr', last_name: 'Smith' }] })
      .mockResolvedValueOnce({ rows: [] })  // insurance
      .mockResolvedValueOnce({ rows: [] })  // BEGIN
      .mockResolvedValueOnce({ rows: [] })  // conflict check → slot free
      .mockResolvedValueOnce({ rows: [{ id: 'apt-lock', confirmation_id: 'MED-LOCK1' }] })
      .mockResolvedValueOnce({ rows: [] })  // schedule_items
      .mockResolvedValueOnce({ rows: [] })  // notifications
      .mockResolvedValueOnce({ rows: [] }); // COMMIT

    await request(app).post('/book').send(SLOT);

    const sqlCalls = client.query.mock.calls.map(c => (typeof c[0] === 'string' ? c[0] : ''));
    const lockQuery = sqlCalls.find(s => s.includes('FOR UPDATE'));
    expect(lockQuery).toBeDefined();
    expect(lockQuery).toMatch(/doctor_id/);
    expect(lockQuery).toMatch(/FOR UPDATE/);
  });

  test('10 concurrent requests for the same slot: exactly 1 succeeds, 9 conflict', async () => {
    const CONCURRENCY = 10;
    let firstBooked = false;

    pool.connect.mockImplementation(() => {
      const client = { query: jest.fn().mockResolvedValue({ rows: [] }), release: jest.fn() };

      client.query
        .mockResolvedValueOnce({ rows: [{ consultation_price: '100', currency: 'USD', first_name: 'Dr', last_name: 'Smith' }] })
        .mockResolvedValueOnce({ rows: [] })  // insurance
        .mockResolvedValueOnce({ rows: [] }); // BEGIN

      if (!firstBooked) {
        firstBooked = true;
        // First transaction wins: conflict check sees empty slot → inserts
        client.query
          .mockResolvedValueOnce({ rows: [] })  // conflict check → no conflict
          .mockResolvedValueOnce({ rows: [{ id: 'apt-c1', confirmation_id: 'MED-LOAD1' }] })
          .mockResolvedValueOnce({ rows: [] })  // schedule_items
          .mockResolvedValueOnce({ rows: [] })  // notifications
          .mockResolvedValueOnce({ rows: [] }); // COMMIT
      } else {
        // Subsequent transactions: conflict check sees the winning row → 409
        client.query.mockResolvedValueOnce({ rows: [{ id: 'apt-c1' }] });
        // ROLLBACK resolved by default mockResolvedValue above
      }

      return Promise.resolve(client);
    });

    const responses = await Promise.all(
      Array.from({ length: CONCURRENCY }, () =>
        request(app).post('/book').send(SLOT)
      )
    );

    const statuses = responses.map(r => r.status);
    expect(statuses.filter(s => s === 201)).toHaveLength(1);
    expect(statuses.filter(s => s === 409)).toHaveLength(CONCURRENCY - 1);
  });

  test('all N pool connections released after concurrent load regardless of outcome', async () => {
    const CONCURRENCY = 8;
    const clients = [];

    pool.connect.mockImplementation(() => {
      const client = { query: jest.fn().mockResolvedValue({ rows: [] }), release: jest.fn() };
      clients.push(client);

      client.query
        .mockResolvedValueOnce({ rows: [{ consultation_price: '50', currency: 'USD', first_name: 'A', last_name: 'B' }] })
        .mockResolvedValueOnce({ rows: [] })  // insurance
        .mockResolvedValueOnce({ rows: [] })  // BEGIN
        .mockResolvedValueOnce({ rows: [{ id: 'apt-existing' }] }); // always conflict → 409
      // ROLLBACK resolved by default mockResolvedValue

      return Promise.resolve(client);
    });

    await Promise.all(
      Array.from({ length: CONCURRENCY }, () =>
        request(app).post('/book').send(SLOT)
      )
    );

    expect(clients).toHaveLength(CONCURRENCY);
    clients.forEach(c => expect(c.release).toHaveBeenCalledTimes(1));
  });

  test('transaction is rolled back on every failed concurrent attempt', async () => {
    const CONCURRENCY = 5;
    const clients = [];

    pool.connect.mockImplementation(() => {
      const client = { query: jest.fn().mockResolvedValue({ rows: [] }), release: jest.fn() };
      clients.push(client);

      client.query
        .mockResolvedValueOnce({ rows: [{ consultation_price: '80', currency: 'USD', first_name: 'X', last_name: 'Y' }] })
        .mockResolvedValueOnce({ rows: [] })  // insurance
        .mockResolvedValueOnce({ rows: [] })  // BEGIN
        .mockResolvedValueOnce({ rows: [{ id: 'taken' }] }); // always conflict

      return Promise.resolve(client);
    });

    const responses = await Promise.all(
      Array.from({ length: CONCURRENCY }, () =>
        request(app).post('/book').send(SLOT)
      )
    );

    responses.forEach(r => expect(r.status).toBe(409));

    clients.forEach(c => {
      const sqlCalls = c.query.mock.calls.map(call => (typeof call[0] === 'string' ? call[0] : ''));
      expect(sqlCalls).toContain('ROLLBACK');
    });
  });
});

// ── PUT /:id/complete-visit — appointment_completed dual-channel delivery ─────
//
// Verifies that completing a visit fires BOTH Socket.IO (appointment_completed)
// and FCM (sendPushToUser) to the patient, and that the event name is the
// specific 'appointment_completed' — NOT the generic 'notification' event emitted
// by POST /book.
//
// emitToUser is mocked at module level so assertions go directly against
// the mock function rather than a captured io.to().emit() spy.

describe("PUT /:id/complete-visit — appointment_completed event (Socket.IO + FCM)", () => {
  let mockClient;

  beforeEach(() => {
    mockClient = makeMockClient();
    pool.connect.mockResolvedValue(mockClient);
  });

  function queueNone() {
    mockClient.query
      .mockResolvedValueOnce({ rows: [{ id: 'doc-1', user_id: 'user-123' }] })
      .mockResolvedValueOnce({ rows: [{ id: 'apt-1', patient_id: 'pat-1', appointment_date: '2026-06-10', doc_first: 'Jane', doc_last: 'Doe' }] })
      .mockResolvedValueOnce({ rows: [] })  // BEGIN
      .mockResolvedValueOnce({ rows: [] })  // UPDATE appointments SET status='completed'
      .mockResolvedValueOnce({ rows: [] })  // INSERT medical_histories
      .mockResolvedValueOnce({ rows: [] }); // COMMIT
  }

  test('event name is appointment_completed — NOT the generic notification event from POST /book', async () => {
    queueNone();

    const res = await request(app)
      .put('/apt-1/complete-visit')
      .send({ nextAction: 'none' });

    expect(res.status).toBe(200);
    expect(emitToUser).toHaveBeenCalledWith(
      expect.anything(), 'pat-1', 'appointment_completed', expect.any(Object)
    );
    expect(emitToUser).not.toHaveBeenCalledWith(
      expect.anything(), expect.anything(), 'notification', expect.anything()
    );
  });

  test('dual-channel: emitToUser(appointment_completed) + sendPushToUser both fire (nextAction=none)', async () => {
    queueNone();

    await request(app)
      .put('/apt-1/complete-visit')
      .send({ nextAction: 'none' });

    expect(emitToUser).toHaveBeenCalledWith(
      expect.anything(), 'pat-1', 'appointment_completed',
      { appointmentId: 'apt-1', nextAction: 'none' }
    );
    expect(sendPushToUser).toHaveBeenCalledWith('pat-1', 'Visit Complete', 'Your visit is complete.');
  });

  test('dual-channel: emitToUser(appointment_completed) + sendPushToUser both fire (nextAction=followup)', async () => {
    mockClient.query
      .mockResolvedValueOnce({ rows: [{ id: 'doc-1', user_id: 'user-123' }] })
      .mockResolvedValueOnce({ rows: [{ id: 'apt-1', patient_id: 'pat-1', appointment_date: '2026-06-10', doc_first: 'Jane', doc_last: 'Doe' }] })
      .mockResolvedValueOnce({ rows: [] })  // BEGIN
      .mockResolvedValueOnce({ rows: [] })  // UPDATE appointments
      .mockResolvedValueOnce({ rows: [] })  // INSERT medical_histories
      .mockResolvedValueOnce({ rows: [] })  // INSERT followup_reminders
      .mockResolvedValueOnce({ rows: [] })  // INSERT notifications
      .mockResolvedValueOnce({ rows: [] }); // COMMIT

    await request(app)
      .put('/apt-1/complete-visit')
      .send({ nextAction: 'followup' });

    expect(emitToUser).toHaveBeenCalledWith(
      expect.anything(), 'pat-1', 'appointment_completed',
      { appointmentId: 'apt-1', nextAction: 'followup' }
    );
    expect(sendPushToUser).toHaveBeenCalledWith(
      'pat-1', 'Visit Complete', 'Your doctor recommends a follow-up consultation.'
    );
  });

  test('dual-channel: emitToUser(appointment_completed) + sendPushToUser both fire (nextAction=lab)', async () => {
    mockClient.query
      .mockResolvedValueOnce({ rows: [{ id: 'doc-1', user_id: 'user-123' }] })
      .mockResolvedValueOnce({ rows: [{ id: 'apt-1', patient_id: 'pat-1', appointment_date: '2026-06-10', doc_first: 'Jane', doc_last: 'Doe' }] })
      .mockResolvedValueOnce({ rows: [] })                // BEGIN
      .mockResolvedValueOnce({ rows: [] })                // UPDATE appointments
      .mockResolvedValueOnce({ rows: [] })                // INSERT medical_histories
      .mockResolvedValueOnce({ rows: [{ id: 'ref-1' }] }) // INSERT referrals
      .mockResolvedValueOnce({ rows: [] })                // INSERT notifications
      .mockResolvedValueOnce({ rows: [] });               // COMMIT

    await request(app)
      .put('/apt-1/complete-visit')
      .send({ nextAction: 'lab' });

    expect(emitToUser).toHaveBeenCalledWith(
      expect.anything(), 'pat-1', 'appointment_completed',
      { appointmentId: 'apt-1', nextAction: 'lab' }
    );
    expect(sendPushToUser).toHaveBeenCalledWith(
      'pat-1', 'Visit Complete', 'Lab referral issued — please schedule your test.'
    );
  });

  test('dual-channel: emitToUser(appointment_completed) + sendPushToUser both fire (nextAction=xray)', async () => {
    mockClient.query
      .mockResolvedValueOnce({ rows: [{ id: 'doc-1', user_id: 'user-123' }] })
      .mockResolvedValueOnce({ rows: [{ id: 'apt-1', patient_id: 'pat-1', appointment_date: '2026-06-10', doc_first: 'Jane', doc_last: 'Doe' }] })
      .mockResolvedValueOnce({ rows: [] })                  // BEGIN
      .mockResolvedValueOnce({ rows: [] })                  // UPDATE appointments
      .mockResolvedValueOnce({ rows: [] })                  // INSERT medical_histories
      .mockResolvedValueOnce({ rows: [{ id: 'ref-xray' }] }) // INSERT referrals
      .mockResolvedValueOnce({ rows: [] })                  // INSERT notifications
      .mockResolvedValueOnce({ rows: [] });                 // COMMIT

    await request(app)
      .put('/apt-1/complete-visit')
      .send({ nextAction: 'xray' });

    expect(emitToUser).toHaveBeenCalledWith(
      expect.anything(), 'pat-1', 'appointment_completed',
      { appointmentId: 'apt-1', nextAction: 'xray' }
    );
    expect(sendPushToUser).toHaveBeenCalledWith(
      'pat-1', 'Visit Complete', 'X-Ray referral issued — please schedule your scan.'
    );
  });

  test('neither emitToUser nor sendPushToUser fire when appointment not found (404)', async () => {
    mockClient.query
      .mockResolvedValueOnce({ rows: [{ id: 'doc-1', user_id: 'user-123' }] })
      .mockResolvedValueOnce({ rows: [] }); // appointment lookup → not found

    const res = await request(app)
      .put('/apt-1/complete-visit')
      .send({ nextAction: 'none' });

    expect(res.status).toBe(404);
    expect(emitToUser).not.toHaveBeenCalled();
    expect(sendPushToUser).not.toHaveBeenCalled();
  });

  test('neither emitToUser nor sendPushToUser fire when not a doctor (403)', async () => {
    mockClient.query.mockResolvedValueOnce({ rows: [] }); // doctor lookup → empty

    const res = await request(app)
      .put('/apt-1/complete-visit')
      .send({ nextAction: 'none' });

    expect(res.status).toBe(403);
    expect(emitToUser).not.toHaveBeenCalled();
    expect(sendPushToUser).not.toHaveBeenCalled();
  });
});

// ── PUT /:id/complete-visit — prescriptions persistence ──────────────────────
//
// When medications[] is non-empty the handler writes, inside the same txn:
//   • one prescriptions header row
//   • one prescription_items row per drug
//   • one patient-linked medications row per drug (with price)
//   • one medical_histories 'prescription' event
// (validation is mocked in this file, so the Joi medications schema itself is
//  covered in validation.test.js.)

describe('PUT /:id/complete-visit — prescriptions persistence', () => {
  let mockClient;

  beforeEach(() => {
    mockClient = makeMockClient();
    pool.connect.mockResolvedValue(mockClient);
  });

  // doctor lookup, appointment lookup, BEGIN, UPDATE completed, INSERT medical_histories
  function queueBase() {
    mockClient.query
      .mockResolvedValueOnce({ rows: [{ id: 'doc-1', user_id: 'user-123' }] })
      .mockResolvedValueOnce({ rows: [{ id: 'apt-1', patient_id: 'pat-1', appointment_date: '2026-06-10', doc_first: 'Jane', doc_last: 'Doe' }] })
      .mockResolvedValueOnce({ rows: [] })   // BEGIN
      .mockResolvedValueOnce({ rows: [] })   // UPDATE SET completed
      .mockResolvedValueOnce({ rows: [] });  // INSERT medical_histories (appointment)
  }

  function callsMatching(re) {
    return mockClient.query.mock.calls.filter(c => typeof c[0] === 'string' && re.test(c[0]));
  }

  test('200 — persists prescriptions + items + medications + prescription history event', async () => {
    queueBase();
    mockClient.query
      .mockResolvedValueOnce({ rows: [{ id: 'rx-1' }] }) // INSERT prescriptions
      .mockResolvedValueOnce({ rows: [] })               // INSERT prescription_items #1
      .mockResolvedValueOnce({ rows: [] })               // INSERT medications #1
      .mockResolvedValueOnce({ rows: [] })               // INSERT prescription_items #2
      .mockResolvedValueOnce({ rows: [] })               // INSERT medications #2
      .mockResolvedValueOnce({ rows: [] })               // INSERT medical_histories (prescription)
      .mockResolvedValueOnce({ rows: [] })               // INSERT notifications
      .mockResolvedValueOnce({ rows: [] });              // COMMIT

    const res = await request(app)
      .put('/apt-1/complete-visit')
      .send({
        nextAction: 'none',
        diagnosis: 'Hypertension',
        medications: [
          { name: 'Amlodipine', dosage: '5mg', frequency: 'Once daily', duration: '30 days', instructions: 'Morning', price: 12.5 },
          { name: 'Lisinopril', dosage: '10mg', frequency: 'Once daily', duration: '30 days', instructions: 'Evening', price: 8 },
        ],
      });

    expect(res.status).toBe(200);
    expect(res.body.prescriptionId).toBe('rx-1');

    const rxHeader = callsMatching(/INSERT INTO prescriptions/);
    const rxItems = callsMatching(/INSERT INTO prescription_items/);
    const meds = callsMatching(/INSERT INTO medications/);
    // event_type 'prescription' is a literal in the SQL, not a param
    const rxHistory = callsMatching(/INSERT INTO medical_histories[\s\S]*'prescription'/);

    expect(rxHeader).toHaveLength(1);
    // prescriptions(appointment_id, patient_id, doctor_id, diagnosis, notes)
    expect(rxHeader[0][1]).toEqual(['apt-1', 'pat-1', 'doc-1', 'Hypertension', null]);
    expect(rxItems).toHaveLength(2);
    // prescription_items(prescription_id, medication_name, dosage, frequency, duration, instructions)
    expect(rxItems[0][1]).toEqual(['rx-1', 'Amlodipine', '5mg', 'Once daily', '30 days', 'Morning']);
    expect(meds).toHaveLength(2);
    // medications(patient_id, name, dosage, frequency, prescribing_doctor, price)
    expect(meds[0][1][0]).toBe('pat-1');
    expect(meds[0][1][1]).toBe('Amlodipine');
    expect(meds[0][1][5]).toBe(12.5);
    expect(rxHistory).toHaveLength(1);

    const sqlCalls = mockClient.query.mock.calls.map(c => (typeof c[0] === 'string' ? c[0] : ''));
    expect(sqlCalls).toContain('COMMIT');
    expect(sqlCalls).not.toContain('ROLLBACK');
  });

  test('200 — defaults medications[].price to 0 when omitted', async () => {
    queueBase();
    mockClient.query
      .mockResolvedValueOnce({ rows: [{ id: 'rx-2' }] }) // INSERT prescriptions
      .mockResolvedValueOnce({ rows: [] })               // INSERT prescription_items
      .mockResolvedValueOnce({ rows: [] })               // INSERT medications
      .mockResolvedValueOnce({ rows: [] })               // INSERT medical_histories
      .mockResolvedValueOnce({ rows: [] })               // INSERT notifications
      .mockResolvedValueOnce({ rows: [] });              // COMMIT

    const res = await request(app)
      .put('/apt-1/complete-visit')
      .send({ diagnosis: 'Flu', medications: [{ name: 'Paracetamol' }] });

    expect(res.status).toBe(200);
    const meds = callsMatching(/INSERT INTO medications/);
    expect(meds).toHaveLength(1);
    expect(meds[0][1][5]).toBe(0); // price defaulted
  });

  test('200 — no prescription rows written when medications omitted', async () => {
    queueBase();
    mockClient.query.mockResolvedValueOnce({ rows: [] }); // COMMIT

    const res = await request(app)
      .put('/apt-1/complete-visit')
      .send({ nextAction: 'none', diagnosis: 'Checkup' });

    expect(res.status).toBe(200);
    expect(res.body.prescriptionId).toBeNull();
    expect(callsMatching(/INSERT INTO prescriptions/)).toHaveLength(0);
    expect(callsMatching(/INSERT INTO prescription_items/)).toHaveLength(0);
  });

  test('500 — db error mid-prescription triggers ROLLBACK', async () => {
    queueBase();
    mockClient.query
      .mockResolvedValueOnce({ rows: [{ id: 'rx-err' }] })       // INSERT prescriptions
      .mockRejectedValueOnce(new Error('items insert failed'));  // INSERT prescription_items throws

    const res = await request(app)
      .put('/apt-1/complete-visit')
      .send({ diagnosis: 'X', medications: [{ name: 'DrugA' }] });

    expect(res.status).toBe(500);
    const sqlCalls = mockClient.query.mock.calls.map(c => (typeof c[0] === 'string' ? c[0] : ''));
    expect(sqlCalls).toContain('ROLLBACK');
    expect(mockClient.release).toHaveBeenCalled();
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

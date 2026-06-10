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

// Passthrough validation (incl. validateQuery) — same fix pattern as
// appointments.test.js so schemas.X being referenced never throws.
jest.mock('../../middleware/validation', () => ({
  validate: () => (_req, _res, next) => next(),
  validateQuery: () => (_req, _res, next) => next(),
  schemas: {},
}));

const { query, pool } = require('../../config/database');

// ── App factory ──────────────────────────────────────────────────────────────

function makeApp() {
  const app = express();
  app.use(express.json());
  app.use('/', require('../../routes/medical-history.routes'));
  app.use((err, _req, res, _next) => res.status(500).json({ error: err.message }));
  return app;
}

// Fresh transaction client per test for the destination endpoint
function makeClient() {
  return { query: jest.fn().mockResolvedValue({ rows: [] }), release: jest.fn() };
}

// ── Tests ────────────────────────────────────────────────────────────────────

describe('GET / — medical history (paginated)', () => {
  let app;

  beforeEach(() => {
    jest.clearAllMocks();
    app = makeApp();
  });

  test('200 — returns paginated envelope with history events', async () => {
    query
      .mockResolvedValueOnce({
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
      })
      .mockResolvedValueOnce({ rows: [{ count: '2' }] });

    const res = await request(app).get('/');

    expect(res.status).toBe(200);
    expect(Array.isArray(res.body.data)).toBe(true);
    expect(res.body.data).toHaveLength(2);
    expect(res.body.total).toBe(2);
    expect(res.body.page).toBe(1);
    expect(res.body.data[0]).toMatchObject({
      id: 'mh-1',
      event_type: 'appointment',
      doctor_name: 'Dr. Jane Doe',
    });
  });

  test('200 — returns empty data array when no history exists', async () => {
    query
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [{ count: '0' }] });

    const res = await request(app).get('/');

    expect(res.status).toBe(200);
    expect(res.body.data).toEqual([]);
    expect(res.body.total).toBe(0);
  });

  test('queries medical_histories with correct patient_id, ordered DESC', async () => {
    query
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [{ count: '0' }] });

    await request(app).get('/');

    expect(query).toHaveBeenCalledTimes(2);
    const [sql, params] = query.mock.calls[0];
    expect(sql).toMatch(/FROM medical_histories/);
    expect(sql).toMatch(/patient_id = \$1/);
    expect(sql).toMatch(/ORDER BY event_date DESC/);
    expect(params[0]).toBe('user-123');
  });

  test('pagination params are clamped (limit max 100)', async () => {
    query
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [{ count: '0' }] });

    const res = await request(app).get('/?limit=500&page=2');

    expect(res.status).toBe(200);
    expect(res.body.limit).toBe(100);
    expect(res.body.page).toBe(2);
    const [, params] = query.mock.calls[0];
    expect(params[1]).toBe(100); // limit
    expect(params[2]).toBe(100); // offset = (2-1) * 100
  });

  test('500 — db error returns JSON error', async () => {
    query.mockRejectedValue(new Error('DB error'));

    const res = await request(app).get('/');

    expect(res.status).toBe(500);
    expect(res.headers['content-type']).toMatch(/application\/json/);
    expect(res.body).toMatchObject({ error: 'DB error' });
  });
});

describe('GET /grouped — categorized records', () => {
  let app;

  beforeEach(() => {
    jest.clearAllMocks();
    app = makeApp();
  });

  function mockGrouped({ prescriptions = [], labResults = [], pendingReferrals = [] } = {}) {
    // Promise.all order in route: prescriptions, labResults, pendingReferrals
    query
      .mockResolvedValueOnce({ rows: prescriptions })
      .mockResolvedValueOnce({ rows: labResults })
      .mockResolvedValueOnce({ rows: pendingReferrals });
  }

  test('200 — pendingReferrals include to_lab_id, lab_city and aggregated tests', async () => {
    mockGrouped({
      pendingReferrals: [{
        id: 'ref-1',
        reason: 'CBC workup',
        urgency: 'normal',
        type: 'lab',
        status: 'pending',
        to_lab_id: 'lab-9',
        date: '10 Jun 2026',
        created_at: '2026-06-10T00:00:00Z',
        doctor_name: 'Dr. Adam Smith',
        lab_name: 'City Lab',
        lab_city: 'Cairo',
        tests: ['CBC', 'Lipid Panel'],
      }],
    });

    const res = await request(app).get('/grouped');

    expect(res.status).toBe(200);
    const ref = res.body.pendingReferrals[0];
    expect(ref.to_lab_id).toBe('lab-9');
    expect(ref.lab_city).toBe('Cairo');
    expect(ref.tests).toEqual(['CBC', 'Lipid Panel']);
  });

  test('pendingReferrals SQL aggregates lab_order_items via referral_id link', async () => {
    mockGrouped();

    await request(app).get('/grouped');

    const referralsSql = query.mock.calls[2][0];
    expect(referralsSql).toMatch(/r\.to_lab_id/);
    expect(referralsSql).toMatch(/l\.city AS lab_city/);
    expect(referralsSql).toMatch(/LEFT JOIN lab_orders lo\s+ON lo\.referral_id = r\.id/);
    expect(referralsSql).toMatch(/LEFT JOIN lab_order_items loi ON loi\.order_id = lo\.id/);
    expect(referralsSql).toMatch(/json_agg\(loi\.test_name ORDER BY loi\.test_name\)/);
    expect(referralsSql).toMatch(/GROUP BY r\.id/);
  });

  test('200 — legacy referrals without linked orders still return (tests null)', async () => {
    mockGrouped({
      pendingReferrals: [{
        id: 'ref-old',
        reason: 'Old referral',
        urgency: 'normal',
        type: 'xray',
        status: 'pending',
        to_lab_id: null,
        date: '01 Jan 2026',
        created_at: '2026-01-01T00:00:00Z',
        doctor_name: 'Dr. B',
        lab_name: null,
        lab_city: null,
        tests: null,
      }],
    });

    const res = await request(app).get('/grouped');

    expect(res.status).toBe(200);
    expect(res.body.pendingReferrals[0].tests).toBeNull();
  });

  test('200 — prescriptions include aggregated items', async () => {
    mockGrouped({
      prescriptions: [{
        id: 'rx-1',
        diagnosis: 'Flu',
        symptoms: null,
        notes: null,
        date: '10 Jun 2026',
        prescribed_at: '2026-06-10T00:00:00Z',
        doctor_name: 'Dr. Jane Doe',
        items: [{ name: 'Aspirin', dosage: '100mg', frequency: 'daily', duration: '7 days', instructions: null }],
      }],
    });

    const res = await request(app).get('/grouped');

    expect(res.status).toBe(200);
    expect(res.body.prescriptions[0].items).toHaveLength(1);
    expect(res.body.prescriptions[0].items[0].name).toBe('Aspirin');

    const rxSql = query.mock.calls[0][0];
    expect(rxSql).toMatch(/LEFT JOIN prescription_items pi ON pi\.prescription_id = p\.id/);
    expect(rxSql).toMatch(/json_build_object\(\s*'name', pi\.medication_name/);
    expect(rxSql).toMatch(/GROUP BY p\.id/);
  });
});

describe('PUT /referrals/:id/destination — patient lab reassignment', () => {
  let app;
  let client;

  const REF_ID = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
  const LAB_ID = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';

  const pendingReferral = {
    id: REF_ID,
    status: 'pending',
    type: 'lab',
    from_doctor_id: 'doc-1',
    reason: 'CBC workup',
    notes: 'fasting required',
  };

  beforeEach(() => {
    jest.clearAllMocks();
    client = makeClient();
    pool.connect.mockResolvedValue(client);
    query.mockResolvedValue({ rows: [] }); // audit insert
    app = makeApp();
  });

  test('200 — happy path updates referrals and pending lab_orders', async () => {
    client.query
      .mockResolvedValueOnce({ rows: [pendingReferral] })           // SELECT referral
      .mockResolvedValueOnce({ rows: [{ id: LAB_ID, name: 'City Lab' }] }) // SELECT lab
      .mockResolvedValueOnce({})                                     // BEGIN
      .mockResolvedValueOnce({ rows: [] })                           // UPDATE referrals
      .mockResolvedValueOnce({ rows: [{ id: 'lo-1' }] })             // UPDATE lab_orders
      .mockResolvedValueOnce({});                                    // COMMIT

    const res = await request(app)
      .put(`/referrals/${REF_ID}/destination`)
      .send({ labId: LAB_ID });

    expect(res.status).toBe(200);
    expect(res.body).toEqual({
      message: 'Referral destination updated',
      labId: LAB_ID,
      labName: 'City Lab',
    });

    const calls = client.query.mock.calls.map(c => c[0]);
    expect(calls.some(sql => /UPDATE referrals SET to_lab_id = \$1/.test(sql))).toBe(true);
    expect(calls.some(sql => /UPDATE lab_orders SET lab_id = \$1/.test(sql))).toBe(true);
    expect(calls).toContain('BEGIN');
    expect(calls).toContain('COMMIT');

    // ownership enforced in referral lookup
    const refLookup = client.query.mock.calls[0];
    expect(refLookup[0]).toMatch(/patient_id = \$2/);
    expect(refLookup[1]).toEqual([REF_ID, 'user-123']);

    // PHI modification is audited
    const auditCall = query.mock.calls.find(c => /INSERT INTO audit_logs/.test(c[0]));
    expect(auditCall).toBeDefined();
    expect(auditCall[1][1]).toBe('update_referral_destination');
    expect(auditCall[1][2]).toBe('referrals');

    expect(client.release).toHaveBeenCalled();
  });

  test('200 — creates a lab order when referral has no pending order (legacy)', async () => {
    client.query
      .mockResolvedValueOnce({ rows: [{ ...pendingReferral, type: 'xray', notes: null }] }) // SELECT referral
      .mockResolvedValueOnce({ rows: [{ id: LAB_ID, name: 'Radiology One' }] })             // SELECT lab
      .mockResolvedValueOnce({})                  // BEGIN
      .mockResolvedValueOnce({ rows: [] })        // UPDATE referrals
      .mockResolvedValueOnce({ rows: [] })        // UPDATE lab_orders — none matched
      .mockResolvedValueOnce({ rows: [] })        // INSERT lab_orders
      .mockResolvedValueOnce({});                 // COMMIT

    const res = await request(app)
      .put(`/referrals/${REF_ID}/destination`)
      .send({ labId: LAB_ID });

    expect(res.status).toBe(200);
    const insertCall = client.query.mock.calls.find(c => /INSERT INTO lab_orders/.test(c[0]));
    expect(insertCall).toBeDefined();
    const [insertSql, insertParams] = insertCall;
    expect(insertSql).toMatch(/referral_id/);
    expect(insertParams[0]).toBe('user-123');          // patient_id
    expect(insertParams[1]).toBe(LAB_ID);              // lab_id
    expect(insertParams[2]).toBe('doc-1');             // referring_doctor_id
    expect(insertParams[3]).toMatch(/^XRAY-/);         // order_number prefix by type
    expect(insertParams[5]).toBe(REF_ID);              // referral_id
  });

  test('404 — referral not owned by caller (no existence leak)', async () => {
    client.query.mockResolvedValueOnce({ rows: [] }); // SELECT referral (owner mismatch)

    const res = await request(app)
      .put(`/referrals/${REF_ID}/destination`)
      .send({ labId: LAB_ID });

    expect(res.status).toBe(404);
    expect(res.body.error).toBe('Referral not found');
    const calls = client.query.mock.calls.map(c => c[0]);
    expect(calls).not.toContain('BEGIN');
    expect(client.release).toHaveBeenCalled();
  });

  test('409 — non-pending referral cannot be modified', async () => {
    client.query.mockResolvedValueOnce({ rows: [{ ...pendingReferral, status: 'uploaded' }] });

    const res = await request(app)
      .put(`/referrals/${REF_ID}/destination`)
      .send({ labId: LAB_ID });

    expect(res.status).toBe(409);
    expect(res.body.error).toBe('Referral can no longer be modified');
    const calls = client.query.mock.calls.map(c => c[0]);
    expect(calls).not.toContain('BEGIN');
  });

  test('400 — invalid lab id rejected before any write', async () => {
    client.query
      .mockResolvedValueOnce({ rows: [pendingReferral] }) // SELECT referral
      .mockResolvedValueOnce({ rows: [] });               // SELECT lab — not found

    const res = await request(app)
      .put(`/referrals/${REF_ID}/destination`)
      .send({ labId: LAB_ID });

    expect(res.status).toBe(400);
    expect(res.body.error).toBe('Invalid lab');
    const calls = client.query.mock.calls.map(c => c[0]);
    expect(calls).not.toContain('BEGIN');
    expect(calls.some(sql => /UPDATE referrals/.test(sql))).toBe(false);
  });

  test('500 — db failure mid-transaction rolls back and releases client', async () => {
    client.query
      .mockResolvedValueOnce({ rows: [pendingReferral] })                  // SELECT referral
      .mockResolvedValueOnce({ rows: [{ id: LAB_ID, name: 'City Lab' }] }) // SELECT lab
      .mockResolvedValueOnce({})                                           // BEGIN
      .mockRejectedValueOnce(new Error('write failed'))                    // UPDATE referrals
      .mockResolvedValue({});                                              // ROLLBACK

    const res = await request(app)
      .put(`/referrals/${REF_ID}/destination`)
      .send({ labId: LAB_ID });

    expect(res.status).toBe(500);
    const calls = client.query.mock.calls.map(c => c[0]);
    expect(calls).toContain('ROLLBACK');
    expect(client.release).toHaveBeenCalled();
  });
});

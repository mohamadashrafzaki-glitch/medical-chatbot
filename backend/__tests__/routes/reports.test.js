'use strict';

require('../setup');

jest.mock('../../config/database', () => ({
  query: jest.fn(),
  pool: { connect: jest.fn() },
}));

// Mutable user — mutate .role per test to control branching logic
const mockUser = { id: 'user-123', email: 'test@example.com', role: 'patient', is_active: true };

jest.mock('../../middleware/auth', () => ({
  authenticate: (req, res, next) => { req.user = mockUser; next(); },
  authorize: (...roles) => (req, res, next) => next(),
}));

jest.mock('../../middleware/validation', () => ({
  validate: () => (req, res, next) => next(),
  schemas: {},
}));

jest.mock('../../middleware/audit', () => ({
  auditLog: () => (req, res, next) => next(),
}));

jest.mock('../../utils/fcm', () => ({
  sendPushToUser: jest.fn().mockResolvedValue(true),
}));

jest.mock('axios', () => ({
  post: jest.fn().mockResolvedValue({
    data: { file_url: 'https://r2.example.com/file.pdf', encryption_key_id: 'key-1' },
  }),
}));

const request = require('supertest');
const express = require('express');
const { query } = require('../../config/database');

function makeApp() {
  const app = express();
  app.use(express.json());
  app.use('/', require('../../routes/reports.routes'));
  app.use((err, req, res, next) => res.status(500).json({ error: err.message }));
  return app;
}

// Lazily create app once (module is cached anyway)
let app;
beforeAll(() => { app = makeApp(); });

beforeEach(() => {
  jest.resetAllMocks();
  mockUser.role = 'patient';
  // Re-apply persistent mocks wiped by resetAllMocks
  require('../../utils/fcm').sendPushToUser.mockResolvedValue(true);
  require('axios').post.mockResolvedValue({
    data: { file_url: 'https://r2.example.com/file.pdf', encryption_key_id: 'key-1' },
  });
});

describe('GET /', () => {
  it('returns patient reports when role is patient', async () => {
    mockUser.role = 'patient';
    query.mockResolvedValueOnce({ rows: [{ id: 'r-1', title: 'Blood Test' }] });
    const res = await request(app).get('/');
    expect(res.status).toBe(200);
    expect(res.body[0].title).toBe('Blood Test');
  });

  it('returns 403 when doctor has no doctor record', async () => {
    mockUser.role = 'doctor';
    query.mockResolvedValueOnce({ rows: [] }); // doctor lookup
    const res = await request(app).get('/');
    expect(res.status).toBe(403);
    expect(res.body.error).toBe('Not a doctor');
  });

  it('returns doctor reports for valid doctor', async () => {
    mockUser.role = 'doctor';
    query
      .mockResolvedValueOnce({ rows: [{ id: 'doc-1' }] })
      .mockResolvedValueOnce({ rows: [{ id: 'r-1', first_name: 'Alice' }] });
    const res = await request(app).get('/');
    expect(res.status).toBe(200);
    expect(res.body[0].first_name).toBe('Alice');
  });
});

describe('POST /upload', () => {
  it('creates report for patient', async () => {
    mockUser.role = 'patient';
    query.mockResolvedValueOnce({ rows: [{ id: 'r-new', title: 'X-Ray', patient_id: 'user-123' }] });
    const res = await request(app)
      .post('/upload')
      .send({ title: 'X-Ray', reportDate: '2026-05-01', diagnosis: 'Normal' });
    expect(res.status).toBe(201);
    expect(res.body.title).toBe('X-Ray');
  });
});

describe('GET /:id', () => {
  it('returns 404 when patient report not found', async () => {
    mockUser.role = 'patient';
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(app).get('/r-bad');
    expect(res.status).toBe(404);
    expect(res.body.error).toBe('Report not found');
  });

  it('returns own report for patient', async () => {
    mockUser.role = 'patient';
    query.mockResolvedValueOnce({ rows: [{ id: 'r-1', title: 'MRI' }] });
    const res = await request(app).get('/r-1');
    expect(res.status).toBe(200);
    expect(res.body.title).toBe('MRI');
  });

  it('returns report for admin (no ownership restriction)', async () => {
    mockUser.role = 'admin';
    query.mockResolvedValueOnce({ rows: [{ id: 'r-1', title: 'MRI' }] });
    const res = await request(app).get('/r-1');
    expect(res.status).toBe(200);
    expect(res.body.title).toBe('MRI');
  });

  it('returns 403 for non-patient non-doctor non-admin roles', async () => {
    mockUser.role = 'pharmacy';
    const res = await request(app).get('/r-1');
    expect(res.status).toBe(403);
    expect(res.body.error).toBe('Access denied');
  });

  it('returns 404 when doctor has no report for that id', async () => {
    mockUser.role = 'doctor';
    query
      .mockResolvedValueOnce({ rows: [{ id: 'doc-1' }] }) // doctor lookup
      .mockResolvedValueOnce({ rows: [] }); // report not found
    const res = await request(app).get('/r-bad');
    expect(res.status).toBe(404);
  });
});

describe('POST /:id/attachments', () => {
  it('returns 400 for disallowed file type', async () => {
    const res = await request(app)
      .post('/r-1/attachments')
      .send({ fileName: 'virus.exe', fileType: 'application/x-msdownload', fileData: 'data' });
    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/not allowed/);
  });

  it('uploads PDF attachment successfully', async () => {
    query
      .mockResolvedValueOnce({ rows: [{ id: 'r-1' }] }) // ownership check
      .mockResolvedValueOnce({ rows: [] });             // INSERT attachment
    const res = await request(app)
      .post('/r-1/attachments')
      .send({ fileName: 'result.pdf', fileType: 'application/pdf', fileData: 'base64data' });
    expect(res.status).toBe(201);
    expect(res.body.message).toBe('Attachment uploaded');
  });
});

describe('GET /prescriptions', () => {
  it('returns prescriptions for patient', async () => {
    mockUser.role = 'patient';
    query.mockResolvedValueOnce({ rows: [{ id: 'rx-1', doctor_first: 'Ali' }] });
    const res = await request(app).get('/prescriptions');
    expect(res.status).toBe(200);
    expect(res.body[0].id).toBe('rx-1');
  });

  it('returns 403 for non-doctor/non-patient role', async () => {
    mockUser.role = 'hospital';
    const res = await request(app).get('/prescriptions');
    expect(res.status).toBe(403);
  });

  it('returns 403 when doctor has no doctor record', async () => {
    mockUser.role = 'doctor';
    query.mockResolvedValueOnce({ rows: [] }); // doctor lookup
    const res = await request(app).get('/prescriptions');
    expect(res.status).toBe(403);
  });

  it('returns doctor prescriptions for valid doctor', async () => {
    mockUser.role = 'doctor';
    query
      .mockResolvedValueOnce({ rows: [{ id: 'doc-1' }] })
      .mockResolvedValueOnce({ rows: [{ id: 'rx-1', patient_first: 'Alice' }] });
    const res = await request(app).get('/prescriptions');
    expect(res.status).toBe(200);
    expect(res.body[0].id).toBe('rx-1');
  });
});

describe('POST /prescriptions', () => {
  it('returns 403 when doctor record not found', async () => {
    mockUser.role = 'doctor';
    query.mockResolvedValueOnce({ rows: [] }); // doctor lookup
    const res = await request(app)
      .post('/prescriptions')
      .send({ patientId: 'p-1', diagnosis: 'Flu', medications: [{ name: 'Aspirin' }] });
    expect(res.status).toBe(403);
  });

  it('returns 404 when patient not found', async () => {
    mockUser.role = 'doctor';
    query
      .mockResolvedValueOnce({ rows: [{ id: 'doc-1', first_name: 'Ali', last_name: 'Hassan' }] })
      .mockResolvedValueOnce({ rows: [] }); // patient not found
    const res = await request(app)
      .post('/prescriptions')
      .send({ patientId: 'p-bad', diagnosis: 'Flu', medications: [{ name: 'Aspirin' }] });
    expect(res.status).toBe(404);
    expect(res.body.error).toBe('Patient not found');
  });

  it('creates prescription with medications', async () => {
    mockUser.role = 'doctor';
    query
      .mockResolvedValueOnce({ rows: [{ id: 'doc-1', first_name: 'Ali', last_name: 'Hassan' }] })
      .mockResolvedValueOnce({ rows: [{ id: 'p-1' }] })          // patient check
      .mockResolvedValueOnce({ rows: [{ id: 'rx-1' }] })          // INSERT prescription
      .mockResolvedValueOnce({ rows: [] })                         // INSERT prescription_item
      .mockResolvedValueOnce({ rows: [] })                         // existing medication check
      .mockResolvedValueOnce({ rows: [] })                         // INSERT medication
      .mockResolvedValueOnce({ rows: [] })                         // INSERT medical_histories
      .mockResolvedValueOnce({ rows: [] });                        // INSERT notification
    const res = await request(app)
      .post('/prescriptions')
      .send({
        patientId: 'p-1',
        diagnosis: 'Flu',
        medications: [{ name: 'Aspirin', dosage: '100mg', frequency: 'daily' }],
      });
    expect(res.status).toBe(201);
    expect(res.body.id).toBe('rx-1');
  });

  it('writes a medical_histories prescription row for the patient timeline', async () => {
    mockUser.role = 'doctor';
    query
      .mockResolvedValueOnce({ rows: [{ id: 'doc-1', first_name: 'Ali', last_name: 'Hassan' }] })
      .mockResolvedValueOnce({ rows: [{ id: 'p-1' }] })          // patient check
      .mockResolvedValueOnce({ rows: [{ id: 'rx-1' }] })          // INSERT prescription
      .mockResolvedValueOnce({ rows: [] })                         // INSERT prescription_item (Aspirin)
      .mockResolvedValueOnce({ rows: [] })                         // existing medication check
      .mockResolvedValueOnce({ rows: [] })                         // INSERT medication
      .mockResolvedValueOnce({ rows: [] })                         // INSERT prescription_item (Ibuprofen)
      .mockResolvedValueOnce({ rows: [] })                         // existing medication check
      .mockResolvedValueOnce({ rows: [] })                         // INSERT medication
      .mockResolvedValueOnce({ rows: [] })                         // INSERT medical_histories
      .mockResolvedValueOnce({ rows: [] });                        // INSERT notification
    const res = await request(app)
      .post('/prescriptions')
      .send({
        patientId: 'p-1',
        diagnosis: 'Migraine',
        medications: [{ name: 'Aspirin' }, { name: 'Ibuprofen' }],
      });
    expect(res.status).toBe(201);

    const historyCall = query.mock.calls.find(c => /INSERT INTO medical_histories/.test(c[0]));
    expect(historyCall).toBeDefined();
    const [sql, params] = historyCall;
    expect(sql).toMatch(/'prescription'/);
    expect(params[0]).toBe('p-1');                     // patient_id
    expect(params[1]).toBe('Dr. Ali Hassan');          // doctor_name
    expect(params[2]).toBe('Migraine');                // diagnosis
    expect(params[3]).toBe('Aspirin, Ibuprofen');      // notes = medication summary

    // history row written before the patient notification fires
    const historyIdx = query.mock.calls.findIndex(c => /INSERT INTO medical_histories/.test(c[0]));
    const notifIdx = query.mock.calls.findIndex(c => /INSERT INTO notifications/.test(c[0]));
    expect(historyIdx).toBeGreaterThan(-1);
    expect(notifIdx).toBeGreaterThan(historyIdx);
  });
});

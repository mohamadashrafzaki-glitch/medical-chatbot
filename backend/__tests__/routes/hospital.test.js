'use strict';

require('../setup');

jest.mock('../../config/database', () => ({
  query: jest.fn(),
  pool: { connect: jest.fn() },
}));

jest.mock('../../middleware/auth', () => ({
  authenticate: (req, res, next) => {
    req.user = { id: 'user-123', email: 'test@example.com', role: 'hospital', is_active: true };
    next();
  },
  authorize: (...roles) => (req, res, next) => next(),
}));

jest.mock('../../middleware/validation', () => ({
  validate: () => (req, res, next) => next(),
  schemas: {},
}));

const request = require('supertest');
const express = require('express');
const { query } = require('../../config/database');

function makeApp() {
  const app = express();
  app.use(express.json());
  app.use('/', require('../../routes/hospital.routes'));
  app.use((err, req, res, next) => res.status(500).json({ error: err.message }));
  return app;
}

beforeEach(() => {
  jest.clearAllMocks();
});

describe('GET /info', () => {
  it('returns 404 when hospital not found', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(makeApp()).get('/info');
    expect(res.status).toBe(404);
    expect(res.body.error).toBe('Hospital not found');
  });

  it('returns hospital info with departments', async () => {
    query.mockResolvedValueOnce({
      rows: [{ id: 'h-1', name: 'City Hospital', departments: [] }],
    });
    const res = await request(makeApp()).get('/info');
    expect(res.status).toBe(200);
    expect(res.body.name).toBe('City Hospital');
  });
});

describe('PUT /info', () => {
  it('updates hospital info', async () => {
    query.mockResolvedValueOnce({ rows: [] }); // UPDATE
    const res = await request(makeApp())
      .put('/info')
      .send({ name: 'Updated Hospital', city: 'Dubai' });
    expect(res.status).toBe(200);
    expect(res.body.message).toBe('Hospital info updated');
  });
});

describe('POST /departments', () => {
  it('returns 403 when not a hospital', async () => {
    query.mockResolvedValueOnce({ rows: [] }); // getHospitalId
    const res = await request(makeApp())
      .post('/departments')
      .send({ name: 'Cardiology' });
    expect(res.status).toBe(403);
    expect(res.body.error).toBe('Not a hospital');
  });

  it('creates department', async () => {
    query
      .mockResolvedValueOnce({ rows: [{ id: 'h-1', subscription_tier: 'basic' }] })
      .mockResolvedValueOnce({ rows: [{ id: 'dept-1', name: 'Cardiology' }] });
    const res = await request(makeApp())
      .post('/departments')
      .send({ name: 'Cardiology' });
    expect(res.status).toBe(201);
    expect(res.body.name).toBe('Cardiology');
  });
});

describe('GET /patients', () => {
  it('returns 403 when not a hospital', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(makeApp()).get('/patients');
    expect(res.status).toBe(403);
  });

  it('returns patients with appointments at the hospital', async () => {
    query
      .mockResolvedValueOnce({ rows: [{ id: 'h-1', subscription_tier: 'basic' }] })
      .mockResolvedValueOnce({ rows: [{ user_id: 'p-1', first_name: 'Alice', last_name: 'Smith' }] });
    const res = await request(makeApp()).get('/patients');
    expect(res.status).toBe(200);
    expect(res.body[0].first_name).toBe('Alice');
  });
});

describe('GET /appointments', () => {
  it('returns 403 when not a hospital', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(makeApp()).get('/appointments');
    expect(res.status).toBe(403);
  });

  it('returns hospital appointments', async () => {
    query
      .mockResolvedValueOnce({ rows: [{ id: 'h-1', subscription_tier: 'basic' }] })
      .mockResolvedValueOnce({ rows: [{ id: 'appt-1', status: 'confirmed' }] });
    const res = await request(makeApp()).get('/appointments');
    expect(res.status).toBe(200);
    expect(res.body[0].id).toBe('appt-1');
  });
});

describe('GET /staff', () => {
  it('returns 403 when not a hospital', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(makeApp()).get('/staff');
    expect(res.status).toBe(403);
  });

  it('returns staff grouped by type', async () => {
    query
      .mockResolvedValueOnce({ rows: [{ id: 'h-1', subscription_tier: 'basic' }] })
      .mockResolvedValueOnce({ rows: [{ assignment_id: 'a-1', first_name: 'Dr. Ali' }] }) // doctors
      .mockResolvedValueOnce({ rows: [] }) // pharmacies
      .mockResolvedValueOnce({ rows: [] }); // labs
    const res = await request(makeApp()).get('/staff');
    expect(res.status).toBe(200);
    expect(res.body).toHaveProperty('doctors');
    expect(res.body).toHaveProperty('pharmacies');
    expect(res.body).toHaveProperty('labs');
  });
});

describe('POST /assign/doctor', () => {
  it('returns 400 when doctorEmail missing', async () => {
    query.mockResolvedValueOnce({ rows: [{ id: 'h-1', subscription_tier: 'basic' }] });
    const res = await request(makeApp())
      .post('/assign/doctor')
      .send({});
    expect(res.status).toBe(400);
    expect(res.body.error).toBe('doctorEmail required');
  });

  it('returns 404 when doctor not found', async () => {
    query
      .mockResolvedValueOnce({ rows: [{ id: 'h-1', subscription_tier: 'basic' }] })
      .mockResolvedValueOnce({ rows: [] }); // user lookup
    const res = await request(makeApp())
      .post('/assign/doctor')
      .send({ doctorEmail: 'unknown@doc.com' });
    expect(res.status).toBe(404);
  });

  it('assigns doctor to hospital', async () => {
    query
      .mockResolvedValueOnce({ rows: [{ id: 'h-1', subscription_tier: 'basic' }] })
      .mockResolvedValueOnce({ rows: [{ id: 'u-doc' }] }) // user
      .mockResolvedValueOnce({ rows: [{ id: 'd-1' }] }) // doctor
      .mockResolvedValueOnce({ rows: [] }); // INSERT
    const res = await request(makeApp())
      .post('/assign/doctor')
      .send({ doctorEmail: 'doctor@test.com' });
    expect(res.status).toBe(200);
    expect(res.body.message).toBe('Doctor assigned to hospital');
  });
});

describe('PUT /staff/toggle/:assignmentType/:id', () => {
  it('returns 400 for invalid assignment type', async () => {
    query.mockResolvedValueOnce({ rows: [{ id: 'h-1', subscription_tier: 'basic' }] });
    const res = await request(makeApp()).put('/staff/toggle/invalid/1');
    expect(res.status).toBe(400);
    expect(res.body.error).toBe('Invalid assignment type');
  });

  it('toggles doctor assignment', async () => {
    query
      .mockResolvedValueOnce({ rows: [{ id: 'h-1', subscription_tier: 'basic' }] })
      .mockResolvedValueOnce({ rows: [] }); // UPDATE
    const res = await request(makeApp()).put('/staff/toggle/doctor/a-1');
    expect(res.status).toBe(200);
    expect(res.body.message).toBe('Staff assignment toggled');
  });
});

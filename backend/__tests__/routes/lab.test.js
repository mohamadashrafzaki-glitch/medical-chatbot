'use strict';

require('../setup');

jest.mock('../../config/database', () => ({
  query: jest.fn(),
  pool: { connect: jest.fn() },
}));

jest.mock('../../middleware/auth', () => ({
  authenticate: (req, res, next) => {
    req.user = { id: 'user-123', email: 'test@example.com', role: 'lab', is_active: true };
    next();
  },
  authorize: (...roles) => (req, res, next) => next(),
}));

jest.mock('../../middleware/validation', () => ({
  validate: () => (req, res, next) => next(),
  schemas: {},
}));

jest.mock('../../utils/fcm', () => ({
  sendPushToUser: jest.fn().mockResolvedValue(true),
}));

const request = require('supertest');
const express = require('express');
const { query } = require('../../config/database');

function makeApp() {
  const app = express();
  app.use(express.json());
  app.use('/', require('../../routes/lab.routes'));
  app.use((err, req, res, next) => res.status(500).json({ error: err.message }));
  return app;
}

beforeEach(() => {
  jest.clearAllMocks();
});

describe('GET /directory', () => {
  it('returns list of labs', async () => {
    query.mockResolvedValueOnce({ rows: [{ id: 'lab-1', name: 'City Lab', city: 'Dubai' }] });
    const res = await request(makeApp()).get('/directory');
    expect(res.status).toBe(200);
    expect(Array.isArray(res.body)).toBe(true);
    expect(res.body[0].name).toBe('City Lab');
  });

  it('returns empty array when no labs', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(makeApp()).get('/directory');
    expect(res.status).toBe(200);
    expect(res.body).toEqual([]);
  });
});

describe('GET /doctor-referrals', () => {
  it('returns 403 when user is not a doctor', async () => {
    query.mockResolvedValueOnce({ rows: [] }); // doctor lookup returns nothing
    const res = await request(makeApp()).get('/doctor-referrals');
    expect(res.status).toBe(403);
    expect(res.body.error).toBe('Not a doctor');
  });

  it('returns referrals for a valid doctor', async () => {
    query
      .mockResolvedValueOnce({ rows: [{ id: 'doc-1' }] })
      .mockResolvedValueOnce({ rows: [{ id: 'ref-1', lab_name: 'City Lab' }] });
    const res = await request(makeApp()).get('/doctor-referrals');
    expect(res.status).toBe(200);
    expect(res.body[0].lab_name).toBe('City Lab');
  });
});

describe('GET /orders', () => {
  it('returns 404 when lab not found for user', async () => {
    query.mockResolvedValueOnce({ rows: [] }); // getLabByUser returns nothing
    const res = await request(makeApp()).get('/orders');
    expect(res.status).toBe(404);
    expect(res.body.error).toBe('Lab not found');
  });

  it('returns orders for valid lab', async () => {
    query
      .mockResolvedValueOnce({ rows: [{ id: 'lab-1', name: 'Test Lab', subscription_tier: 'basic' }] })
      .mockResolvedValueOnce({ rows: [{ id: 'order-1', status: 'pending' }] });
    const res = await request(makeApp()).get('/orders');
    expect(res.status).toBe(200);
    expect(res.body[0].id).toBe('order-1');
  });

  it('filters orders by status query param', async () => {
    query
      .mockResolvedValueOnce({ rows: [{ id: 'lab-1', name: 'Test Lab', subscription_tier: 'basic' }] })
      .mockResolvedValueOnce({ rows: [] });
    const res = await request(makeApp()).get('/orders?status=processing');
    expect(res.status).toBe(200);
  });
});

describe('PUT /orders/:id/status', () => {
  it('returns 400 for invalid status', async () => {
    query.mockResolvedValueOnce({ rows: [{ id: 'lab-1', subscription_tier: 'basic' }] });
    const res = await request(makeApp())
      .put('/orders/order-1/status')
      .send({ status: 'bad_status' });
    expect(res.status).toBe(400);
    expect(res.body.error).toBe('Invalid status');
  });

  it('returns 404 when order not found', async () => {
    query
      .mockResolvedValueOnce({ rows: [{ id: 'lab-1', subscription_tier: 'basic' }] })
      .mockResolvedValueOnce({ rows: [] }); // order lookup
    const res = await request(makeApp())
      .put('/orders/order-1/status')
      .send({ status: 'processing' });
    expect(res.status).toBe(404);
    expect(res.body.error).toBe('Order not found');
  });

  it('updates status and notifies patient', async () => {
    query
      .mockResolvedValueOnce({ rows: [{ id: 'lab-1', subscription_tier: 'basic' }] })
      .mockResolvedValueOnce({ rows: [{ id: 'order-1', patient_id: 'p-1', order_number: 'LAB-001' }] })
      .mockResolvedValueOnce({ rows: [] }) // UPDATE
      .mockResolvedValueOnce({ rows: [] }); // INSERT notification
    const res = await request(makeApp())
      .put('/orders/order-1/status')
      .send({ status: 'results_ready' });
    expect(res.status).toBe(200);
    expect(res.body.status).toBe('results_ready');
  });
});

describe('GET /tests', () => {
  it('returns tests for lab when no labId param', async () => {
    query
      .mockResolvedValueOnce({ rows: [{ id: 'lab-1', subscription_tier: 'premium' }] })
      .mockResolvedValueOnce({ rows: [{ id: 't-1', test_name: 'CBC' }] });
    const res = await request(makeApp()).get('/tests');
    expect(res.status).toBe(200);
    expect(res.body[0].test_name).toBe('CBC');
  });

  it('returns tests by labId param', async () => {
    query.mockResolvedValueOnce({ rows: [{ id: 't-1', test_name: 'CBC' }] });
    const res = await request(makeApp()).get('/tests?labId=lab-1');
    expect(res.status).toBe(200);
  });
});

describe('POST /tests', () => {
  it('returns 403 when not premium subscription', async () => {
    query.mockResolvedValueOnce({ rows: [{ id: 'lab-1', subscription_tier: 'basic' }] });
    const res = await request(makeApp())
      .post('/tests')
      .send({ testName: 'CBC', testCode: 'CBC01', price: 50 });
    expect(res.status).toBe(403);
    expect(res.body.error).toMatch(/Premium/);
  });

  it('creates test for premium lab', async () => {
    query
      .mockResolvedValueOnce({ rows: [{ id: 'lab-1', subscription_tier: 'premium' }] })
      .mockResolvedValueOnce({ rows: [{ id: 't-new', test_name: 'CBC' }] });
    const res = await request(makeApp())
      .post('/tests')
      .send({ testName: 'CBC', testCode: 'CBC01', price: 50, turnaroundHours: 24 });
    expect(res.status).toBe(201);
    expect(res.body.test_name).toBe('CBC');
  });
});

describe('GET /my-results', () => {
  it('returns released results for current user', async () => {
    query.mockResolvedValueOnce({ rows: [{ id: 'r-1', result_date: '2026-01-01' }] });
    const res = await request(makeApp()).get('/my-results');
    expect(res.status).toBe(200);
    expect(res.body[0].id).toBe('r-1');
  });
});

describe('POST /book', () => {
  it('returns 404 when lab not found', async () => {
    query.mockResolvedValueOnce({ rows: [] }); // labExists
    const res = await request(makeApp())
      .post('/book')
      .send({ labId: 'bad-lab', tests: [{ testName: 'CBC', unitPrice: 50 }] });
    expect(res.status).toBe(404);
  });

  it('creates lab order successfully', async () => {
    query
      .mockResolvedValueOnce({ rows: [{ id: 'lab-1' }] }) // labExists
      .mockResolvedValueOnce({ rows: [{ id: 'order-new' }] }) // INSERT order
      .mockResolvedValueOnce({ rows: [] }) // INSERT item
      .mockResolvedValueOnce({ rows: [{ user_id: 'lab-user-1' }] }) // labUser
      .mockResolvedValueOnce({ rows: [] }) // INSERT notification
    ;
    const res = await request(makeApp())
      .post('/book')
      .send({ labId: 'lab-1', tests: [{ testName: 'CBC', unitPrice: 50 }] });
    expect(res.status).toBe(201);
    expect(res.body.message).toBe('Lab order created');
  });
});

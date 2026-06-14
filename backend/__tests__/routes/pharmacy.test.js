'use strict';

require('../setup');

jest.mock('../../config/database', () => ({
  query: jest.fn(),
  pool: { connect: jest.fn() },
}));

jest.mock('../../middleware/auth', () => ({
  authenticate: (req, res, next) => {
    req.user = { id: 'user-123', email: 'test@example.com', role: 'pharmacy', is_active: true };
    next();
  },
  authorize: (...roles) => (req, res, next) => next(),
}));

jest.mock('../../middleware/validation', () => ({
  validate: () => (req, res, next) => next(),
  schemas: {},
}));

jest.mock('../../middleware/audit', () => ({
  auditLog: () => (req, res, next) => next(),
}));

jest.mock('../../utils/crypto', () => ({
  encrypt: jest.fn((v) => `enc:${v}`),
  decrypt: jest.fn((v) => v),
}));

const request = require('supertest');
const express = require('express');
const { query } = require('../../config/database');

function makeApp() {
  const app = express();
  app.use(express.json());
  app.set('io', null);
  app.use('/', require('../../routes/pharmacy.routes'));
  app.use((err, req, res, next) => res.status(500).json({ error: err.message }));
  return app;
}

beforeEach(() => {
  jest.clearAllMocks();
});

describe('GET /directory', () => {
  it('returns all active pharmacies with inventory', async () => {
    query.mockResolvedValueOnce({
      rows: [{ id: 'ph-1', name: 'Health Pharmacy', city: 'Dubai', inventory: [] }],
    });
    const res = await request(makeApp()).get('/directory');
    expect(res.status).toBe(200);
    expect(res.body[0].name).toBe('Health Pharmacy');
  });

  it('returns empty array when no pharmacies', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(makeApp()).get('/directory');
    expect(res.status).toBe(200);
    expect(res.body).toEqual([]);
  });
});

describe('POST /patient-order', () => {
  it('returns 400 when required fields missing', async () => {
    const res = await request(makeApp())
      .post('/patient-order')
      .send({ notes: 'urgent' });
    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/required/);
  });

  it('returns 404 when pharmacy not found', async () => {
    query.mockResolvedValueOnce({ rows: [] }); // pharmacy lookup
    const res = await request(makeApp())
      .post('/patient-order')
      .send({ pharmacyId: 'ph-bad', items: [{ name: 'Aspirin', price: 5, quantity: 2 }] });
    expect(res.status).toBe(404);
  });

  it('creates patient order successfully', async () => {
    query
      .mockResolvedValueOnce({ rows: [{ id: 'ph-1' }] }) // pharmacy
      .mockResolvedValueOnce({ rows: [{ id: 'ord-1' }] }) // INSERT order
      .mockResolvedValueOnce({ rows: [] }) // INSERT item
      .mockResolvedValueOnce({ rows: [] }); // INSERT notification
    const res = await request(makeApp())
      .post('/patient-order')
      .send({ pharmacyId: 'ph-1', items: [{ name: 'Aspirin', price: 5, quantity: 2 }] });
    expect(res.status).toBe(201);
    expect(res.body.message).toBe('Order placed successfully');
  });
});

describe('GET /my-orders', () => {
  it('returns patient own orders', async () => {
    query.mockResolvedValueOnce({ rows: [{ id: 'ord-1', pharmacy_name: 'City Pharm' }] });
    const res = await request(makeApp()).get('/my-orders');
    expect(res.status).toBe(200);
    expect(res.body[0].pharmacy_name).toBe('City Pharm');
  });
});

describe('GET /info', () => {
  it('returns 404 when pharmacy record not found', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(makeApp()).get('/info');
    expect(res.status).toBe(404);
    expect(res.body.error).toBe('Pharmacy not found');
  });

  it('returns pharmacy info', async () => {
    query.mockResolvedValueOnce({ rows: [{ id: 'ph-1', name: 'City Pharm', email: 'ph@test.com' }] });
    const res = await request(makeApp()).get('/info');
    expect(res.status).toBe(200);
    expect(res.body.name).toBe('City Pharm');
  });
});

describe('PUT /info', () => {
  it('returns 404 when pharmacy not found for user', async () => {
    query.mockResolvedValueOnce({ rows: [] }); // getPharmacyId
    const res = await request(makeApp())
      .put('/info')
      .send({ name: 'New Name' });
    expect(res.status).toBe(404);
  });

  it('updates pharmacy info', async () => {
    query
      .mockResolvedValueOnce({ rows: [{ id: 'ph-1', subscription_tier: 'basic' }] })
      .mockResolvedValueOnce({ rows: [] }); // UPDATE
    const res = await request(makeApp())
      .put('/info')
      .send({ name: 'Updated Pharmacy', city: 'Abu Dhabi' });
    expect(res.status).toBe(200);
    expect(res.body.message).toBe('Pharmacy info updated');
  });
});

describe('GET /orders', () => {
  it('returns 403 when not a pharmacy', async () => {
    query.mockResolvedValueOnce({ rows: [] }); // getPharmacyId
    const res = await request(makeApp()).get('/orders');
    expect(res.status).toBe(403);
  });

  it('returns orders for pharmacy', async () => {
    query
      .mockResolvedValueOnce({ rows: [{ id: 'ph-1', subscription_tier: 'basic' }] })
      .mockResolvedValueOnce({ rows: [{ id: 'ord-1', status: 'pending' }] });
    const res = await request(makeApp()).get('/orders');
    expect(res.status).toBe(200);
    expect(res.body[0].id).toBe('ord-1');
  });
});

describe('PUT /orders/:id/status', () => {
  it('updates order status and notifies patient', async () => {
    query
      .mockResolvedValueOnce({ rows: [] }) // UPDATE
      .mockResolvedValueOnce({ rows: [{ patient_id: 'p-1', order_number: 'ORD-001' }] })
      .mockResolvedValueOnce({ rows: [] }); // INSERT notification
    const res = await request(makeApp())
      .put('/orders/ord-1/status')
      .send({ status: 'ready' });
    expect(res.status).toBe(200);
    expect(res.body.message).toBe('Order updated');
  });

  it('status="ready" passes the guard and runs the UPDATE (no 400)', async () => {
    query
      .mockResolvedValueOnce({ rows: [] }) // UPDATE refill_orders
      .mockResolvedValueOnce({ rows: [{ patient_id: 'p-1', order_number: 'ORD-100' }] }) // SELECT order
      .mockResolvedValueOnce({ rows: [] }); // INSERT notification
    const res = await request(makeApp())
      .put('/orders/ord-ready/status')
      .send({ status: 'ready' });
    expect(res.status).toBe(200);
    const updateCall = query.mock.calls.find(([sql]) => /UPDATE refill_orders SET status/.test(sql));
    expect(updateCall).toBeDefined();
    expect(updateCall[1]).toEqual(['ready', 'ord-ready']);
  });

  it('status="confirmed" passes the guard and runs the UPDATE (no 400)', async () => {
    query
      .mockResolvedValueOnce({ rows: [] }) // UPDATE refill_orders
      .mockResolvedValueOnce({ rows: [{ patient_id: 'p-1', order_number: 'ORD-101' }] }) // SELECT order
      .mockResolvedValueOnce({ rows: [] }); // INSERT notification
    const res = await request(makeApp())
      .put('/orders/ord-confirmed/status')
      .send({ status: 'confirmed' });
    expect(res.status).toBe(200);
    const updateCall = query.mock.calls.find(([sql]) => /UPDATE refill_orders SET status/.test(sql));
    expect(updateCall).toBeDefined();
    expect(updateCall[1]).toEqual(['confirmed', 'ord-confirmed']);
  });

  it('returns 400 for an invalid status and never runs the UPDATE', async () => {
    const res = await request(makeApp())
      .put('/orders/ord-bad/status')
      .send({ status: 'bogus' });
    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/Invalid status/i);
    expect(query.mock.calls.some(([sql]) => /UPDATE refill_orders/.test(sql))).toBe(false);
  });

  it('emits refill_update socket event to patient when order found', async () => {
    const mockEmit = jest.fn();
    const mockTo = jest.fn().mockReturnValue({ emit: mockEmit });
    const app = express();
    app.use(express.json());
    app.set('io', { to: mockTo });
    app.use('/', require('../../routes/pharmacy.routes'));
    app.use((err, req, res, next) => res.status(500).json({ error: err.message }));

    query
      .mockResolvedValueOnce({ rows: [] }) // UPDATE
      .mockResolvedValueOnce({ rows: [{ patient_id: 'patient-42', order_number: 'ORD-777' }] })
      .mockResolvedValueOnce({ rows: [] }); // INSERT notification

    const res = await request(app)
      .put('/orders/ord-42/status')
      .send({ status: 'ready' });
    expect(res.status).toBe(200);
    expect(mockTo).toHaveBeenCalledWith('user:patient-42');
    expect(mockEmit).toHaveBeenCalledWith('refill_update', {
      orderId: 'ord-42',
      orderNumber: 'ORD-777',
      status: 'ready',
    });
  });

  it('does not emit refill_update when order not found in DB', async () => {
    const mockEmit = jest.fn();
    const mockTo = jest.fn().mockReturnValue({ emit: mockEmit });
    const app = express();
    app.use(express.json());
    app.set('io', { to: mockTo });
    app.use('/', require('../../routes/pharmacy.routes'));
    app.use((err, req, res, next) => res.status(500).json({ error: err.message }));

    query
      .mockResolvedValueOnce({ rows: [] }) // UPDATE
      .mockResolvedValueOnce({ rows: [] }); // order not found

    const res = await request(app)
      .put('/orders/ord-missing/status')
      .send({ status: 'cancelled' });
    expect(res.status).toBe(200);
    expect(mockEmit).not.toHaveBeenCalledWith('refill_update', expect.anything());
  });
});

describe('PUT /orders/:id/fulfill', () => {
  it('updates order and emits refill_update socket event to patient', async () => {
    const mockEmit = jest.fn();
    const mockTo = jest.fn().mockReturnValue({ emit: mockEmit });
    const app = express();
    app.use(express.json());
    app.set('io', { to: mockTo });
    app.use('/', require('../../routes/pharmacy.routes'));
    app.use((err, req, res, next) => res.status(500).json({ error: err.message }));

    query
      .mockResolvedValueOnce({ rows: [] }) // UPDATE
      .mockResolvedValueOnce({ rows: [{ patient_id: 'patient-99', order_number: 'ORD-999' }] })
      .mockResolvedValueOnce({ rows: [] }); // INSERT notification

    const res = await request(app)
      .put('/orders/ord-99/fulfill')
      .send({ status: 'delivered' });
    expect(res.status).toBe(200);
    expect(res.body.message).toBe('Order updated');
    expect(mockTo).toHaveBeenCalledWith('user:patient-99');
    expect(mockEmit).toHaveBeenCalledWith('refill_update', {
      orderId: 'ord-99',
      orderNumber: 'ORD-999',
      status: 'delivered',
    });
  });

  it('does not emit refill_update when order not found in DB', async () => {
    const mockEmit = jest.fn();
    const mockTo = jest.fn().mockReturnValue({ emit: mockEmit });
    const app = express();
    app.use(express.json());
    app.set('io', { to: mockTo });
    app.use('/', require('../../routes/pharmacy.routes'));
    app.use((err, req, res, next) => res.status(500).json({ error: err.message }));

    query
      .mockResolvedValueOnce({ rows: [] }) // UPDATE
      .mockResolvedValueOnce({ rows: [] }); // order not found

    const res = await request(app)
      .put('/orders/ord-gone/fulfill')
      .send({ status: 'processing' });
    expect(res.status).toBe(200);
    expect(mockEmit).not.toHaveBeenCalledWith('refill_update', expect.anything());
  });
});

describe('GET /inventory', () => {
  it('returns 403 when not premium', async () => {
    query.mockResolvedValueOnce({ rows: [{ id: 'ph-1', subscription_tier: 'basic' }] });
    const res = await request(makeApp()).get('/inventory');
    expect(res.status).toBe(403);
    expect(res.body.error).toMatch(/Premium/);
  });

  it('returns inventory for premium pharmacy', async () => {
    query
      .mockResolvedValueOnce({ rows: [{ id: 'ph-1', subscription_tier: 'premium' }] })
      .mockResolvedValueOnce({ rows: [{ id: 'inv-1', medication_name: 'Aspirin' }] });
    const res = await request(makeApp()).get('/inventory');
    expect(res.status).toBe(200);
    expect(res.body[0].medication_name).toBe('Aspirin');
  });
});

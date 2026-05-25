'use strict';

require('../setup');

jest.mock('../../config/database', () => ({
  query: jest.fn(),
  pool: { connect: jest.fn() },
}));

// Mutable user so individual tests can control req.user.role
const mockUser = { id: 'user-123', email: 'test@example.com', role: 'patient', is_active: true };

jest.mock('../../middleware/auth', () => ({
  authenticate: (req, res, next) => { req.user = mockUser; next(); },
  authorize: (...roles) => (req, res, next) => next(),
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
  app.set('io', null);
  app.use('/', require('../../routes/refills.routes'));
  app.use((err, req, res, next) => res.status(500).json({ error: err.message }));
  return app;
}

beforeEach(() => {
  jest.resetAllMocks();
  mockUser.role = 'patient';
  require('../../utils/fcm').sendPushToUser.mockResolvedValue(true);
});

const PH_UUID = '00000000-0000-0000-0000-000000000001';

describe('POST /order', () => {
  it('returns 400 when pharmacyId is not a UUID', async () => {
    const res = await request(makeApp())
      .post('/order')
      .send({ pharmacyId: 'not-a-uuid', medications: ['Aspirin'] });
    expect(res.status).toBe(400);
    expect(res.body.error).toBe('Validation failed');
  });

  it('returns 404 when pharmacy not found', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(makeApp())
      .post('/order')
      .send({ pharmacyId: PH_UUID, medications: ['Aspirin'] });
    expect(res.status).toBe(404);
    expect(res.body.error).toBe('Pharmacy not found');
  });

  it('creates refill order successfully', async () => {
    query
      .mockResolvedValueOnce({
        rows: [{
          id: 'ph-1', user_id: 'ph-user-1',
          delivery_fee: '5.00', address: '123 Main St',
          delivery_time: '30min',
        }],
      })
      .mockResolvedValueOnce({ rows: [{ name: 'Aspirin', dosage: '100mg', price: 10.0 }] })
      .mockResolvedValueOnce({ rows: [{ id: 'ord-1', order_number: 'ORD-12345' }] })
      .mockResolvedValueOnce({ rows: [] }) // INSERT order item
      .mockResolvedValueOnce({ rows: [] }); // INSERT notification
    const res = await request(makeApp())
      .post('/order')
      .send({ pharmacyId: PH_UUID, medications: ['Aspirin'] });
    expect(res.status).toBe(201);
    expect(res.body.id).toBe('ord-1');
  });

  it('emits socket.io notification when io is configured', async () => {
    const mockEmit = jest.fn();
    const mockTo = jest.fn().mockReturnValue({ emit: mockEmit });
    const app = express();
    app.use(express.json());
    app.set('io', { to: mockTo });
    app.use('/', require('../../routes/refills.routes'));
    app.use((err, req, res, next) => res.status(500).json({ error: err.message }));

    query
      .mockResolvedValueOnce({ rows: [{ id: 'ph-1', user_id: 'ph-user-1', delivery_fee: '2.00', address: '1 St', delivery_time: '20min' }] })
      .mockResolvedValueOnce({ rows: [{ name: 'Aspirin', dosage: '100mg', price: 8.0 }] })
      .mockResolvedValueOnce({ rows: [{ id: 'ord-2', order_number: 'ORD-99999' }] })
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [] });

    const res = await request(app).post('/order').send({ pharmacyId: PH_UUID, medications: ['Aspirin'] });
    expect(res.status).toBe(201);
    expect(mockTo).toHaveBeenCalledWith('user:ph-user-1');
    expect(mockEmit).toHaveBeenCalledWith('notification', expect.objectContaining({ type: 'order' }));
  });
});

describe('GET /orders', () => {
  it('returns patient own orders for patient role', async () => {
    mockUser.role = 'patient';
    query.mockResolvedValueOnce({ rows: [{ id: 'ord-1', pharmacy_name: 'City Pharm' }] });
    const res = await request(makeApp()).get('/orders');
    expect(res.status).toBe(200);
    expect(res.body[0].pharmacy_name).toBe('City Pharm');
  });

  it('returns 403 when pharmacy user has no pharmacy record in DB', async () => {
    mockUser.role = 'pharmacy';
    query.mockResolvedValueOnce({ rows: [] }); // pharmacy lookup returns nothing
    const res = await request(makeApp()).get('/orders');
    expect(res.status).toBe(403);
    expect(res.body.error).toBe('Not a pharmacy');
  });

  it('returns pharmacy orders when pharmacy DB record exists', async () => {
    mockUser.role = 'pharmacy';
    query
      .mockResolvedValueOnce({ rows: [{ id: 'ph-1' }] })
      .mockResolvedValueOnce({ rows: [{ id: 'ord-1', first_name: 'Alice', last_name: 'Jones' }] });
    const res = await request(makeApp()).get('/orders');
    expect(res.status).toBe(200);
    expect(res.body[0].id).toBe('ord-1');
  });

  it('returns patient-scoped orders for non-pharmacy roles', async () => {
    mockUser.role = 'admin';
    query.mockResolvedValueOnce({ rows: [{ id: 'ord-1', pharmacy_name: 'Test Pharm' }] });
    const res = await request(makeApp()).get('/orders');
    expect(res.status).toBe(200);
  });
});

describe('PUT /orders/:id/status', () => {
  it('updates order status successfully', async () => {
    mockUser.role = 'pharmacy';
    query
      .mockResolvedValueOnce({ rows: [] }) // UPDATE
      .mockResolvedValueOnce({ rows: [] }); // SELECT — no order row, still succeeds
    const res = await request(makeApp())
      .put('/orders/ord-1/status')
      .send({ status: 'processing' });
    expect(res.status).toBe(200);
    expect(res.body.message).toBe('Order status updated');
  });

  it('emits refill_update socket event to patient when order found', async () => {
    mockUser.role = 'pharmacy';
    const mockEmit = jest.fn();
    const mockTo = jest.fn().mockReturnValue({ emit: mockEmit });
    const app = express();
    app.use(express.json());
    app.set('io', { to: mockTo });
    app.use('/', require('../../routes/refills.routes'));
    app.use((err, req, res, next) => res.status(500).json({ error: err.message }));

    query
      .mockResolvedValueOnce({ rows: [] }) // UPDATE
      .mockResolvedValueOnce({ rows: [{ patient_id: 'patient-55', order_number: 'ORD-555' }] }); // SELECT

    const res = await request(app)
      .put('/orders/ord-55/status')
      .send({ status: 'processing' });
    expect(res.status).toBe(200);
    expect(mockTo).toHaveBeenCalledWith('user:patient-55');
    expect(mockEmit).toHaveBeenCalledWith('refill_update', {
      orderId: 'ord-55',
      orderNumber: 'ORD-555',
      status: 'processing',
    });
  });

  it('does not emit refill_update when order not found after status update', async () => {
    mockUser.role = 'pharmacy';
    const mockEmit = jest.fn();
    const mockTo = jest.fn().mockReturnValue({ emit: mockEmit });
    const app = express();
    app.use(express.json());
    app.set('io', { to: mockTo });
    app.use('/', require('../../routes/refills.routes'));
    app.use((err, req, res, next) => res.status(500).json({ error: err.message }));

    query
      .mockResolvedValueOnce({ rows: [] }) // UPDATE
      .mockResolvedValueOnce({ rows: [] }); // SELECT — order not found

    const res = await request(app)
      .put('/orders/ord-none/status')
      .send({ status: 'cancelled' });
    expect(res.status).toBe(200);
    expect(mockEmit).not.toHaveBeenCalledWith('refill_update', expect.anything());
  });

  it('propagates DB error to error handler', async () => {
    mockUser.role = 'pharmacy';
    query.mockRejectedValueOnce(new Error('DB failure'));
    const res = await request(makeApp())
      .put('/orders/ord-bad/status')
      .send({ status: 'cancelled' });
    expect(res.status).toBe(500);
    expect(res.body.error).toBe('DB failure');
  });
});

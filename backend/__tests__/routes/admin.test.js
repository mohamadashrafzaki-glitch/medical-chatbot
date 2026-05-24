'use strict';

require('../setup');

jest.mock('../../config/database', () => ({
  query: jest.fn(),
  pool: { connect: jest.fn() },
}));

jest.mock('../../middleware/auth', () => ({
  authenticate: (req, res, next) => {
    req.user = { id: 'admin-user-1', email: 'admin@test.com', role: 'admin', is_active: true };
    next();
  },
  authorize: (...roles) => (req, res, next) => next(),
}));

jest.mock('../../utils/mailer', () => ({
  sendMail: jest.fn().mockResolvedValue(true),
}));

jest.mock('../../utils/fcm', () => ({
  sendPushToUser: jest.fn().mockResolvedValue(true),
}));

jest.mock('../../utils/initAdmin', () => ({
  SUPER_ADMIN_EMAIL: 'admin@test.com',
}));

jest.mock('../../utils/jwt', () => ({
  hashPassword: jest.fn().mockResolvedValue('hashed-password'),
  comparePassword: jest.fn().mockResolvedValue(true),
  generateAccessToken: jest.fn().mockReturnValue('access-token'),
  generateRefreshToken: jest.fn().mockReturnValue('refresh-token'),
  hashToken: jest.fn().mockReturnValue('hashed-token'),
}));

const request = require('supertest');
const express = require('express');
const { query } = require('../../config/database');

// Shared app — route module is cached, creating one instance avoids re-wiring middleware
let app;
beforeAll(() => {
  const _app = express();
  _app.use(express.json());
  _app.use('/', require('../../routes/admin.routes'));
  _app.use((err, req, res, next) => res.status(500).json({ error: err.message }));
  app = _app;
});

beforeEach(() => {
  // resetAllMocks clears both call records AND pending mockResolvedValueOnce queues
  jest.resetAllMocks();
  // Re-apply persistent mocks that resetAllMocks wipes
  require('../../utils/mailer').sendMail.mockResolvedValue(true);
  require('../../utils/fcm').sendPushToUser.mockResolvedValue(true);
  require('../../utils/jwt').hashPassword.mockResolvedValue('hashed-password');
});

describe('GET /users', () => {
  it('returns paginated user list', async () => {
    query
      .mockResolvedValueOnce({ rows: [{ id: 'u-1', email: 'a@b.com', role: 'doctor' }] })
      .mockResolvedValueOnce({ rows: [{ count: '1' }] });
    const res = await request(app).get('/users');
    expect(res.status).toBe(200);
    expect(res.body.users).toHaveLength(1);
    expect(res.body.total).toBe(1);
  });

  it('filters by role', async () => {
    query
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [{ count: '0' }] });
    const res = await request(app).get('/users?role=patient');
    expect(res.status).toBe(200);
    expect(res.body.users).toEqual([]);
  });

  it('returns entity fields for provider roles', async () => {
    query
      .mockResolvedValueOnce({ rows: [{ id: 'u-1', role: 'doctor', entity_id: 'd-1', specialization: 'Cardiology' }] })
      .mockResolvedValueOnce({ rows: [{ count: '1' }] });
    const res = await request(app).get('/users?role=doctor');
    expect(res.status).toBe(200);
    expect(res.body.users[0].specialization).toBe('Cardiology');
  });
});

describe('POST /create-user', () => {
  it('returns 400 when required fields missing', async () => {
    const res = await request(app)
      .post('/create-user')
      .send({ email: 'new@test.com' });
    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/required/);
  });

  it('returns 400 for invalid role', async () => {
    query.mockResolvedValueOnce({ rows: [] }); // requester check for admin role
    const res = await request(app)
      .post('/create-user')
      .send({ email: 'new@test.com', role: 'superuser', firstName: 'A', lastName: 'B' });
    expect(res.status).toBe(400);
    expect(res.body.error).toBe('Invalid role.');
  });

  it('returns 409 when email already registered', async () => {
    // role=patient → no admin-check query; first query is the duplicate-email check
    query.mockResolvedValueOnce({ rows: [{ id: 'u-ex', role: 'patient' }] }); // duplicate email
    const res = await request(app)
      .post('/create-user')
      .send({ email: 'taken@test.com', role: 'patient', firstName: 'A', lastName: 'B' });
    expect(res.status).toBe(409);
    expect(res.body.error).toMatch(/already registered/);
  });

  it('creates a patient account', async () => {
    // role=patient → no admin-check query
    query
      .mockResolvedValueOnce({ rows: [] })                                                         // duplicate email → none found
      .mockResolvedValueOnce({ rows: [{ id: 'u-new', email: 'new@test.com', role: 'patient' }] }) // INSERT user
      .mockResolvedValueOnce({ rows: [] });                                                         // INSERT profile
    const res = await request(app)
      .post('/create-user')
      .send({ email: 'new@test.com', role: 'patient', firstName: 'Alice', lastName: 'Smith' });
    expect(res.status).toBe(201);
    expect(res.body.role).toBe('patient');
  });
});

describe('PUT /users/:id/toggle-active', () => {
  it('toggles user active status', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(app).put('/users/u-1/toggle-active');
    expect(res.status).toBe(200);
    expect(res.body.message).toBe('User status toggled');
  });
});

describe('DELETE /users/:id', () => {
  it('returns 400 when deleting own account', async () => {
    // The admin user id is 'admin-user-1' from the mock
    const res = await request(app).delete('/users/admin-user-1');
    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/own account/);
  });

  it('returns 404 when user not found', async () => {
    query.mockResolvedValueOnce({ rows: [] }); // target user
    const res = await request(app).delete('/users/u-none');
    expect(res.status).toBe(404);
  });

  it('returns 403 when trying to delete admin', async () => {
    query.mockResolvedValueOnce({ rows: [{ role: 'admin' }] });
    const res = await request(app).delete('/users/other-admin');
    expect(res.status).toBe(403);
  });

  it('deletes a patient account with cascade cleanup', async () => {
    query
      .mockResolvedValueOnce({ rows: [{ role: 'patient' }] }) // target user
      .mockResolvedValueOnce({ rows: [] }) // BEGIN
      .mockResolvedValueOnce({ rows: [] }) // audit_logs
      .mockResolvedValueOnce({ rows: [] }) // data_deletion_requests
      .mockResolvedValueOnce({ rows: [] }) // chat_summaries
      .mockResolvedValueOnce({ rows: [] }) // medication_logs
      .mockResolvedValueOnce({ rows: [] }) // lab_results
      .mockResolvedValueOnce({ rows: [] }) // referrals patient
      .mockResolvedValueOnce({ rows: [] }) // prescriptions
      .mockResolvedValueOnce({ rows: [] }) // referrals doctor from
      .mockResolvedValueOnce({ rows: [] }) // referrals doctor to
      .mockResolvedValueOnce({ rows: [] }) // lab_orders
      .mockResolvedValueOnce({ rows: [] }) // hospital_departments
      .mockResolvedValueOnce({ rows: [] }) // refill_orders
      .mockResolvedValueOnce({ rows: [] }) // lab_results lab
      .mockResolvedValueOnce({ rows: [] }) // lab_orders lab
      .mockResolvedValueOnce({ rows: [] }) // referrals lab
      .mockResolvedValueOnce({ rows: [] }) // DELETE user
      .mockResolvedValueOnce({ rows: [] }); // COMMIT
    const res = await request(app).delete('/users/u-patient');
    expect(res.status).toBe(200);
    expect(res.body.message).toBe('User permanently deleted.');
  });
});

describe('PUT /verify-license/:userId', () => {
  it('returns 400 for invalid status', async () => {
    const res = await request(app)
      .put('/verify-license/u-1')
      .send({ status: 'approved', entityType: 'doctor' });
    expect(res.status).toBe(400);
    expect(res.body.error).toBe('Invalid status');
  });

  it('returns 400 for invalid entity type', async () => {
    const res = await request(app)
      .put('/verify-license/u-1')
      .send({ status: 'verified', entityType: 'nurse' });
    expect(res.status).toBe(400);
    expect(res.body.error).toBe('Invalid entity type');
  });

  it('verifies doctor license', async () => {
    query
      .mockResolvedValueOnce({ rows: [{ id: 'd-1' }] }) // UPDATE
      .mockResolvedValueOnce({ rows: [] }) // INSERT notification
    ;
    const res = await request(app)
      .put('/verify-license/u-1')
      .send({ status: 'verified', entityType: 'doctor' });
    expect(res.status).toBe(200);
    expect(res.body.message).toBe('License verified');
  });
});

describe('GET /appointments', () => {
  it('returns paginated appointments', async () => {
    query
      .mockResolvedValueOnce({ rows: [{ id: 'appt-1', status: 'confirmed' }] })
      .mockResolvedValueOnce({ rows: [{ count: '1' }] });
    const res = await request(app).get('/appointments');
    expect(res.status).toBe(200);
    expect(res.body.appointments).toHaveLength(1);
  });

  it('filters by status, from, and to', async () => {
    query
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [{ count: '0' }] });
    const res = await request(app).get('/appointments?status=confirmed&from=2026-01-01&to=2026-12-31');
    expect(res.status).toBe(200);
  });
});

describe('PUT /appointments/:id', () => {
  it('returns 400 for invalid status', async () => {
    const res = await request(app)
      .put('/appointments/appt-1')
      .send({ status: 'unknown' });
    expect(res.status).toBe(400);
  });

  it('returns 400 when no fields provided', async () => {
    const res = await request(app).put('/appointments/appt-1').send({});
    expect(res.status).toBe(400);
    expect(res.body.error).toBe('No fields to update');
  });

  it('updates appointment status', async () => {
    query.mockResolvedValueOnce({ rows: [{ id: 'appt-1' }] });
    const res = await request(app)
      .put('/appointments/appt-1')
      .send({ status: 'confirmed' });
    expect(res.status).toBe(200);
    expect(res.body.message).toBe('Appointment updated');
  });
});

describe('GET /analytics', () => {
  it('returns analytics data', async () => {
    query
      .mockResolvedValueOnce({ rows: [{ role: 'patient', count: '5' }] }) // users
      .mockResolvedValueOnce({ rows: [{ status: 'confirmed', count: '3' }] }) // appointments
      .mockResolvedValueOnce({ rows: [] }) // orders
      .mockResolvedValueOnce({ rows: [] }) // lab orders
      .mockResolvedValueOnce({ rows: [{ total: '1500' }] }); // revenue
    const res = await request(app).get('/analytics');
    expect(res.status).toBe(200);
    expect(res.body).toHaveProperty('users');
    expect(res.body).toHaveProperty('totalRevenue');
  });
});

describe('PUT /users/:id/permissions', () => {
  it('returns 400 when enabled is missing', async () => {
    const res = await request(app)
      .put('/users/u-1/permissions')
      .send({ tab: 'users' });
    expect(res.status).toBe(400);
    expect(res.body.error).toBe('Validation failed');
    expect(res.body.details).toEqual(expect.arrayContaining([
      expect.objectContaining({ field: 'enabled' }),
    ]));
  });

  it('returns 400 when tab is missing', async () => {
    const res = await request(app)
      .put('/users/u-1/permissions')
      .send({ enabled: true });
    expect(res.status).toBe(400);
    expect(res.body.error).toBe('Validation failed');
    expect(res.body.details).toEqual(expect.arrayContaining([
      expect.objectContaining({ field: 'tab' }),
    ]));
  });

  it('returns 400 when enabled is not a boolean', async () => {
    const res = await request(app)
      .put('/users/u-1/permissions')
      .send({ tab: 'users', enabled: 'yes' });
    expect(res.status).toBe(400);
    expect(res.body.error).toBe('Validation failed');
  });

  it('returns 404 when user not found', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(app)
      .put('/users/u-none/permissions')
      .send({ tab: 'users', enabled: true });
    expect(res.status).toBe(404);
  });

  it('updates admin permissions', async () => {
    query
      .mockResolvedValueOnce({ rows: [{ admin_permissions: '{"appointments":true}' }] })
      .mockResolvedValueOnce({ rows: [] }); // UPDATE
    const res = await request(app)
      .put('/users/u-1/permissions')
      .send({ tab: 'users', enabled: true });
    expect(res.status).toBe(200);
    expect(res.body.permissions).toHaveProperty('users', true);
    expect(res.body.permissions).toHaveProperty('appointments', true);
  });
});

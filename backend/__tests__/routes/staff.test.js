'use strict';

require('../setup');

jest.mock('../../config/database', () => ({
  query: jest.fn(),
  pool: { connect: jest.fn() },
}));

jest.mock('../../middleware/auth', () => ({
  authenticate: (req, res, next) => {
    req.user = { id: 'user-123', email: 'test@example.com', role: 'doctor', is_active: true };
    next();
  },
  authorize: (...roles) => (req, res, next) => next(),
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

function makeApp() {
  const app = express();
  app.use(express.json());
  app.use('/', require('../../routes/staff.routes'));
  app.use((err, req, res, next) => res.status(500).json({ error: err.message }));
  return app;
}

beforeEach(() => {
  jest.clearAllMocks();
});

describe('GET /me', () => {
  it('returns 404 when staff record not found', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(makeApp()).get('/me');
    expect(res.status).toBe(404);
    expect(res.body.error).toBe('Staff record not found');
  });

  it('returns staff profile with permissions', async () => {
    query.mockResolvedValueOnce({
      rows: [{
        id: 's-1', entity_user_id: 'u-1', role_name: 'Receptionist',
        permissions: JSON.stringify(['view:appointments']), is_active: true,
        entity_role: 'hospital', entity_email: 'hospital@test.com',
        entity_name: 'City Hospital', first_name: 'Jane', last_name: 'Doe',
      }],
    });
    const res = await request(makeApp()).get('/me');
    expect(res.status).toBe(200);
    expect(res.body.roleTitle).toBe('Receptionist');
    expect(Array.isArray(res.body.permissions)).toBe(true);
  });
});

describe('PUT /me/password', () => {
  it('returns 400 when password too short', async () => {
    const res = await request(makeApp())
      .put('/me/password')
      .send({ newPassword: 'short' });
    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/8 characters/);
  });

  it('updates password successfully', async () => {
    query.mockResolvedValueOnce({ rows: [] }); // UPDATE
    const res = await request(makeApp())
      .put('/me/password')
      .send({ newPassword: 'SecurePass123' });
    expect(res.status).toBe(200);
    expect(res.body.message).toBe('Password updated');
  });
});

describe('GET /team', () => {
  it('returns team members for provider', async () => {
    query.mockResolvedValueOnce({
      rows: [{ id: 's-1', staff_name: 'Bob Smith', role_name: 'Nurse' }],
    });
    const res = await request(makeApp()).get('/team');
    expect(res.status).toBe(200);
    expect(res.body[0].staff_name).toBe('Bob Smith');
  });

  it('returns empty array when no staff', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(makeApp()).get('/team');
    expect(res.status).toBe(200);
    expect(res.body).toEqual([]);
  });
});

describe('POST /team', () => {
  it('returns 400 when staffName missing', async () => {
    const res = await request(makeApp())
      .post('/team')
      .send({ roleName: 'Nurse', staffEmail: 'nurse@test.com' });
    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/staffName and roleName required/);
  });

  it('returns 400 when email missing', async () => {
    const res = await request(makeApp())
      .post('/team')
      .send({ staffName: 'Bob', roleName: 'Nurse' });
    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/Email/);
  });

  it('returns 409 when email already registered', async () => {
    query.mockResolvedValueOnce({ rows: [{ id: 'existing' }] }); // emailCheck
    const res = await request(makeApp())
      .post('/team')
      .send({ staffName: 'Bob Smith', roleName: 'Nurse', staffEmail: 'existing@test.com' });
    expect(res.status).toBe(409);
    expect(res.body.error).toBe('Email already registered');
  });

  it('creates staff member successfully', async () => {
    query
      .mockResolvedValueOnce({ rows: [] }) // emailCheck
      .mockResolvedValueOnce({ rows: [{ id: 'staff-u-1' }] }) // INSERT user
      .mockResolvedValueOnce({ rows: [] }) // INSERT user_profile
      .mockResolvedValueOnce({ rows: [{ id: 's-1', staff_name: 'Bob Smith', role_name: 'Nurse' }] }); // INSERT entity_staff
    const res = await request(makeApp())
      .post('/team')
      .send({ staffName: 'Bob Smith', roleName: 'Nurse', staffEmail: 'bob@test.com', permissions: ['view:appointments'] });
    expect(res.status).toBe(201);
    expect(res.body.staff_name).toBe('Bob Smith');
    expect(res.body).toHaveProperty('tempPassword');
  });
});

describe('PUT /team/:staffId', () => {
  it('returns 404 when staff member not found', async () => {
    query.mockResolvedValueOnce({ rows: [] }); // check
    const res = await request(makeApp())
      .put('/team/s-bad')
      .send({ staffName: 'Bob', roleName: 'Nurse', permissions: [] });
    expect(res.status).toBe(404);
    expect(res.body.error).toBe('Staff member not found');
  });

  it('updates staff member', async () => {
    query
      .mockResolvedValueOnce({ rows: [{ id: 's-1' }] }) // check
      .mockResolvedValueOnce({ rows: [] }); // UPDATE
    const res = await request(makeApp())
      .put('/team/s-1')
      .send({ staffName: 'Bob Updated', roleName: 'Senior Nurse', permissions: ['view:all'] });
    expect(res.status).toBe(200);
    expect(res.body.message).toBe('Staff updated');
  });
});

describe('DELETE /team/:staffId', () => {
  it('returns 404 when staff not found', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(makeApp()).delete('/team/s-bad');
    expect(res.status).toBe(404);
  });

  it('deactivates staff member and their user account', async () => {
    query
      .mockResolvedValueOnce({ rows: [{ id: 's-1', staff_user_id: 'u-staff' }] })
      .mockResolvedValueOnce({ rows: [] }) // UPDATE users
      .mockResolvedValueOnce({ rows: [] }); // UPDATE entity_staff
    const res = await request(makeApp()).delete('/team/s-1');
    expect(res.status).toBe(200);
    expect(res.body.message).toBe('Staff member deactivated');
  });
});

'use strict';

process.env.JWT_SECRET = 'test-jwt-secret-32chars-minimum-ok';
process.env.JWT_REFRESH_SECRET = 'test-refresh-secret-32chars-minok';
process.env.AES_ENCRYPTION_KEY = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa0';
process.env.NODE_ENV = 'test';

jest.mock('../../config/database', () => ({ query: jest.fn() }));

const jwt = require('jsonwebtoken');
const { query } = require('../../config/database');
const { authenticate, authorize } = require('../../middleware/auth');

function mockRes() {
  const res = {};
  res.status = jest.fn().mockReturnValue(res);
  res.json = jest.fn().mockReturnValue(res);
  return res;
}

beforeEach(() => {
  jest.clearAllMocks();
});

describe('authenticate', () => {
  it('returns 401 when no Authorization header', async () => {
    const req = { headers: {} };
    const res = mockRes();
    const next = jest.fn();
    await authenticate(req, res, next);
    expect(res.status).toHaveBeenCalledWith(401);
    expect(res.json).toHaveBeenCalledWith({ error: 'Access token required' });
    expect(next).not.toHaveBeenCalled();
  });

  it('returns 401 when Authorization header does not start with Bearer', async () => {
    const req = { headers: { authorization: 'Basic sometoken' } };
    const res = mockRes();
    const next = jest.fn();
    await authenticate(req, res, next);
    expect(res.status).toHaveBeenCalledWith(401);
    expect(next).not.toHaveBeenCalled();
  });

  it('attaches user to req and calls next on valid token', async () => {
    const token = jwt.sign({ userId: 'u-1', role: 'patient' }, process.env.JWT_SECRET, { expiresIn: '1h' });
    query.mockResolvedValueOnce({
      rows: [{ id: 'u-1', email: 'test@example.com', role: 'patient', is_active: true, preferred_language: 'en' }],
    });
    const req = { headers: { authorization: `Bearer ${token}` } };
    const res = mockRes();
    const next = jest.fn();
    await authenticate(req, res, next);
    expect(next).toHaveBeenCalled();
    expect(req.user).toMatchObject({ id: 'u-1', role: 'patient' });
  });

  it('returns 401 when user not found in DB', async () => {
    const token = jwt.sign({ userId: 'u-gone', role: 'patient' }, process.env.JWT_SECRET, { expiresIn: '1h' });
    query.mockResolvedValueOnce({ rows: [] });
    const req = { headers: { authorization: `Bearer ${token}` } };
    const res = mockRes();
    const next = jest.fn();
    await authenticate(req, res, next);
    expect(res.status).toHaveBeenCalledWith(401);
    expect(res.json).toHaveBeenCalledWith({ error: 'User not found or inactive' });
  });

  it('returns 401 when user is inactive', async () => {
    const token = jwt.sign({ userId: 'u-inactive', role: 'patient' }, process.env.JWT_SECRET, { expiresIn: '1h' });
    query.mockResolvedValueOnce({
      rows: [{ id: 'u-inactive', email: 'test@example.com', role: 'patient', is_active: false }],
    });
    const req = { headers: { authorization: `Bearer ${token}` } };
    const res = mockRes();
    const next = jest.fn();
    await authenticate(req, res, next);
    expect(res.status).toHaveBeenCalledWith(401);
    expect(res.json).toHaveBeenCalledWith({ error: 'User not found or inactive' });
  });

  it('returns 401 with TOKEN_EXPIRED code for expired token', async () => {
    const token = jwt.sign({ userId: 'u-1', role: 'patient' }, process.env.JWT_SECRET, { expiresIn: '-1s' });
    const req = { headers: { authorization: `Bearer ${token}` } };
    const res = mockRes();
    const next = jest.fn();
    await authenticate(req, res, next);
    expect(res.status).toHaveBeenCalledWith(401);
    expect(res.json).toHaveBeenCalledWith({ error: 'Token expired', code: 'TOKEN_EXPIRED' });
  });

  it('returns 401 for invalid/malformed token', async () => {
    const req = { headers: { authorization: 'Bearer this.is.not.a.valid.jwt' } };
    const res = mockRes();
    const next = jest.fn();
    await authenticate(req, res, next);
    expect(res.status).toHaveBeenCalledWith(401);
    expect(res.json).toHaveBeenCalledWith({ error: 'Invalid token' });
  });
});

describe('authorize', () => {
  it('returns 401 when req.user is not set', () => {
    const req = {};
    const res = mockRes();
    const next = jest.fn();
    authorize('admin')(req, res, next);
    expect(res.status).toHaveBeenCalledWith(401);
    expect(res.json).toHaveBeenCalledWith({ error: 'Authentication required' });
    expect(next).not.toHaveBeenCalled();
  });

  it('returns 403 when user role is not in allowed roles', () => {
    const req = { user: { role: 'patient' } };
    const res = mockRes();
    const next = jest.fn();
    authorize('admin', 'doctor')(req, res, next);
    expect(res.status).toHaveBeenCalledWith(403);
    expect(res.json).toHaveBeenCalledWith({ error: 'Insufficient permissions' });
    expect(next).not.toHaveBeenCalled();
  });

  it('calls next when user role matches single allowed role', () => {
    const req = { user: { role: 'admin' } };
    const res = mockRes();
    const next = jest.fn();
    authorize('admin')(req, res, next);
    expect(next).toHaveBeenCalled();
  });

  it('calls next when user role is one of multiple allowed roles', () => {
    const req = { user: { role: 'doctor' } };
    const res = mockRes();
    const next = jest.fn();
    authorize('admin', 'doctor', 'hospital')(req, res, next);
    expect(next).toHaveBeenCalled();
  });

  it('returns 403 for patient role when only admin allowed', () => {
    const req = { user: { role: 'patient' } };
    const res = mockRes();
    const next = jest.fn();
    authorize('admin')(req, res, next);
    expect(res.status).toHaveBeenCalledWith(403);
  });
});

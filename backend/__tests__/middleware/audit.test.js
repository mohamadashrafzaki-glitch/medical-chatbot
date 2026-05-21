'use strict';

require('../setup');

jest.mock('../../config/database', () => ({ query: jest.fn() }));

const { query } = require('../../config/database');
const { autoAudit } = require('../../middleware/audit');

function mockReq(overrides = {}) {
  return {
    method: 'POST',
    originalUrl: '/api/appointments/book',
    ip: '127.0.0.1',
    user: { id: 'user-1' },
    ...overrides,
  };
}

function mockRes(statusCode = 200) {
  let finishCb = null;
  return {
    statusCode,
    on: jest.fn((event, cb) => {
      if (event === 'finish') finishCb = cb;
    }),
    triggerFinish: async () => {
      if (finishCb) await finishCb();
    },
  };
}

beforeEach(() => jest.clearAllMocks());

describe('autoAudit', () => {
  it('calls next immediately', () => {
    const next = jest.fn();
    autoAudit(mockReq(), mockRes(), next);
    expect(next).toHaveBeenCalledTimes(1);
  });

  it('skips finish listener for GET', () => {
    const res = mockRes();
    const next = jest.fn();
    autoAudit(mockReq({ method: 'GET' }), res, next);
    expect(res.on).not.toHaveBeenCalled();
    expect(next).toHaveBeenCalled();
  });

  it('skips finish listener for HEAD', () => {
    const res = mockRes();
    autoAudit(mockReq({ method: 'HEAD' }), res, jest.fn());
    expect(res.on).not.toHaveBeenCalled();
  });

  it('registers finish listener for POST', () => {
    const res = mockRes();
    autoAudit(mockReq({ method: 'POST' }), res, jest.fn());
    expect(res.on).toHaveBeenCalledWith('finish', expect.any(Function));
  });

  it('registers finish listener for PUT', () => {
    const res = mockRes();
    autoAudit(mockReq({ method: 'PUT' }), res, jest.fn());
    expect(res.on).toHaveBeenCalledWith('finish', expect.any(Function));
  });

  it('registers finish listener for PATCH', () => {
    const res = mockRes();
    autoAudit(mockReq({ method: 'PATCH' }), res, jest.fn());
    expect(res.on).toHaveBeenCalledWith('finish', expect.any(Function));
  });

  it('registers finish listener for DELETE', () => {
    const res = mockRes();
    autoAudit(mockReq({ method: 'DELETE' }), res, jest.fn());
    expect(res.on).toHaveBeenCalledWith('finish', expect.any(Function));
  });

  it('inserts audit row with action=create for POST', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = mockRes();
    autoAudit(mockReq({ method: 'POST', originalUrl: '/api/appointments/book' }), res, jest.fn());
    await res.triggerFinish();
    const [, params] = query.mock.calls[0];
    expect(params[0]).toBe('user-1');
    expect(params[1]).toBe('create');
    expect(params[2]).toBe('appointments');
  });

  it('inserts audit row with action=update for PUT', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = mockRes();
    autoAudit(
      mockReq({ method: 'PUT', originalUrl: '/api/pharmacy/inventory/abc-123' }),
      res,
      jest.fn()
    );
    await res.triggerFinish();
    const [, params] = query.mock.calls[0];
    expect(params[1]).toBe('update');
    expect(params[2]).toBe('pharmacy');
  });

  it('inserts audit row with action=update for PATCH', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = mockRes();
    autoAudit(mockReq({ method: 'PATCH', originalUrl: '/api/users/email' }), res, jest.fn());
    await res.triggerFinish();
    const [, params] = query.mock.calls[0];
    expect(params[1]).toBe('update');
    expect(params[2]).toBe('users');
  });

  it('inserts audit row with action=delete for DELETE', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = mockRes();
    autoAudit(
      mockReq({ method: 'DELETE', originalUrl: '/api/medications/med-456' }),
      res,
      jest.fn()
    );
    await res.triggerFinish();
    const [, params] = query.mock.calls[0];
    expect(params[1]).toBe('delete');
    expect(params[2]).toBe('medications');
  });

  it('extracts UUID resource_id from path', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const uuid = '550e8400-e29b-41d4-a716-446655440000';
    const res = mockRes();
    autoAudit(
      mockReq({ method: 'PUT', originalUrl: `/api/appointments/${uuid}/status` }),
      res,
      jest.fn()
    );
    await res.triggerFinish();
    const [, params] = query.mock.calls[0];
    expect(params[3]).toBe(uuid);
  });

  it('extracts numeric resource_id from path', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = mockRes();
    autoAudit(
      mockReq({ method: 'DELETE', originalUrl: '/api/notifications/42' }),
      res,
      jest.fn()
    );
    await res.triggerFinish();
    const [, params] = query.mock.calls[0];
    expect(params[3]).toBe('42');
  });

  it('sets resource_id=null when no ID segment in path', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = mockRes();
    autoAudit(
      mockReq({ method: 'POST', originalUrl: '/api/auth/login' }),
      res,
      jest.fn()
    );
    await res.triggerFinish();
    const [, params] = query.mock.calls[0];
    expect(params[3]).toBeNull();
  });

  it('uses null user_id when req.user is absent', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = mockRes();
    autoAudit(mockReq({ user: undefined }), res, jest.fn());
    await res.triggerFinish();
    const [, params] = query.mock.calls[0];
    expect(params[0]).toBeNull();
  });

  it('strips query string from path stored in details', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = mockRes();
    autoAudit(
      mockReq({ originalUrl: '/api/lab/book?ref=home' }),
      res,
      jest.fn()
    );
    await res.triggerFinish();
    const [, params] = query.mock.calls[0];
    const details = JSON.parse(params[4]);
    expect(details.path).toBe('/api/lab/book');
  });

  it('records response status code in details', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = mockRes(201);
    autoAudit(mockReq(), res, jest.fn());
    await res.triggerFinish();
    const [, params] = query.mock.calls[0];
    const details = JSON.parse(params[4]);
    expect(details.status).toBe(201);
  });

  it('does not throw when DB query rejects', async () => {
    query.mockRejectedValueOnce(new Error('DB down'));
    const consoleSpy = jest.spyOn(console, 'error').mockImplementation(() => {});
    const res = mockRes();
    autoAudit(mockReq(), res, jest.fn());
    await res.triggerFinish();
    expect(consoleSpy).toHaveBeenCalledWith('Audit log error:', 'DB down');
    consoleSpy.mockRestore();
  });
});

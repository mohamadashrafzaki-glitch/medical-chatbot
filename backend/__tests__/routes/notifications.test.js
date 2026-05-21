'use strict';

const request = require('supertest');
const express = require('express');

// ── Mocks ────────────────────────────────────────────────────────────────────

jest.mock('../../config/database', () => ({
  query: jest.fn(),
  pool: { connect: jest.fn() },
}));

jest.mock('../../middleware/auth', () => ({
  authenticate: (req, _res, next) => {
    req.user = { id: 'user-123', email: 'test@example.com', role: 'patient', is_active: true };
    next();
  },
  authorize: (..._roles) => (_req, _res, next) => next(),
}));

const { query } = require('../../config/database');

// ── App factory ──────────────────────────────────────────────────────────────

function makeApp() {
  const app = express();
  app.use(express.json());
  app.use('/', require('../../routes/notifications.routes'));
  app.use((err, _req, res, _next) => res.status(500).json({ error: err.message }));
  return app;
}

// ── Tests ────────────────────────────────────────────────────────────────────

describe('GET / — list notifications', () => {
  let app;

  beforeEach(() => {
    jest.clearAllMocks();
    app = makeApp();
  });

  test('200 — returns array of notifications for authenticated user', async () => {
    query.mockResolvedValueOnce({
      rows: [
        { id: 'notif-1', type: 'appointment', title: 'Confirmed', is_read: false },
        { id: 'notif-2', type: 'update',      title: 'Results',   is_read: true },
      ],
    });

    const res = await request(app).get('/');

    expect(res.status).toBe(200);
    expect(Array.isArray(res.body)).toBe(true);
    expect(res.body).toHaveLength(2);
    expect(res.body[0]).toMatchObject({ id: 'notif-1' });
  });

  test('200 — returns empty array when no notifications exist', async () => {
    query.mockResolvedValueOnce({ rows: [] });

    const res = await request(app).get('/');

    expect(res.status).toBe(200);
    expect(res.body).toEqual([]);
  });

  test('queries with correct user_id parameter', async () => {
    query.mockResolvedValueOnce({ rows: [] });

    await request(app).get('/');

    expect(query).toHaveBeenCalledTimes(1);
    const [sql, params] = query.mock.calls[0];
    expect(sql).toMatch(/user_id = \$1/);
    expect(params).toEqual(['user-123']);
  });

  test('500 — db error propagates via error handler', async () => {
    query.mockRejectedValueOnce(new Error('DB connection lost'));

    const res = await request(app).get('/');

    expect(res.status).toBe(500);
    expect(res.body.error).toBe('DB connection lost');
  });
});

// ────────────────────────────────────────────────────────────────────────────

describe('GET /unread-count', () => {
  let app;

  beforeEach(() => {
    jest.clearAllMocks();
    app = makeApp();
  });

  test('200 — returns numeric count', async () => {
    query.mockResolvedValueOnce({ rows: [{ count: '5' }] });

    const res = await request(app).get('/unread-count');

    expect(res.status).toBe(200);
    expect(res.body).toEqual({ count: 5 });
    expect(typeof res.body.count).toBe('number');
  });

  test('200 — returns 0 when all notifications are read', async () => {
    query.mockResolvedValueOnce({ rows: [{ count: '0' }] });

    const res = await request(app).get('/unread-count');

    expect(res.status).toBe(200);
    expect(res.body.count).toBe(0);
  });

  test('queries only unread notifications for the authenticated user', async () => {
    query.mockResolvedValueOnce({ rows: [{ count: '3' }] });

    await request(app).get('/unread-count');

    const [sql, params] = query.mock.calls[0];
    expect(sql).toMatch(/is_read = false/);
    expect(params).toContain('user-123');
  });

  test('500 — db error propagates', async () => {
    query.mockRejectedValueOnce(new Error('timeout'));

    const res = await request(app).get('/unread-count');

    expect(res.status).toBe(500);
  });
});

// ────────────────────────────────────────────────────────────────────────────

describe('PUT /:id/read', () => {
  let app;

  beforeEach(() => {
    jest.clearAllMocks();
    app = makeApp();
  });

  test('200 — marks notification as read', async () => {
    query.mockResolvedValueOnce({ rows: [] });

    const res = await request(app).put('/notif-1/read');

    expect(res.status).toBe(200);
    expect(res.body.message).toBe('Marked as read');
  });

  test('scopes UPDATE to requesting user', async () => {
    query.mockResolvedValueOnce({ rows: [] });

    await request(app).put('/notif-42/read');

    const [sql, params] = query.mock.calls[0];
    expect(sql).toMatch(/is_read = true/);
    expect(params).toEqual(['notif-42', 'user-123']);
  });

  test('500 — db error propagates', async () => {
    query.mockRejectedValueOnce(new Error('write failed'));

    const res = await request(app).put('/notif-1/read');

    expect(res.status).toBe(500);
  });
});

// ────────────────────────────────────────────────────────────────────────────

describe('PUT /mark-all-read', () => {
  let app;

  beforeEach(() => {
    jest.clearAllMocks();
    app = makeApp();
  });

  test('200 — marks all notifications read for user', async () => {
    query.mockResolvedValueOnce({ rows: [] });

    const res = await request(app).put('/mark-all-read');

    expect(res.status).toBe(200);
    expect(res.body.message).toBe('All notifications marked as read');
  });

  test('passes user_id to UPDATE query', async () => {
    query.mockResolvedValueOnce({ rows: [] });

    await request(app).put('/mark-all-read');

    const [sql, params] = query.mock.calls[0];
    expect(sql).toMatch(/is_read = true/);
    expect(params).toEqual(['user-123']);
  });

  test('500 — db error propagates', async () => {
    query.mockRejectedValueOnce(new Error('lock timeout'));

    const res = await request(app).put('/mark-all-read');

    expect(res.status).toBe(500);
  });
});

// ────────────────────────────────────────────────────────────────────────────

describe('DELETE /:id', () => {
  let app;

  beforeEach(() => {
    jest.clearAllMocks();
    app = makeApp();
  });

  test('200 — deletes notification owned by user', async () => {
    query.mockResolvedValueOnce({ rows: [] });

    const res = await request(app).delete('/notif-1');

    expect(res.status).toBe(200);
    expect(res.body.message).toBe('Notification deleted');
  });

  test('scopes DELETE to requesting user', async () => {
    query.mockResolvedValueOnce({ rows: [] });

    await request(app).delete('/notif-99');

    const [sql, params] = query.mock.calls[0];
    expect(sql).toMatch(/DELETE FROM notifications/);
    expect(params).toEqual(['notif-99', 'user-123']);
  });

  test('500 — db error propagates', async () => {
    query.mockRejectedValueOnce(new Error('foreign key violation'));

    const res = await request(app).delete('/notif-1');

    expect(res.status).toBe(500);
  });
});

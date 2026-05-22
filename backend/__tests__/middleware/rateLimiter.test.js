'use strict';

require('../setup');

const request = require('supertest');
const express = require('express');

// ── Configuration unit tests (mock express-rate-limit to capture options) ──

describe('rateLimiter configuration', () => {
  let mockRateLimit;

  beforeEach(() => {
    jest.resetModules();
    mockRateLimit = jest.fn((opts) => {
      const mw = (_req, _res, next) => next();
      mw._opts = opts;
      return mw;
    });
    jest.doMock('express-rate-limit', () => mockRateLimit);
  });

  afterEach(() => {
    jest.dontMock('express-rate-limit');
    jest.resetModules();
  });

  it('globalRateLimiter: 15min window, 200 max, RateLimit headers', () => {
    require('../../middleware/rateLimiter');
    const opts = mockRateLimit.mock.calls[0][0];
    expect(opts.windowMs).toBe(15 * 60 * 1000);
    expect(opts.max).toBe(200);
    expect(opts.standardHeaders).toBe(true);
    expect(opts.legacyHeaders).toBe(false);
  });

  it('authRateLimiter: 15min window, 10 max, brute-force message', () => {
    require('../../middleware/rateLimiter');
    const opts = mockRateLimit.mock.calls[1][0];
    expect(opts.windowMs).toBe(15 * 60 * 1000);
    expect(opts.max).toBe(10);
    expect(opts.message.error).toMatch(/login attempt/i);
    expect(opts.standardHeaders).toBe(true);
    expect(opts.legacyHeaders).toBe(false);
  });

  it('chatRateLimiter: 1min window, 60 max, chat message', () => {
    require('../../middleware/rateLimiter');
    const opts = mockRateLimit.mock.calls[2][0];
    expect(opts.windowMs).toBe(60 * 1000);
    expect(opts.max).toBe(60);
    expect(opts.message.error).toMatch(/rate limit/i);
    expect(opts.standardHeaders).toBe(true);
    expect(opts.legacyHeaders).toBe(false);
  });

  it('respects env var overrides for all three limiters', () => {
    process.env.RATE_LIMIT_MAX = '100';
    process.env.RATE_LIMIT_AUTH_MAX = '5';
    process.env.RATE_LIMIT_CHAT_MAX = '30';
    require('../../middleware/rateLimiter');
    expect(mockRateLimit.mock.calls[0][0].max).toBe(100);
    expect(mockRateLimit.mock.calls[1][0].max).toBe(5);
    expect(mockRateLimit.mock.calls[2][0].max).toBe(30);
    delete process.env.RATE_LIMIT_MAX;
    delete process.env.RATE_LIMIT_AUTH_MAX;
    delete process.env.RATE_LIMIT_CHAT_MAX;
  });
});

// ── Bucket isolation integration test (real express-rate-limit) ──

describe('rateLimiter bucket isolation', () => {
  beforeEach(() => {
    jest.resetModules();
    process.env.RATE_LIMIT_AUTH_MAX = '2';
    process.env.RATE_LIMIT_CHAT_MAX = '2';
    process.env.RATE_LIMIT_MAX = '10';
  });

  afterEach(() => {
    delete process.env.RATE_LIMIT_AUTH_MAX;
    delete process.env.RATE_LIMIT_CHAT_MAX;
    delete process.env.RATE_LIMIT_MAX;
    jest.resetModules();
  });

  it('authRateLimiter blocks after limit while chatRateLimiter remains open', async () => {
    const { authRateLimiter, chatRateLimiter } = require('../../middleware/rateLimiter');

    const app = express();
    app.use('/auth', authRateLimiter, (_req, res) => res.json({ ok: true }));
    app.use('/chat', chatRateLimiter, (_req, res) => res.json({ ok: true }));

    // Exhaust the auth bucket (max=2)
    await request(app).get('/auth');
    await request(app).get('/auth');
    const authBlocked = await request(app).get('/auth');
    expect(authBlocked.status).toBe(429);
    expect(authBlocked.body.error).toMatch(/login attempt/i);

    // Chat bucket is independent — still open
    const chatOk = await request(app).get('/chat');
    expect(chatOk.status).toBe(200);
  });

  it('chatRateLimiter blocks after limit while authRateLimiter remains open', async () => {
    const { authRateLimiter, chatRateLimiter } = require('../../middleware/rateLimiter');

    const app = express();
    app.use('/auth', authRateLimiter, (_req, res) => res.json({ ok: true }));
    app.use('/chat', chatRateLimiter, (_req, res) => res.json({ ok: true }));

    // Exhaust the chat bucket (max=2)
    await request(app).get('/chat');
    await request(app).get('/chat');
    const chatBlocked = await request(app).get('/chat');
    expect(chatBlocked.status).toBe(429);

    // Auth bucket is independent — still open
    const authOk = await request(app).get('/auth');
    expect(authOk.status).toBe(200);
  });

  it('globalRateLimiter is separate from per-route limiters', async () => {
    const { globalRateLimiter, authRateLimiter } = require('../../middleware/rateLimiter');

    const app = express();
    app.use(globalRateLimiter);
    app.use('/auth', authRateLimiter, (_req, res) => res.json({ ok: true }));
    app.use('/other', (_req, res) => res.json({ ok: true }));

    // Exhaust auth bucket but not global (max=10)
    await request(app).get('/auth');
    await request(app).get('/auth');
    const authBlocked = await request(app).get('/auth');
    expect(authBlocked.status).toBe(429);

    // /other still served — global bucket not exhausted
    const otherOk = await request(app).get('/other');
    expect(otherOk.status).toBe(200);
  });
});

// ── Brute-force protection on POST /api/auth/login ──

describe('brute-force protection on POST /api/auth/login', () => {
  beforeEach(() => {
    jest.resetModules();
    process.env.RATE_LIMIT_AUTH_MAX = '3';
  });

  afterEach(() => {
    delete process.env.RATE_LIMIT_AUTH_MAX;
    jest.resetModules();
  });

  it('returns 429 after exceeding the login attempt limit', async () => {
    const { authRateLimiter } = require('../../middleware/rateLimiter');
    const app = express();
    app.use(express.json());
    app.post('/api/auth/login', authRateLimiter, (_req, res) => res.json({ ok: true }));

    // Exhaust the bucket (max=3)
    await request(app).post('/api/auth/login').send({ email: 'a@b.com', password: 'wrong' });
    await request(app).post('/api/auth/login').send({ email: 'a@b.com', password: 'wrong' });
    await request(app).post('/api/auth/login').send({ email: 'a@b.com', password: 'wrong' });

    // 4th request is blocked
    const blocked = await request(app).post('/api/auth/login').send({ email: 'a@b.com', password: 'wrong' });
    expect(blocked.status).toBe(429);
    expect(blocked.body.error).toMatch(/login attempt/i);
  });

  it('includes RateLimit-Limit header when blocked', async () => {
    const { authRateLimiter } = require('../../middleware/rateLimiter');
    const app = express();
    app.post('/api/auth/login', authRateLimiter, (_req, res) => res.json({ ok: true }));

    for (let i = 0; i < 3; i++) {
      await request(app).post('/api/auth/login');
    }
    const blocked = await request(app).post('/api/auth/login');
    expect(blocked.status).toBe(429);
    // standardHeaders: true means RateLimit-* headers are present
    expect(blocked.headers['ratelimit-limit']).toBeDefined();
  });

  it('allows requests within the rate limit', async () => {
    const { authRateLimiter } = require('../../middleware/rateLimiter');
    const app = express();
    app.post('/api/auth/login', authRateLimiter, (_req, res) => res.json({ ok: true }));

    const r1 = await request(app).post('/api/auth/login');
    const r2 = await request(app).post('/api/auth/login');
    const r3 = await request(app).post('/api/auth/login');
    expect(r1.status).toBe(200);
    expect(r2.status).toBe(200);
    expect(r3.status).toBe(200);
  });
});

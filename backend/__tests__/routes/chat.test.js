'use strict';

require('../setup');

jest.mock('../../config/database', () => ({
  query: jest.fn(),
  pool: { connect: jest.fn() },
}));

jest.mock('../../middleware/auth', () => ({
  authenticate: (req, res, next) => {
    req.user = { id: 'user-123', email: 'test@example.com', role: 'patient', is_active: true };
    next();
  },
  authorize: (...roles) => (req, res, next) => next(),
}));

jest.mock('../../middleware/validation', () => ({
  validate: () => (req, res, next) => next(),
  schemas: {},
}));

// Mock rate limiter to pass through
jest.mock('../../middleware/rateLimiter', () => ({
  chatRateLimiter: (req, res, next) => next(),
  globalRateLimiter: (req, res, next) => next(),
  authRateLimiter: (req, res, next) => next(),
}));

// Mock Gemini AI
const mockSendMessage = jest.fn();
const mockStartChat = jest.fn().mockReturnValue({ sendMessage: mockSendMessage });
const mockGetGenerativeModel = jest.fn().mockReturnValue({
  startChat: mockStartChat,
  generateContent: jest.fn(),
});

jest.mock('@google/generative-ai', () => ({
  GoogleGenerativeAI: jest.fn().mockImplementation(() => ({
    getGenerativeModel: mockGetGenerativeModel,
  })),
}));

const request = require('supertest');
const express = require('express');
const { query } = require('../../config/database');

function makeApp() {
  const app = express();
  app.use(express.json());
  app.use('/', require('../../routes/chat.routes'));
  app.use((err, req, res, next) => res.status(500).json({ error: err.message }));
  return app;
}

beforeEach(() => {
  jest.clearAllMocks();
});

describe('POST /message', () => {
  it('creates new session and returns AI response', async () => {
    query
      .mockResolvedValueOnce({ rows: [{ id: 'sess-1' }] }) // INSERT session
      .mockResolvedValueOnce({ rows: [] }) // INSERT user message
      .mockResolvedValueOnce({ rows: [] }) // chat history
      .mockResolvedValueOnce({ rows: [] }) // INSERT AI response
      .mockResolvedValueOnce({ rows: [] }); // UPDATE session title

    mockSendMessage.mockResolvedValueOnce({
      response: { text: () => 'This could be seasonal allergies.' },
    });

    const res = await request(makeApp())
      .post('/message')
      .send({ message: 'I have a headache' });

    expect(res.status).toBe(200);
    expect(res.body.sessionId).toBe('sess-1');
    expect(res.body.response).toBe('This could be seasonal allergies.');
  });

  it('uses existing session when sessionId provided', async () => {
    query
      .mockResolvedValueOnce({ rows: [] }) // INSERT user message
      .mockResolvedValueOnce({ rows: [{ role: 'user', content: 'hello' }] }) // history
      .mockResolvedValueOnce({ rows: [] }); // INSERT AI response

    mockSendMessage.mockResolvedValueOnce({
      response: { text: () => 'Hello! How can I help?' },
    });

    const res = await request(makeApp())
      .post('/message')
      .send({ sessionId: 'sess-existing', message: 'Hello' });

    expect(res.status).toBe(200);
    expect(res.body.sessionId).toBe('sess-existing');
  });

  it('handles quota error gracefully', async () => {
    query
      .mockResolvedValueOnce({ rows: [{ id: 'sess-1' }] })
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [] });

    mockSendMessage.mockRejectedValueOnce(new Error('429: quota exceeded RESOURCE_EXHAUSTED'));

    const res = await request(makeApp())
      .post('/message')
      .send({ message: 'hello' });

    expect(res.status).toBe(200);
    expect(res.body.response).toMatch(/temporarily unavailable/);
  });

  it('handles generic AI error gracefully', async () => {
    query
      .mockResolvedValueOnce({ rows: [{ id: 'sess-1' }] })
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [] });

    mockSendMessage.mockRejectedValueOnce(new Error('network error'));

    const res = await request(makeApp())
      .post('/message')
      .send({ message: 'hello' });

    expect(res.status).toBe(200);
    expect(res.body.response).toMatch(/temporary issue/);
  });
});

describe('GET /sessions', () => {
  it('returns user chat sessions', async () => {
    query.mockResolvedValueOnce({
      rows: [{ id: 'sess-1', title: 'Headache question', updated_at: new Date() }],
    });
    const res = await request(makeApp()).get('/sessions');
    expect(res.status).toBe(200);
    expect(res.body[0].title).toBe('Headache question');
  });

  it('returns empty array when no sessions', async () => {
    query.mockResolvedValueOnce({ rows: [] });
    const res = await request(makeApp()).get('/sessions');
    expect(res.status).toBe(200);
    expect(res.body).toEqual([]);
  });
});

describe('GET /sessions/:id/messages', () => {
  it('returns messages for owned session', async () => {
    query
      .mockResolvedValueOnce({ rows: [{ id: 'sess-1' }] }) // ownership check
      .mockResolvedValueOnce({
        rows: [
          { id: 'm-1', role: 'user', content: 'I have a headache' },
          { id: 'm-2', role: 'assistant', content: 'Stay hydrated.' },
        ],
      });
    const res = await request(makeApp()).get('/sessions/sess-1/messages');
    expect(res.status).toBe(200);
    expect(res.body).toHaveLength(2);
    expect(res.body[0].role).toBe('user');
  });

  it('returns empty array when session has no messages', async () => {
    query
      .mockResolvedValueOnce({ rows: [{ id: 'sess-new' }] }) // ownership check
      .mockResolvedValueOnce({ rows: [] }); // messages
    const res = await request(makeApp()).get('/sessions/sess-new/messages');
    expect(res.status).toBe(200);
    expect(res.body).toEqual([]);
  });

  it('returns 404 when session does not belong to the caller', async () => {
    query.mockResolvedValueOnce({ rows: [] }); // ownership check: not found
    const res = await request(makeApp()).get('/sessions/other-user-sess/messages');
    expect(res.status).toBe(404);
  });
});

describe('POST /sessions/:id/summarize', () => {
  it('generates and saves summary', async () => {
    query
      .mockResolvedValueOnce({ rows: [{ role: 'user', content: 'headache' }] }) // messages
      .mockResolvedValueOnce({ rows: [{ id: 'sum-1', title: 'Headache Chat' }] }); // INSERT summary

    const mockGenerateContent = jest.fn().mockResolvedValueOnce({
      response: {
        text: () => '{"title":"Headache Chat","symptoms":"headache","recommendations":"rest","alert":""}',
      },
    });
    mockGetGenerativeModel.mockReturnValueOnce({ generateContent: mockGenerateContent });

    const res = await request(makeApp()).post('/sessions/sess-1/summarize');
    expect(res.status).toBe(200);
    expect(res.body.title).toBe('Headache Chat');
  });
});

describe('GET /summaries', () => {
  it('returns chat summaries for user', async () => {
    query.mockResolvedValueOnce({ rows: [{ id: 'sum-1', title: 'Headache Session' }] });
    const res = await request(makeApp()).get('/summaries');
    expect(res.status).toBe(200);
    expect(res.body[0].title).toBe('Headache Session');
  });
});

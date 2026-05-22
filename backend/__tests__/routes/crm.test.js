'use strict';

require('../setup');

// ─── Mocks ────────────────────────────────────────────────────────────────────

const mockQuery = jest.fn();
const mockClientQuery = jest.fn();
const mockRelease = jest.fn();
const mockConnect = jest.fn().mockResolvedValue({
  query: mockClientQuery,
  release: mockRelease,
});

jest.mock('../../config/database', () => ({
  query: mockQuery,
  pool: { query: mockQuery, connect: mockConnect },
}));

jest.mock('../../middleware/auth', () => ({
  authenticate: (req, res, next) => {
    req.user = { id: 'doctor-1', role: 'doctor' };
    next();
  },
  authorize: (...roles) => (req, res, next) => next(),
}));

jest.mock('../../middleware/premium', () => ({
  requirePremium: (req, res, next) => next(),
}));

jest.mock('../../middleware/audit', () => ({
  logAudit: jest.fn().mockResolvedValue(undefined),
}));

jest.mock('../../utils/fcm', () => ({ sendPushToUser: jest.fn() }));

const request = require('supertest');
const express = require('express');

function makeApp() {
  const app = express();
  app.use(express.json());
  app.use('/', require('../../routes/crm.routes'));
  app.use((err, req, res, next) => res.status(500).json({ error: err.message }));
  return app;
}

beforeEach(() => {
  jest.clearAllMocks();
  mockClientQuery.mockResolvedValue({ rows: [] });
});

// ─── GET /contacts ────────────────────────────────────────────────────────────

describe('GET /contacts', () => {
  it('returns 200 with contacts array', async () => {
    const contacts = [{ id: 'c-1', full_name: 'Sara H.', pipeline_stage: 'new_patient' }];
    mockQuery
      .mockResolvedValueOnce({ rows: contacts })
      .mockResolvedValueOnce({ rows: [{ count: '1' }] });
    const res = await request(makeApp()).get('/contacts');
    expect(res.status).toBe(200);
    expect(Array.isArray(res.body.contacts)).toBe(true);
    expect(res.body.total).toBe(1);
  });

  it('filters by stage', async () => {
    mockQuery
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [{ count: '0' }] });
    const res = await request(makeApp()).get('/contacts?stage=stable');
    expect(res.status).toBe(200);
    expect(mockQuery.mock.calls[0][0]).toContain('pipeline_stage');
  });
});

// ─── POST /contacts ───────────────────────────────────────────────────────────

describe('POST /contacts', () => {
  it('returns 400 when full_name missing', async () => {
    const res = await request(makeApp()).post('/contacts').send({ phone: '+1555000001' });
    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/full_name/i);
  });

  it('returns 409 on duplicate phone', async () => {
    mockQuery
      .mockResolvedValueOnce({ rows: [{ stage_key: 'new_patient' }] })
      .mockResolvedValueOnce({ rows: [{ stage_key: 'new_patient' }] })
      .mockResolvedValueOnce({ rows: [{ id: 'existing-c-1' }] });
    const res = await request(makeApp()).post('/contacts').send({ full_name: 'Dupe', phone: '+1555000001' });
    expect(res.status).toBe(409);
    expect(res.body.existing_id).toBe('existing-c-1');
  });

  it('returns 201 on valid contact', async () => {
    const contact = { id: 'new-c-1', full_name: 'Sara H.', pipeline_stage: 'new_patient' };
    mockQuery
      .mockResolvedValueOnce({ rows: [{ stage_key: 'new_patient' }] })
      .mockResolvedValueOnce({ rows: [{ stage_key: 'new_patient' }] })
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [contact] });
    const res = await request(makeApp()).post('/contacts').send({ full_name: 'Sara H.', phone: '+1555000099' });
    expect(res.status).toBe(201);
    expect(res.body.contact.id).toBe('new-c-1');
  });
});

// ─── GET /contacts/:id ────────────────────────────────────────────────────────

describe('GET /contacts/:id', () => {
  it('returns 200 with contact detail', async () => {
    mockQuery
      .mockResolvedValueOnce({ rows: [{ id: 'c-1', full_name: 'Sara H.' }] })
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [] });
    const res = await request(makeApp()).get('/contacts/c-1');
    expect(res.status).toBe(200);
    expect(res.body.contact.id).toBe('c-1');
    expect(Array.isArray(res.body.interactions)).toBe(true);
    expect(Array.isArray(res.body.tasks)).toBe(true);
  });

  it('returns 404 when not owned (row-level isolation)', async () => {
    mockQuery.mockResolvedValueOnce({ rows: [] });
    const res = await request(makeApp()).get('/contacts/other-c-1');
    expect(res.status).toBe(404);
  });
});

// ─── PUT /contacts/:id/stage ──────────────────────────────────────────────────

describe('PUT /contacts/:id/stage', () => {
  it('returns 200 on valid stage move, auto_task null', async () => {
    mockClientQuery
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [{ id: 'c-1', owner_role: 'doctor' }] })
      .mockResolvedValueOnce({ rows: [{ stage_key: 'first_visit' }] })
      .mockResolvedValueOnce({ rows: [{ id: 'c-1', pipeline_stage: 'first_visit' }] })
      .mockResolvedValueOnce({ rows: [] });
    const res = await request(makeApp()).put('/contacts/c-1/stage').send({ stage_key: 'first_visit' });
    expect(res.status).toBe(200);
    expect(res.body.contact.pipeline_stage).toBe('first_visit');
    expect(res.body.auto_task).toBeNull();
  });

  it('creates auto-task for needs_followup trigger stage', async () => {
    const task = { id: 't-1', title: 'Schedule follow-up appointment', auto_created: true };
    mockClientQuery
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [{ id: 'c-1', owner_role: 'doctor' }] })
      .mockResolvedValueOnce({ rows: [{ stage_key: 'needs_followup' }] })
      .mockResolvedValueOnce({ rows: [{ id: 'c-1', pipeline_stage: 'needs_followup' }] })
      .mockResolvedValueOnce({ rows: [task] })
      .mockResolvedValueOnce({ rows: [] });
    const res = await request(makeApp()).put('/contacts/c-1/stage').send({ stage_key: 'needs_followup' });
    expect(res.status).toBe(200);
    expect(res.body.auto_task.auto_created).toBe(true);
    expect(res.body.auto_task.title).toBe('Schedule follow-up appointment');
  });

  it('returns 400 on invalid stage_key', async () => {
    mockClientQuery
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [{ id: 'c-1', owner_role: 'doctor' }] })
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [] });
    const res = await request(makeApp()).put('/contacts/c-1/stage').send({ stage_key: 'bad_stage' });
    expect(res.status).toBe(400);
  });

  it('returns 400 when stage_key missing', async () => {
    const res = await request(makeApp()).put('/contacts/c-1/stage').send({});
    expect(res.status).toBe(400);
  });

  it('returns 404 when contact not found', async () => {
    mockClientQuery
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [] });
    const res = await request(makeApp()).put('/contacts/ghost/stage').send({ stage_key: 'first_visit' });
    expect(res.status).toBe(404);
  });
});

// ─── DELETE /contacts/:id ─────────────────────────────────────────────────────

describe('DELETE /contacts/:id', () => {
  it('returns 200 on soft delete', async () => {
    mockQuery.mockResolvedValueOnce({ rows: [{ id: 'c-1' }] });
    const res = await request(makeApp()).delete('/contacts/c-1');
    expect(res.status).toBe(200);
    expect(res.body.deleted).toBe(true);
  });

  it('returns 404 when not found', async () => {
    mockQuery.mockResolvedValueOnce({ rows: [] });
    const res = await request(makeApp()).delete('/contacts/ghost');
    expect(res.status).toBe(404);
  });
});

// ─── POST /contacts/import ────────────────────────────────────────────────────

describe('POST /contacts/import', () => {
  it('returns 200 with import counts for valid CSV', async () => {
    mockQuery
      .mockResolvedValueOnce({ rows: [{ stage_key: 'new_patient' }] })
      .mockResolvedValueOnce({ rowCount: 1 })
      .mockResolvedValueOnce({ rowCount: 1 });
    const csv = 'full_name,phone,email\nAlice,+1555000001,alice@test.com\nBob,+1555000002,';
    const res = await request(makeApp())
      .post('/contacts/import')
      .attach('file', Buffer.from(csv), { filename: 'test.csv', contentType: 'text/csv' });
    expect(res.status).toBe(200);
    expect(res.body).toHaveProperty('imported');
    expect(res.body).toHaveProperty('skipped');
    expect(res.body).toHaveProperty('errors');
  });

  it('returns 400 when CSV exceeds 500 rows', async () => {
    mockQuery.mockResolvedValueOnce({ rows: [{ stage_key: 'new_patient' }] });
    const header = 'full_name,phone\n';
    const rows = Array.from({ length: 501 }, (_, i) => `Patient ${i},+155500${String(i).padStart(4, '0')}`).join('\n');
    const res = await request(makeApp())
      .post('/contacts/import')
      .attach('file', Buffer.from(header + rows), { filename: 'big.csv', contentType: 'text/csv' });
    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/500/);
  });

  it('returns 400 when no file attached', async () => {
    const res = await request(makeApp()).post('/contacts/import');
    expect(res.status).toBe(400);
  });
});

// ─── POST /contacts/:id/interactions ──────────────────────────────────────────

describe('POST /contacts/:id/interactions', () => {
  it('returns 201 on valid interaction log', async () => {
    const interaction = { id: 'i-1', type: 'call', contact_id: 'c-1' };
    mockQuery
      .mockResolvedValueOnce({ rows: [{ id: 'c-1' }] })
      .mockResolvedValueOnce({ rows: [interaction] });
    const res = await request(makeApp())
      .post('/contacts/c-1/interactions')
      .send({ type: 'call', notes: 'Spoke 5 min' });
    expect(res.status).toBe(201);
    expect(res.body.interaction.type).toBe('call');
  });

  it('returns 400 on invalid interaction type', async () => {
    mockQuery.mockResolvedValueOnce({ rows: [{ id: 'c-1' }] });
    const res = await request(makeApp())
      .post('/contacts/c-1/interactions')
      .send({ type: 'invalid_type' });
    expect(res.status).toBe(400);
  });
});

// ─── GET /tasks ───────────────────────────────────────────────────────────────

describe('GET /tasks', () => {
  it('returns 200 with tasks array', async () => {
    mockQuery.mockResolvedValueOnce({ rows: [{ id: 't-1', title: 'Call patient', done: false }] });
    const res = await request(makeApp()).get('/tasks');
    expect(res.status).toBe(200);
    expect(Array.isArray(res.body.tasks)).toBe(true);
  });
});

// ─── GET /stages ──────────────────────────────────────────────────────────────

describe('GET /stages', () => {
  it('returns 200 with stages for role', async () => {
    mockQuery.mockResolvedValueOnce({ rows: [{ id: 's-1', stage_key: 'new_patient', role: 'doctor' }] });
    const res = await request(makeApp()).get('/stages');
    expect(res.status).toBe(200);
    expect(Array.isArray(res.body.stages)).toBe(true);
  });
});

// ─── GET /analytics ───────────────────────────────────────────────────────────

describe('GET /analytics', () => {
  it('returns 200 with correct shape', async () => {
    mockQuery
      .mockResolvedValueOnce({ rows: [{ pipeline_stage: 'new_patient', count: '3' }] })
      .mockResolvedValueOnce({ rows: [{ done_count: '2', total_count: '5' }] })
      .mockResolvedValueOnce({ rows: [{ type: 'call', count: '4' }] })
      .mockResolvedValueOnce({ rows: [{ total: '500.00' }] })
      .mockResolvedValueOnce({ rows: [{ pipeline_stage: 'new_patient', avg_days: '3.5' }] });
    const res = await request(makeApp()).get('/analytics');
    expect(res.status).toBe(200);
    expect(res.body).toHaveProperty('stage_distribution');
    expect(res.body).toHaveProperty('task_completion');
    expect(res.body.task_completion.rate).toBe(40);
    expect(res.body).toHaveProperty('revenue_total');
    expect(res.body.revenue_total).toBe(500);
    expect(res.body).toHaveProperty('period_days');
  });
});

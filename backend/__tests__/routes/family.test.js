require('../setup');
const request = require('supertest');
const express = require('express');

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

jest.mock('../../utils/mailer', () => ({
  sendMail: jest.fn().mockResolvedValue(true),
}));

const { query } = require('../../config/database');
const { sendMail } = require('../../utils/mailer');

function makeApp() {
  const app = express();
  app.use(express.json());
  app.use('/', require('../../routes/family.routes'));
  app.use((err, req, res, next) => res.status(500).json({ error: err.message }));
  return app;
}

describe('Family Routes', () => {
  let app;

  beforeEach(() => {
    jest.clearAllMocks();
    query.mockResolvedValue({ rows: [] });
    app = makeApp();
  });

  describe('GET /members', () => {
    it('returns list of family members', async () => {
      const members = [{ id: 'fm-1', display_name: 'Jane Doe', relationship: 'spouse' }];
      query.mockResolvedValueOnce({ rows: members });

      const res = await request(app).get('/members');

      expect(res.status).toBe(200);
      expect(res.body).toEqual(members);
      expect(query.mock.calls[0][1]).toContain('user-123');
    });

    it('returns empty array when no family members exist', async () => {
      query.mockResolvedValueOnce({ rows: [] });

      const res = await request(app).get('/members');

      expect(res.status).toBe(200);
      expect(res.body).toEqual([]);
    });

    it('propagates db error', async () => {
      query.mockRejectedValueOnce(new Error('db error'));

      const res = await request(app).get('/members');

      expect(res.status).toBe(500);
    });
  });

  describe('POST /members', () => {
    const payload = { name: 'John Doe', relationship: 'parent', dateOfBirth: '1960-01-01', bloodType: 'O+', primaryDoctor: 'Dr. Adams' };

    it('adds a family member and returns 201', async () => {
      const created = { id: 'fm-new', primary_user_id: 'user-123', ...payload };
      query.mockResolvedValueOnce({ rows: [created] });

      const res = await request(app).post('/members').send(payload);

      expect(res.status).toBe(201);
      expect(res.body).toEqual(created);
      expect(query.mock.calls[0][1][0]).toBe('user-123');
    });

    it('propagates db error on insert', async () => {
      query.mockRejectedValueOnce(new Error('insert failed'));

      const res = await request(app).post('/members').send(payload);

      expect(res.status).toBe(500);
    });
  });

  describe('POST /invite', () => {
    it('returns 400 when contact is missing', async () => {
      const res = await request(app).post('/invite').send({ relationship: 'sibling' });

      expect(res.status).toBe(400);
      expect(res.body.error).toMatch(/email address is required/i);
    });

    it('returns 400 when contact has no @ sign', async () => {
      const res = await request(app).post('/invite').send({ contact: 'notanemail', relationship: 'sibling' });

      expect(res.status).toBe(400);
      expect(res.body.error).toMatch(/valid email/i);
    });

    it('returns 400 when user tries to invite themselves', async () => {
      // inviter profile query
      query.mockResolvedValueOnce({ rows: [{ first_name: 'Test', last_name: 'User' }] });
      // existing account query — same user id
      query.mockResolvedValueOnce({ rows: [{ id: 'user-123' }] });

      const res = await request(app).post('/invite').send({ contact: 'test@example.com', relationship: 'sibling' });

      expect(res.status).toBe(400);
      expect(res.body.error).toMatch(/cannot invite yourself/i);
    });

    it('returns 409 on duplicate pending invitation', async () => {
      // inviter profile
      query.mockResolvedValueOnce({ rows: [{ first_name: 'Test', last_name: 'User' }] });
      // existing account (different user)
      query.mockResolvedValueOnce({ rows: [] });
      // duplicate invitation check
      query.mockResolvedValueOnce({ rows: [{ id: 'inv-existing' }] });

      const res = await request(app).post('/invite').send({ contact: 'other@example.com', relationship: 'parent' });

      expect(res.status).toBe(409);
      expect(res.body.error).toMatch(/pending invitation already exists/i);
    });

    it('sends invitation and returns 201 for new external email', async () => {
      // inviter profile
      query.mockResolvedValueOnce({ rows: [{ first_name: 'Alice', last_name: 'Smith' }] });
      // existing account check — no account
      query.mockResolvedValueOnce({ rows: [] });
      // duplicate invite check — none
      query.mockResolvedValueOnce({ rows: [] });
      // insert invitation
      query.mockResolvedValueOnce({ rows: [{ id: 'inv-1' }] });
      // inviter notification
      query.mockResolvedValueOnce({ rows: [] });

      const res = await request(app).post('/invite').send({ contact: 'newuser@example.com', relationship: 'sibling' });

      expect(res.status).toBe(201);
      expect(res.body.message).toMatch(/invitation sent/i);
      expect(sendMail).toHaveBeenCalledWith(expect.objectContaining({ to: 'newuser@example.com' }));
    });

    it('also inserts in-app notification when invitee has a MediMe account', async () => {
      // inviter profile
      query.mockResolvedValueOnce({ rows: [{ first_name: 'Bob', last_name: 'Jones' }] });
      // existing account — different user
      query.mockResolvedValueOnce({ rows: [{ id: 'user-456' }] });
      // duplicate invite check — none
      query.mockResolvedValueOnce({ rows: [] });
      // already a family member check — not yet
      query.mockResolvedValueOnce({ rows: [] });
      // insert invitation
      query.mockResolvedValueOnce({ rows: [{ id: 'inv-2' }] });
      // in-app notification to invitee
      query.mockResolvedValueOnce({ rows: [] });
      // inviter notification
      query.mockResolvedValueOnce({ rows: [] });

      const res = await request(app).post('/invite').send({ contact: 'existing@example.com', relationship: 'child' });

      expect(res.status).toBe(201);
      // notifications: one to invitee, one to inviter → 6 total calls (profile, existing, dup, family-dup, insert-inv, notif-invitee, notif-inviter) = 7
      expect(query).toHaveBeenCalledTimes(7);
    });
  });

  describe('GET /invitations/sent', () => {
    it('returns sent pending invitations', async () => {
      const invites = [{ id: 'inv-1', email: 'a@b.com', status: 'pending' }];
      query.mockResolvedValueOnce({ rows: invites });

      const res = await request(app).get('/invitations/sent');

      expect(res.status).toBe(200);
      expect(res.body).toEqual(invites);
    });
  });

  describe('DELETE /invitations/:id/cancel', () => {
    it('cancels a pending invitation', async () => {
      query.mockResolvedValueOnce({ rows: [{ id: 'inv-1' }] });

      const res = await request(app).delete('/invitations/inv-1/cancel');

      expect(res.status).toBe(200);
      expect(res.body.message).toMatch(/cancelled/i);
    });

    it('returns 404 when invitation not found or already resolved', async () => {
      query.mockResolvedValueOnce({ rows: [] });

      const res = await request(app).delete('/invitations/bad-id/cancel');

      expect(res.status).toBe(404);
      expect(res.body.error).toMatch(/not found/i);
    });
  });

  describe('GET /invitations/received', () => {
    it('returns received pending invitations', async () => {
      const received = [{ id: 'inv-2', relationship: 'sibling', inviter_email: 'sender@example.com' }];
      query.mockResolvedValueOnce({ rows: received });

      const res = await request(app).get('/invitations/received');

      expect(res.status).toBe(200);
      expect(res.body).toEqual(received);
    });
  });

  describe('POST /accept-invitation', () => {
    it('returns 400 when token is missing', async () => {
      const res = await request(app).post('/accept-invitation').send({});

      expect(res.status).toBe(400);
      expect(res.body.error).toBe('Token required');
    });

    it('returns 404 when token is invalid or expired', async () => {
      query.mockResolvedValueOnce({ rows: [] });

      const res = await request(app).post('/accept-invitation').send({ token: 'bad-token' });

      expect(res.status).toBe(404);
      expect(res.body.error).toMatch(/not found or already expired/i);
    });

    it('accepts a valid invitation and creates bidirectional family links', async () => {
      const inv = { id: 'inv-1', inviter_id: 'user-456', relationship: 'sibling' };
      // invitation lookup
      query.mockResolvedValueOnce({ rows: [inv] });
      // update invitation status
      query.mockResolvedValueOnce({ rows: [] });
      // acceptee profile
      query.mockResolvedValueOnce({ rows: [{ first_name: 'Carol', last_name: 'White' }] });
      // insert into inviter's family group
      query.mockResolvedValueOnce({ rows: [] });
      // inviter profile
      query.mockResolvedValueOnce({ rows: [{ first_name: 'Bob', last_name: 'Jones' }] });
      // insert into acceptee's family group
      query.mockResolvedValueOnce({ rows: [] });
      // notify inviter
      query.mockResolvedValueOnce({ rows: [] });

      const res = await request(app).post('/accept-invitation').send({ token: 'valid-token' });

      expect(res.status).toBe(200);
      expect(res.body.message).toMatch(/accepted/i);
      expect(query).toHaveBeenCalledTimes(7);
    });
  });

  describe('POST /decline-invitation', () => {
    it('returns 400 when token is missing', async () => {
      const res = await request(app).post('/decline-invitation').send({});

      expect(res.status).toBe(400);
      expect(res.body.error).toBe('Token required');
    });

    it('declines invitation and returns success message', async () => {
      query.mockResolvedValueOnce({ rows: [] });

      const res = await request(app).post('/decline-invitation').send({ token: 'some-token' });

      expect(res.status).toBe(200);
      expect(res.body.message).toMatch(/declined/i);
    });
  });

  describe('GET /members/:id', () => {
    it('returns member details when found', async () => {
      const member = { id: 'fm-1', name: 'Jane', relationship: 'spouse' };
      query.mockResolvedValueOnce({ rows: [member] });

      const res = await request(app).get('/members/fm-1');

      expect(res.status).toBe(200);
      expect(res.body).toEqual(member);
    });

    it('returns 404 when member not found', async () => {
      query.mockResolvedValueOnce({ rows: [] });

      const res = await request(app).get('/members/nonexistent');

      expect(res.status).toBe(404);
      expect(res.body.error).toBe('Member not found');
    });
  });
});

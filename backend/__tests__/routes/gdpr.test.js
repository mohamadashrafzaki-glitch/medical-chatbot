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

jest.mock('../../middleware/validation', () => ({
  validate: () => (req, res, next) => next(),
  schemas: { gdprConsent: {}, cookieConsent: {} },
}));

const { query } = require('../../config/database');

function makeApp() {
  const app = express();
  app.use(express.json());
  app.use('/', require('../../routes/gdpr.routes'));
  app.use((err, req, res, next) => res.status(500).json({ error: err.message }));
  return app;
}

describe('GDPR Routes', () => {
  let app;

  beforeEach(() => {
    jest.clearAllMocks();
    query.mockResolvedValue({ rows: [] });
    app = makeApp();
  });

  describe('POST /consent', () => {
    it('records consent and returns confirmation', async () => {
      query.mockResolvedValueOnce({ rows: [] });

      const res = await request(app)
        .post('/consent')
        .send({ consentType: 'analytics', granted: true });

      expect(res.status).toBe(200);
      expect(res.body.message).toBe('Consent recorded');
      expect(res.body.consentType).toBe('analytics');
      expect(res.body.granted).toBe(true);
      expect(query.mock.calls[0][1][0]).toBe('user-123');
      expect(query.mock.calls[0][1][1]).toBe('analytics');
      expect(query.mock.calls[0][1][2]).toBe(true);
    });

    it('records consent granted=false (revocation)', async () => {
      query.mockResolvedValueOnce({ rows: [] });

      const res = await request(app)
        .post('/consent')
        .send({ consentType: 'ai_data_sharing', granted: false });

      expect(res.status).toBe(200);
      expect(res.body.granted).toBe(false);
    });

    it('propagates db error', async () => {
      query.mockRejectedValueOnce(new Error('insert failed'));

      const res = await request(app)
        .post('/consent')
        .send({ consentType: 'analytics', granted: true });

      expect(res.status).toBe(500);
    });
  });

  describe('GET /consents', () => {
    it('returns consent history for authenticated user', async () => {
      const consents = [
        { consent_type: 'analytics', granted: true, created_at: '2026-01-01T00:00:00Z' },
        { consent_type: 'ai_data_sharing', granted: false, created_at: '2026-01-02T00:00:00Z' },
      ];
      query.mockResolvedValueOnce({ rows: consents });

      const res = await request(app).get('/consents');

      expect(res.status).toBe(200);
      expect(res.body).toEqual(consents);
      expect(query.mock.calls[0][1]).toContain('user-123');
    });

    it('returns empty array when no consents recorded', async () => {
      query.mockResolvedValueOnce({ rows: [] });

      const res = await request(app).get('/consents');

      expect(res.status).toBe(200);
      expect(res.body).toEqual([]);
    });

    it('propagates db error', async () => {
      query.mockRejectedValueOnce(new Error('select failed'));

      const res = await request(app).get('/consents');

      expect(res.status).toBe(500);
    });
  });

  describe('GET /export', () => {
    it('returns full personal data export with 7 dataset keys', async () => {
      const sampleProfile = { email: 'test@example.com', first_name: 'Test', last_name: 'User' };
      for (let i = 0; i < 7; i++) {
        query.mockResolvedValueOnce({ rows: i === 0 ? [sampleProfile] : [] });
      }

      const res = await request(app).get('/export');

      expect(res.status).toBe(200);
      expect(res.body).toHaveProperty('exported_at');
      expect(res.body).toHaveProperty('notice');
      expect(res.body.profile).toEqual(sampleProfile);
      expect(res.body.insurance).toEqual([]);
      expect(res.body.medications).toEqual([]);
      expect(res.body.appointments).toEqual([]);
      expect(res.body.reports).toEqual([]);
      expect(res.body.notifications).toEqual([]);
      expect(res.body.consents).toEqual([]);
    });

    it('returns null profile when no profile row exists', async () => {
      for (let i = 0; i < 7; i++) {
        query.mockResolvedValueOnce({ rows: [] });
      }

      const res = await request(app).get('/export');

      expect(res.status).toBe(200);
      expect(res.body.profile).toBeNull();
    });

    it('includes exported_at ISO timestamp', async () => {
      for (let i = 0; i < 7; i++) {
        query.mockResolvedValueOnce({ rows: [] });
      }

      const before = new Date().toISOString();
      const res = await request(app).get('/export');
      const after = new Date().toISOString();

      expect(res.status).toBe(200);
      expect(res.body.exported_at >= before).toBe(true);
      expect(res.body.exported_at <= after).toBe(true);
    });

    it('issues exactly 7 parallel queries to the database', async () => {
      for (let i = 0; i < 7; i++) {
        query.mockResolvedValueOnce({ rows: [] });
      }

      await request(app).get('/export');

      expect(query).toHaveBeenCalledTimes(7);
    });

    it('propagates db error when any parallel query fails', async () => {
      query.mockRejectedValueOnce(new Error('query failure'));

      const res = await request(app).get('/export');

      expect(res.status).toBe(500);
    });
  });

  describe('POST /cookie-consent', () => {
    it('inserts row and returns success', async () => {
      query.mockResolvedValueOnce({ rows: [] });

      const res = await request(app)
        .post('/cookie-consent')
        .send({ categories_accepted: ['necessary', 'analytics'] });

      expect(res.status).toBe(200);
      expect(res.body.success).toBe(true);
      expect(res.body.message).toBe('Cookie consent recorded');
      expect(query).toHaveBeenCalledTimes(1);
    });

    it('stores user_id and categories_accepted', async () => {
      query.mockResolvedValueOnce({ rows: [] });

      await request(app)
        .post('/cookie-consent')
        .send({ categories_accepted: ['necessary'] });

      const [sql, params] = query.mock.calls[0];
      expect(sql).toMatch(/INSERT INTO cookie_consents/i);
      expect(params[0]).toBe('user-123');
      expect(params[1]).toEqual(['necessary']);
    });

    it('stores ip_address from req.ip', async () => {
      query.mockResolvedValueOnce({ rows: [] });

      await request(app)
        .post('/cookie-consent')
        .send({ categories_accepted: ['necessary'] });

      const [, params] = query.mock.calls[0];
      expect(params[2]).toBeDefined();
    });

    it('propagates db error', async () => {
      query.mockRejectedValueOnce(new Error('insert failed'));

      const res = await request(app)
        .post('/cookie-consent')
        .send({ categories_accepted: ['necessary'] });

      expect(res.status).toBe(500);
    });

    it('does not run DDL — exactly one query issued', async () => {
      query.mockResolvedValueOnce({ rows: [] });

      await request(app)
        .post('/cookie-consent')
        .send({ categories_accepted: ['necessary', 'marketing'] });

      expect(query).toHaveBeenCalledTimes(1);
      const [sql] = query.mock.calls[0];
      expect(sql).not.toMatch(/CREATE TABLE/i);
    });
  });

  describe('DELETE /delete', () => {
    it('creates deletion request and deactivates account', async () => {
      // no existing pending request
      query.mockResolvedValueOnce({ rows: [] });
      // insert deletion request
      query.mockResolvedValueOnce({ rows: [] });
      // deactivate user
      query.mockResolvedValueOnce({ rows: [] });

      const res = await request(app).delete('/delete');

      expect(res.status).toBe(200);
      expect(res.body.message).toMatch(/deletion requested/i);
      expect(query).toHaveBeenCalledTimes(3);
    });

    it('returns 409 when a deletion request is already pending', async () => {
      query.mockResolvedValueOnce({ rows: [{ id: 'req-existing' }] });

      const res = await request(app).delete('/delete');

      expect(res.status).toBe(409);
      expect(res.body.error).toMatch(/already pending/i);
      // Should not proceed to insert or deactivate
      expect(query).toHaveBeenCalledTimes(1);
    });

    it('deactivates account by clearing refresh_token_hash and fcm_token', async () => {
      query.mockResolvedValueOnce({ rows: [] });
      query.mockResolvedValueOnce({ rows: [] });
      query.mockResolvedValueOnce({ rows: [] });

      await request(app).delete('/delete');

      const deactivateCall = query.mock.calls[2][0];
      expect(deactivateCall).toMatch(/is_active\s*=\s*false/i);
      expect(deactivateCall).toMatch(/refresh_token_hash\s*=\s*NULL/i);
      expect(deactivateCall).toMatch(/fcm_token\s*=\s*NULL/i);
    });

    it('INSERT sets scheduled_wipe_at to 30 days from now', async () => {
      query.mockResolvedValueOnce({ rows: [] });
      query.mockResolvedValueOnce({ rows: [] });
      query.mockResolvedValueOnce({ rows: [] });

      await request(app).delete('/delete');

      const insertCall = query.mock.calls[1][0];
      expect(insertCall).toMatch(/scheduled_wipe_at/i);
      expect(insertCall).toMatch(/INTERVAL\s+'30 days'/i);
    });

    it('response message documents 30-day erasure window', async () => {
      query.mockResolvedValueOnce({ rows: [] });
      query.mockResolvedValueOnce({ rows: [] });
      query.mockResolvedValueOnce({ rows: [] });

      const res = await request(app).delete('/delete');

      expect(res.body.message).toMatch(/30 days/i);
    });

    it('propagates db error', async () => {
      query.mockRejectedValueOnce(new Error('db error'));

      const res = await request(app).delete('/delete');

      expect(res.status).toBe(500);
    });
  });
});

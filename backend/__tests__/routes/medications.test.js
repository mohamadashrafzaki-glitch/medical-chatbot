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
  schemas: { addMedication: {} },
}));

const { query } = require('../../config/database');

function makeApp() {
  const app = express();
  app.use(express.json());
  app.use('/', require('../../routes/medications.routes'));
  app.use((err, req, res, next) => res.status(500).json({ error: err.message }));
  return app;
}

describe('Medications Routes', () => {
  let app;

  beforeEach(() => {
    jest.clearAllMocks();
    query.mockResolvedValue({ rows: [] });
    app = makeApp();
  });

  describe('GET /', () => {
    it('returns medication list for authenticated patient', async () => {
      const meds = [{ id: 'med-1', name: 'Aspirin', dosage: '100mg', last_taken_at: null }];
      query.mockResolvedValueOnce({ rows: meds });

      const res = await request(app).get('/');

      expect(res.status).toBe(200);
      expect(res.body).toEqual(meds);
      expect(query).toHaveBeenCalledTimes(1);
      expect(query.mock.calls[0][1]).toContain('user-123');
    });

    it('returns empty array when patient has no medications', async () => {
      query.mockResolvedValueOnce({ rows: [] });

      const res = await request(app).get('/');

      expect(res.status).toBe(200);
      expect(res.body).toEqual([]);
    });

    it('propagates db errors to error handler', async () => {
      query.mockRejectedValueOnce(new Error('DB connection failed'));

      const res = await request(app).get('/');

      expect(res.status).toBe(500);
      expect(res.body.error).toBe('DB connection failed');
    });
  });

  describe('POST /', () => {
    const payload = {
      name: 'Metformin',
      dosage: '500mg',
      frequency: 'twice daily',
      prescribingDoctor: 'Dr. Smith',
      stockDoses: 30,
      totalDoses: 60,
      price: 15.5,
      scheduleTimes: ['08:00', '20:00'],
    };

    it('creates medication and returns 201 with new record', async () => {
      const created = { id: 'med-new', patient_id: 'user-123', ...payload };
      query.mockResolvedValueOnce({ rows: [created] });

      const res = await request(app).post('/').send(payload);

      expect(res.status).toBe(201);
      expect(res.body).toEqual(created);
      expect(query.mock.calls[0][1][0]).toBe('user-123');
    });

    it('defaults stockDoses and totalDoses to 0 when omitted', async () => {
      const created = { id: 'med-2', patient_id: 'user-123', name: 'Vitamin D', stock_doses: 0, total_doses: 0 };
      query.mockResolvedValueOnce({ rows: [created] });

      const res = await request(app).post('/').send({ name: 'Vitamin D', dosage: '1000IU', frequency: 'daily' });

      expect(res.status).toBe(201);
      expect(query.mock.calls[0][1][5]).toBe(0); // stockDoses
      expect(query.mock.calls[0][1][6]).toBe(0); // totalDoses
    });

    it('propagates db errors to error handler', async () => {
      query.mockRejectedValueOnce(new Error('insert failed'));

      const res = await request(app).post('/').send(payload);

      expect(res.status).toBe(500);
    });
  });

  describe('PUT /:id', () => {
    it('updates dose counts and returns updated medication', async () => {
      const updated = { id: 'med-1', stock_doses: 25, total_doses: 50 };
      query.mockResolvedValueOnce({ rows: [updated] });

      const res = await request(app).put('/med-1').send({ stockDoses: 25, totalDoses: 50 });

      expect(res.status).toBe(200);
      expect(res.body).toEqual(updated);
      expect(query.mock.calls[0][1]).toContain('med-1');
      expect(query.mock.calls[0][1]).toContain('user-123');
    });

    it('returns 404 when medication not found or belongs to different patient', async () => {
      query.mockResolvedValueOnce({ rows: [] });

      const res = await request(app).put('/nonexistent').send({ stockDoses: 10 });

      expect(res.status).toBe(404);
      expect(res.body.error).toBe('Medication not found');
    });

    it('propagates db errors to error handler', async () => {
      query.mockRejectedValueOnce(new Error('update error'));

      const res = await request(app).put('/med-1').send({ stockDoses: 5 });

      expect(res.status).toBe(500);
    });
  });

  describe('PUT /:id/toggle-taken', () => {
    it('toggles taken status and logs the action', async () => {
      const updated = { id: 'med-1', is_taken: true };
      query.mockResolvedValueOnce({ rows: [updated] }); // UPDATE
      query.mockResolvedValueOnce({ rows: [] });          // INSERT log

      const res = await request(app).put('/med-1/toggle-taken');

      expect(res.status).toBe(200);
      expect(res.body).toEqual(updated);
      expect(query).toHaveBeenCalledTimes(2);
      // Second call inserts into medication_logs
      expect(query.mock.calls[1][0]).toMatch(/medication_logs/);
    });

    it('returns 404 when medication not found', async () => {
      query.mockResolvedValueOnce({ rows: [] });

      const res = await request(app).put('/bad-id/toggle-taken');

      expect(res.status).toBe(404);
      expect(res.body.error).toBe('Medication not found');
    });
  });

  describe('DELETE /:id', () => {
    it('deletes medication and returns success message', async () => {
      query.mockResolvedValueOnce({ rows: [] });

      const res = await request(app).delete('/med-1');

      expect(res.status).toBe(200);
      expect(res.body.message).toBe('Medication deleted');
      expect(query.mock.calls[0][1]).toContain('med-1');
      expect(query.mock.calls[0][1]).toContain('user-123');
    });

    it('still returns 200 when id does not exist (idempotent DELETE)', async () => {
      query.mockResolvedValueOnce({ rows: [] });

      const res = await request(app).delete('/nonexistent');

      expect(res.status).toBe(200);
    });

    it('propagates db errors to error handler', async () => {
      query.mockRejectedValueOnce(new Error('delete failed'));

      const res = await request(app).delete('/med-1');

      expect(res.status).toBe(500);
    });
  });
});

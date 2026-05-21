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

const { query } = require('../../config/database');

function makeApp() {
  const app = express();
  app.use(express.json());
  app.use('/', require('../../routes/schedule.routes'));
  app.use((err, req, res, next) => res.status(500).json({ error: err.message }));
  return app;
}

describe('Schedule Routes', () => {
  let app;

  beforeEach(() => {
    jest.clearAllMocks();
    query.mockResolvedValue({ rows: [] });
    app = makeApp();
  });

  describe('GET /', () => {
    it('returns combined schedule items and appointments for given date', async () => {
      const items = [{ id: 'si-1', item_time: '08:00', title: 'Morning Meds', is_appointment_only: false }];
      const appts = [{ id: 'appt-1', item_time: '10:00', title: 'Appointment', is_appointment_only: true }];
      query.mockResolvedValueOnce({ rows: items });
      query.mockResolvedValueOnce({ rows: appts });

      const res = await request(app).get('/').query({ date: '2026-06-10' });

      expect(res.status).toBe(200);
      // Combined and sorted by item_time
      expect(res.body).toHaveLength(2);
      expect(res.body[0].item_time).toBe('08:00');
      expect(res.body[1].item_time).toBe('10:00');
    });

    it('defaults to today when no date query param provided', async () => {
      query.mockResolvedValueOnce({ rows: [] });
      query.mockResolvedValueOnce({ rows: [] });

      const res = await request(app).get('/');

      expect(res.status).toBe(200);
      const today = new Date().toISOString().split('T')[0];
      expect(query.mock.calls[0][1][1]).toBe(today);
    });

    it('returns empty array when no items or appointments exist', async () => {
      query.mockResolvedValueOnce({ rows: [] });
      query.mockResolvedValueOnce({ rows: [] });

      const res = await request(app).get('/').query({ date: '2026-06-10' });

      expect(res.status).toBe(200);
      expect(res.body).toEqual([]);
    });

    it('sorts combined results by item_time ascending', async () => {
      const items = [
        { id: 'si-2', item_time: '14:00', title: 'Lunch Meds', is_appointment_only: false },
        { id: 'si-1', item_time: '07:00', title: 'Morning Meds', is_appointment_only: false },
      ];
      query.mockResolvedValueOnce({ rows: items });
      query.mockResolvedValueOnce({ rows: [] });

      const res = await request(app).get('/').query({ date: '2026-06-10' });

      expect(res.status).toBe(200);
      expect(res.body[0].item_time).toBe('07:00');
      expect(res.body[1].item_time).toBe('14:00');
    });

    it('propagates db error', async () => {
      query.mockRejectedValueOnce(new Error('db failure'));

      const res = await request(app).get('/').query({ date: '2026-06-10' });

      expect(res.status).toBe(500);
    });
  });

  describe('GET /:id', () => {
    it('returns schedule item when found', async () => {
      const item = { id: 'si-1', title: 'Morning Walk', item_type: 'exercise' };
      query.mockResolvedValueOnce({ rows: [item] });

      const res = await request(app).get('/si-1');

      expect(res.status).toBe(200);
      expect(res.body).toEqual(item);
      expect(query.mock.calls[0][1]).toContain('si-1');
      expect(query.mock.calls[0][1]).toContain('user-123');
    });

    it('returns 404 when item not found', async () => {
      query.mockResolvedValueOnce({ rows: [] });

      const res = await request(app).get('/nonexistent');

      expect(res.status).toBe(404);
      expect(res.body.error).toBe('Schedule item not found');
    });

    it('propagates db error', async () => {
      query.mockRejectedValueOnce(new Error('select error'));

      const res = await request(app).get('/si-1');

      expect(res.status).toBe(500);
    });
  });

  describe('POST /', () => {
    const payload = {
      itemDate: '2026-06-15',
      itemTime: '09:00',
      itemType: 'medication',
      title: 'Take Aspirin',
      detail: '100mg',
      notes: 'With food',
      instructions: 'Do not crush',
      location: 'Home',
      doctorName: 'Dr. Smith',
      facility: 'City Hospital',
      department: 'Cardiology',
      iconName: 'Pill',
      colorClass: 'bg-blue-100',
      textColorClass: 'text-blue-800',
    };

    it('creates a schedule item and returns 201', async () => {
      const created = { id: 'si-new', patient_id: 'user-123', ...payload };
      query.mockResolvedValueOnce({ rows: [created] });

      const res = await request(app).post('/').send(payload);

      expect(res.status).toBe(201);
      expect(res.body).toEqual(created);
      expect(query.mock.calls[0][1][0]).toBe('user-123');
    });

    it('defaults iconName, colorClass, textColorClass when not provided', async () => {
      const created = { id: 'si-new', icon_name: 'Calendar', color_class: 'bg-gray-100', text_color_class: 'text-gray-800' };
      query.mockResolvedValueOnce({ rows: [created] });

      const res = await request(app).post('/').send({
        itemDate: '2026-06-15',
        itemTime: '10:00',
        itemType: 'reminder',
        title: 'Check BP',
      });

      expect(res.status).toBe(201);
      const insertParams = query.mock.calls[0][1];
      expect(insertParams[12]).toBe('Calendar');
      expect(insertParams[13]).toBe('bg-gray-100');
      expect(insertParams[14]).toBe('text-gray-800');
    });

    it('propagates db error on insert', async () => {
      query.mockRejectedValueOnce(new Error('insert error'));

      const res = await request(app).post('/').send(payload);

      expect(res.status).toBe(500);
    });
  });

  describe('PUT /:id/toggle', () => {
    it('toggles is_completed and returns updated item', async () => {
      const updated = { id: 'si-1', is_completed: true, title: 'Morning Meds' };
      query.mockResolvedValueOnce({ rows: [updated] });

      const res = await request(app).put('/si-1/toggle');

      expect(res.status).toBe(200);
      expect(res.body).toEqual(updated);
      expect(query.mock.calls[0][1]).toContain('si-1');
      expect(query.mock.calls[0][1]).toContain('user-123');
    });

    it('returns 404 when item not found', async () => {
      query.mockResolvedValueOnce({ rows: [] });

      const res = await request(app).put('/nonexistent/toggle');

      expect(res.status).toBe(404);
      expect(res.body.error).toBe('Item not found');
    });

    it('propagates db error', async () => {
      query.mockRejectedValueOnce(new Error('update error'));

      const res = await request(app).put('/si-1/toggle');

      expect(res.status).toBe(500);
    });
  });
});

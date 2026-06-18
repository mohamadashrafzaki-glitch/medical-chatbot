'use strict';

const express = require('express');
const router = express.Router();
const Joi = require('joi');
const { pool } = require('../config/database');
const { authenticate, authorize } = require('../middleware/auth');
const { requirePremium } = require('../middleware/premium');
const { encrypt, decrypt } = require('../utils/crypto');

router.use(authenticate, authorize('hospital'), requirePremium);

// ─── Helpers ─────────────────────────────────────────────────────────────────

async function getHospitalId(userId) {
  const { rows } = await pool.query(
    'SELECT id FROM hospitals WHERE user_id = $1',
    [userId]
  );
  return rows[0]?.id || null;
}

// ─── BEDS ─────────────────────────────────────────────────────────────────────

const bedSchema = Joi.object({
  department_id: Joi.string().uuid().allow(null, ''),
  ward:          Joi.string().min(1).max(100).required(),
  bed_number:    Joi.string().min(1).max(50).required(),
  notes:         Joi.string().max(2000).allow(null, ''),
});

router.get('/beds', async (req, res, next) => {
  try {
    const hospitalId = await getHospitalId(req.user.id);
    if (!hospitalId) return res.status(404).json({ error: 'Hospital profile not found' });

    const { rows } = await pool.query(
      `SELECT b.*, hd.name AS department_name
       FROM beds b
       LEFT JOIN hospital_departments hd ON hd.id = b.department_id
       WHERE b.hospital_id = $1
       ORDER BY b.ward, b.bed_number`,
      [hospitalId]
    );
    res.json({ beds: rows });
  } catch (err) { next(err); }
});

router.post('/beds', async (req, res, next) => {
  try {
    const { error, value } = bedSchema.validate(req.body, { abortEarly: false, stripUnknown: true });
    if (error) return res.status(400).json({ error: 'Validation failed', details: error.details.map(d => d.message) });

    const hospitalId = await getHospitalId(req.user.id);
    if (!hospitalId) return res.status(404).json({ error: 'Hospital profile not found' });

    const { rows: [bed] } = await pool.query(
      `INSERT INTO beds (hospital_id, department_id, ward, bed_number, notes, status)
       VALUES ($1, $2, $3, $4, $5, 'available')
       RETURNING *`,
      [hospitalId, value.department_id || null, value.ward, value.bed_number, value.notes || null]
    );
    res.status(201).json({ bed });
  } catch (err) { next(err); }
});

router.put('/beds/:id', async (req, res, next) => {
  try {
    const { status, ward, notes } = req.body;
    const hospitalId = await getHospitalId(req.user.id);
    if (!hospitalId) return res.status(404).json({ error: 'Hospital profile not found' });

    const { rows: [bed] } = await pool.query(
      `UPDATE beds
       SET status = COALESCE($3, status),
           ward   = COALESCE($4, ward),
           notes  = COALESCE($5, notes)
       WHERE id = $1 AND hospital_id = $2
       RETURNING *`,
      [req.params.id, hospitalId, status || null, ward || null, notes || null]
    );
    if (!bed) return res.status(404).json({ error: 'Bed not found' });
    res.json({ bed });
  } catch (err) { next(err); }
});

router.delete('/beds/:id', async (req, res, next) => {
  try {
    const hospitalId = await getHospitalId(req.user.id);
    if (!hospitalId) return res.status(404).json({ error: 'Hospital profile not found' });

    const { rows: [existing] } = await pool.query(
      `SELECT id, status FROM beds WHERE id = $1 AND hospital_id = $2`,
      [req.params.id, hospitalId]
    );
    if (!existing) return res.status(404).json({ error: 'Bed not found' });
    if (existing.status !== 'available') {
      return res.status(409).json({ error: 'Cannot delete a bed that is not available' });
    }

    await pool.query('DELETE FROM beds WHERE id = $1', [req.params.id]);
    res.json({ deleted: true });
  } catch (err) { next(err); }
});

const admitSchema = Joi.object({
  patient_id:            Joi.string().uuid().required(),
  admitted_at:           Joi.date().iso().required(),
  expected_discharge_at: Joi.date().iso().allow(null, ''),
  diagnosis:             Joi.string().min(1).max(2000).required(),
  notes:                 Joi.string().max(2000).allow(null, ''),
});

router.post('/beds/:id/admit', async (req, res, next) => {
  const client = await pool.connect();
  try {
    const { error, value } = admitSchema.validate(req.body, { abortEarly: false, stripUnknown: true });
    if (error) return res.status(400).json({ error: 'Validation failed', details: error.details.map(d => d.message) });

    const hospitalId = await getHospitalId(req.user.id);
    if (!hospitalId) return res.status(404).json({ error: 'Hospital profile not found' });

    await client.query('BEGIN');

    const { rows: [bed] } = await client.query(
      `SELECT id, status FROM beds WHERE id = $1 AND hospital_id = $2 FOR UPDATE`,
      [req.params.id, hospitalId]
    );
    if (!bed) { await client.query('ROLLBACK'); return res.status(404).json({ error: 'Bed not found' }); }
    if (bed.status !== 'available') { await client.query('ROLLBACK'); return res.status(409).json({ error: 'Bed is not available' }); }

    const encDiagnosis = encrypt(value.diagnosis);
    const { rows: [admission] } = await client.query(
      `INSERT INTO bed_admissions
         (bed_id, patient_id, admitted_at, expected_discharge_at, diagnosis_encrypted, notes)
       VALUES ($1, $2, $3, $4, $5, $6)
       RETURNING *`,
      [req.params.id, value.patient_id, value.admitted_at, value.expected_discharge_at || null, encDiagnosis, value.notes || null]
    );
    await client.query(`UPDATE beds SET status = 'occupied' WHERE id = $1`, [req.params.id]);

    await client.query('COMMIT');
    const { diagnosis_encrypted, ...rest } = admission;
    res.status(201).json({ admission: { ...rest, diagnosis: value.diagnosis } });
  } catch (err) {
    await client.query('ROLLBACK');
    next(err);
  } finally {
    client.release();
  }
});

router.post('/beds/:id/discharge', async (req, res, next) => {
  const client = await pool.connect();
  try {
    const hospitalId = await getHospitalId(req.user.id);
    if (!hospitalId) return res.status(404).json({ error: 'Hospital profile not found' });

    await client.query('BEGIN');

    const { rows: [bed] } = await client.query(
      `SELECT id FROM beds WHERE id = $1 AND hospital_id = $2 FOR UPDATE`,
      [req.params.id, hospitalId]
    );
    if (!bed) { await client.query('ROLLBACK'); return res.status(404).json({ error: 'Bed not found' }); }

    const { rows: [admission] } = await client.query(
      `UPDATE bed_admissions
       SET actual_discharged_at = NOW()
       WHERE bed_id = $1 AND actual_discharged_at IS NULL
       RETURNING *`,
      [req.params.id]
    );
    if (!admission) { await client.query('ROLLBACK'); return res.status(404).json({ error: 'No active admission for this bed' }); }

    await client.query(`UPDATE beds SET status = 'available' WHERE id = $1`, [req.params.id]);

    await client.query('COMMIT');
    const { diagnosis_encrypted, ...rest } = admission;
    res.json({ admission: { ...rest, diagnosis: diagnosis_encrypted ? decrypt(diagnosis_encrypted) : null } });
  } catch (err) {
    await client.query('ROLLBACK');
    next(err);
  } finally {
    client.release();
  }
});

// ─── SHIFTS ───────────────────────────────────────────────────────────────────

const shiftSchema = Joi.object({
  staff_id:      Joi.string().uuid().required(),
  department_id: Joi.string().uuid().allow(null, ''),
  shift_date:    Joi.date().iso().required(),
  start_time:    Joi.string().pattern(/^\d{2}:\d{2}$/).required(),
  end_time:      Joi.string().pattern(/^\d{2}:\d{2}$/).required(),
  role:          Joi.string().min(1).max(100).required(),
  notes:         Joi.string().max(2000).allow(null, ''),
});

router.get('/shifts', async (req, res, next) => {
  try {
    const hospitalId = await getHospitalId(req.user.id);
    if (!hospitalId) return res.status(404).json({ error: 'Hospital profile not found' });

    const { week } = req.query;
    let params = [hospitalId];
    let dateFilter = '';
    if (week) {
      const weekStart = new Date(week);
      const weekEnd = new Date(weekStart);
      weekEnd.setDate(weekEnd.getDate() + 6);
      params.push(weekStart.toISOString().split('T')[0], weekEnd.toISOString().split('T')[0]);
      dateFilter = ` AND ss.shift_date BETWEEN $2 AND $3`;
    }

    const { rows } = await pool.query(
      `SELECT ss.*, hd.name AS department_name, (COALESCE(up.first_name,'') || ' ' || COALESCE(up.last_name,'')) AS staff_name
       FROM shift_schedules ss
       LEFT JOIN hospital_departments hd ON hd.id = ss.department_id
       LEFT JOIN user_profiles up ON up.user_id = ss.staff_id
       WHERE ss.hospital_id = $1${dateFilter}
       ORDER BY ss.shift_date, ss.start_time`,
      params
    );
    res.json({ shifts: rows });
  } catch (err) { next(err); }
});

router.post('/shifts', async (req, res, next) => {
  const client = await pool.connect();
  try {
    const { error, value } = shiftSchema.validate(req.body, { abortEarly: false, stripUnknown: true });
    if (error) return res.status(400).json({ error: 'Validation failed', details: error.details.map(d => d.message) });

    const hospitalId = await getHospitalId(req.user.id);
    if (!hospitalId) return res.status(404).json({ error: 'Hospital profile not found' });

    await client.query('BEGIN');

    const { rows: conflict } = await client.query(
      `SELECT 1 FROM shift_schedules
       WHERE hospital_id = $1 AND staff_id = $2 AND shift_date = $3
         AND NOT (end_time <= $4 OR start_time >= $5)
       LIMIT 1`,
      [hospitalId, value.staff_id, value.shift_date, value.start_time, value.end_time]
    );
    if (conflict.length > 0) {
      await client.query('ROLLBACK');
      return res.status(409).json({ error: 'Shift conflict: staff already scheduled during this time' });
    }

    const { rows: [shift] } = await client.query(
      `INSERT INTO shift_schedules
         (hospital_id, staff_id, department_id, shift_date, start_time, end_time, role, notes, status)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, 'scheduled')
       RETURNING *`,
      [hospitalId, value.staff_id, value.department_id || null, value.shift_date,
       value.start_time, value.end_time, value.role, value.notes || null]
    );

    await client.query('COMMIT');
    res.status(201).json({ shift });
  } catch (err) {
    await client.query('ROLLBACK');
    next(err);
  } finally {
    client.release();
  }
});

router.put('/shifts/:id', async (req, res, next) => {
  try {
    const { status, notes } = req.body;
    const hospitalId = await getHospitalId(req.user.id);
    if (!hospitalId) return res.status(404).json({ error: 'Hospital profile not found' });

    const { rows: [shift] } = await pool.query(
      `UPDATE shift_schedules
       SET status = COALESCE($3, status),
           notes  = COALESCE($4, notes)
       WHERE id = $1 AND hospital_id = $2
       RETURNING *`,
      [req.params.id, hospitalId, status || null, notes || null]
    );
    if (!shift) return res.status(404).json({ error: 'Shift not found' });
    res.json({ shift });
  } catch (err) { next(err); }
});

router.delete('/shifts/:id', async (req, res, next) => {
  try {
    const hospitalId = await getHospitalId(req.user.id);
    if (!hospitalId) return res.status(404).json({ error: 'Hospital profile not found' });

    const { rows: [shift] } = await pool.query(
      `DELETE FROM shift_schedules WHERE id = $1 AND hospital_id = $2 RETURNING id`,
      [req.params.id, hospitalId]
    );
    if (!shift) return res.status(404).json({ error: 'Shift not found' });
    res.json({ deleted: true });
  } catch (err) { next(err); }
});

// ─── OPERATING ROOMS ──────────────────────────────────────────────────────────

router.get('/operating-rooms', async (req, res, next) => {
  try {
    const hospitalId = await getHospitalId(req.user.id);
    if (!hospitalId) return res.status(404).json({ error: 'Hospital profile not found' });

    const { rows } = await pool.query(
      `SELECT * FROM operating_rooms WHERE hospital_id = $1 ORDER BY name`,
      [hospitalId]
    );
    res.json({ operating_rooms: rows });
  } catch (err) { next(err); }
});

router.post('/operating-rooms', async (req, res, next) => {
  try {
    const { name, notes } = req.body;
    if (!name) return res.status(400).json({ error: 'name required' });

    const hospitalId = await getHospitalId(req.user.id);
    if (!hospitalId) return res.status(404).json({ error: 'Hospital profile not found' });

    const { rows: [or] } = await pool.query(
      `INSERT INTO operating_rooms (hospital_id, name, notes, status)
       VALUES ($1, $2, $3, 'available')
       RETURNING *`,
      [hospitalId, name, notes || null]
    );
    res.status(201).json({ operating_room: or });
  } catch (err) { next(err); }
});

const orBookingSchema = Joi.object({
  doctor_id:       Joi.string().uuid().required(),
  patient_id:      Joi.string().uuid().allow(null, ''),
  scheduled_at:    Joi.date().iso().required(),
  duration_minutes: Joi.number().integer().min(1).max(720).required(),
  procedure_name:  Joi.string().min(1).max(255).required(),
  notes:           Joi.string().max(2000).allow(null, ''),
});

router.post('/operating-rooms/:id/book', async (req, res, next) => {
  const client = await pool.connect();
  try {
    const { error, value } = orBookingSchema.validate(req.body, { abortEarly: false, stripUnknown: true });
    if (error) return res.status(400).json({ error: 'Validation failed', details: error.details.map(d => d.message) });

    const hospitalId = await getHospitalId(req.user.id);
    if (!hospitalId) return res.status(404).json({ error: 'Hospital profile not found' });

    await client.query('BEGIN');

    const { rows: [or] } = await client.query(
      `SELECT id FROM operating_rooms WHERE id = $1 AND hospital_id = $2 FOR UPDATE`,
      [req.params.id, hospitalId]
    );
    if (!or) { await client.query('ROLLBACK'); return res.status(404).json({ error: 'Operating room not found' }); }

    const { rows: conflict } = await client.query(
      `SELECT 1 FROM or_bookings
       WHERE or_id = $1 AND status = 'scheduled'
         AND NOT (
           scheduled_at + (duration_minutes || ' minutes')::interval <= $2
           OR scheduled_at >= $2 + ($3 || ' minutes')::interval
         )
       LIMIT 1`,
      [req.params.id, value.scheduled_at, value.duration_minutes]
    );
    if (conflict.length > 0) {
      await client.query('ROLLBACK');
      return res.status(409).json({ error: 'Operating room already booked during this time' });
    }

    const { rows: [booking] } = await client.query(
      `INSERT INTO or_bookings
         (or_id, doctor_id, patient_id, scheduled_at, duration_minutes, procedure_name, notes, status)
       VALUES ($1, $2, $3, $4, $5, $6, $7, 'scheduled')
       RETURNING *`,
      [req.params.id, value.doctor_id, value.patient_id || null,
       value.scheduled_at, value.duration_minutes, value.procedure_name, value.notes || null]
    );

    await client.query('COMMIT');
    res.status(201).json({ booking });
  } catch (err) {
    await client.query('ROLLBACK');
    next(err);
  } finally {
    client.release();
  }
});

router.put('/operating-rooms/bookings/:id', async (req, res, next) => {
  try {
    const { status, notes } = req.body;
    const hospitalId = await getHospitalId(req.user.id);
    if (!hospitalId) return res.status(404).json({ error: 'Hospital profile not found' });

    const { rows: [booking] } = await pool.query(
      `UPDATE or_bookings ob
       SET status = COALESCE($2, ob.status),
           notes  = COALESCE($3, ob.notes)
       FROM operating_rooms orr
       WHERE ob.id = $1 AND ob.or_id = orr.id AND orr.hospital_id = $4
       RETURNING ob.*`,
      [req.params.id, status || null, notes || null, hospitalId]
    );
    if (!booking) return res.status(404).json({ error: 'Booking not found' });
    res.json({ booking });
  } catch (err) { next(err); }
});

// ─── EQUIPMENT ────────────────────────────────────────────────────────────────

const equipmentSchema = Joi.object({
  department_id:       Joi.string().uuid().allow(null, ''),
  name:                Joi.string().min(1).max(255).required(),
  serial_number:       Joi.string().max(100).allow(null, ''),
  category:            Joi.string().max(100).allow(null, ''),
  status:              Joi.string().valid('operational', 'maintenance', 'retired').default('operational'),
  next_maintenance_at: Joi.date().iso().allow(null, ''),
  notes:               Joi.string().max(2000).allow(null, ''),
});

router.get('/equipment', async (req, res, next) => {
  try {
    const hospitalId = await getHospitalId(req.user.id);
    if (!hospitalId) return res.status(404).json({ error: 'Hospital profile not found' });

    const { rows } = await pool.query(
      `SELECT he.*, hd.name AS department_name
       FROM hospital_equipment he
       LEFT JOIN hospital_departments hd ON hd.id = he.department_id
       WHERE he.hospital_id = $1
       ORDER BY he.name`,
      [hospitalId]
    );
    res.json({ equipment: rows });
  } catch (err) { next(err); }
});

router.post('/equipment', async (req, res, next) => {
  try {
    const { error, value } = equipmentSchema.validate(req.body, { abortEarly: false, stripUnknown: true });
    if (error) return res.status(400).json({ error: 'Validation failed', details: error.details.map(d => d.message) });

    const hospitalId = await getHospitalId(req.user.id);
    if (!hospitalId) return res.status(404).json({ error: 'Hospital profile not found' });

    const { rows: [eq] } = await pool.query(
      `INSERT INTO hospital_equipment
         (hospital_id, department_id, name, serial_number, category, status, next_maintenance_at, notes)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
       RETURNING *`,
      [hospitalId, value.department_id || null, value.name, value.serial_number || null,
       value.category || null, value.status, value.next_maintenance_at || null, value.notes || null]
    );
    res.status(201).json({ equipment: eq });
  } catch (err) { next(err); }
});

router.put('/equipment/:id', async (req, res, next) => {
  try {
    const { name, serial_number, category, status, next_maintenance_at, notes } = req.body;
    const hospitalId = await getHospitalId(req.user.id);
    if (!hospitalId) return res.status(404).json({ error: 'Hospital profile not found' });

    const { rows: [eq] } = await pool.query(
      `UPDATE hospital_equipment
       SET name                = COALESCE($3, name),
           serial_number       = COALESCE($4, serial_number),
           category            = COALESCE($5, category),
           status              = COALESCE($6, status),
           next_maintenance_at = COALESCE($7::timestamptz, next_maintenance_at),
           notes               = COALESCE($8, notes)
       WHERE id = $1 AND hospital_id = $2
       RETURNING *`,
      [req.params.id, hospitalId, name || null, serial_number || null, category || null,
       status || null, next_maintenance_at || null, notes || null]
    );
    if (!eq) return res.status(404).json({ error: 'Equipment not found' });
    res.json({ equipment: eq });
  } catch (err) { next(err); }
});

const maintenanceLogSchema = Joi.object({
  performed_by:  Joi.string().uuid().allow(null, ''),
  type:          Joi.string().min(1).max(100).required(),
  notes:         Joi.string().max(2000).allow(null, ''),
  performed_at:  Joi.date().iso().required(),
  next_maintenance_at: Joi.date().iso().allow(null, ''),
});

router.post('/equipment/:id/maintenance-log', async (req, res, next) => {
  const client = await pool.connect();
  try {
    const { error, value } = maintenanceLogSchema.validate(req.body, { abortEarly: false, stripUnknown: true });
    if (error) return res.status(400).json({ error: 'Validation failed', details: error.details.map(d => d.message) });

    const hospitalId = await getHospitalId(req.user.id);
    if (!hospitalId) return res.status(404).json({ error: 'Hospital profile not found' });

    await client.query('BEGIN');

    const { rows: [eq] } = await client.query(
      `SELECT id FROM hospital_equipment WHERE id = $1 AND hospital_id = $2`,
      [req.params.id, hospitalId]
    );
    if (!eq) { await client.query('ROLLBACK'); return res.status(404).json({ error: 'Equipment not found' }); }

    const { rows: [log] } = await client.query(
      `INSERT INTO equipment_maintenance_logs
         (equipment_id, performed_by, type, notes, performed_at)
       VALUES ($1, $2, $3, $4, $5)
       RETURNING *`,
      [req.params.id, value.performed_by || null, value.type, value.notes || null, value.performed_at]
    );

    if (value.next_maintenance_at) {
      await client.query(
        `UPDATE hospital_equipment SET next_maintenance_at = $1 WHERE id = $2`,
        [value.next_maintenance_at, req.params.id]
      );
    }

    await client.query('COMMIT');
    res.status(201).json({ log });
  } catch (err) {
    await client.query('ROLLBACK');
    next(err);
  } finally {
    client.release();
  }
});

// ─── ANALYTICS: REVENUE ───────────────────────────────────────────────────────

router.get('/analytics/revenue', async (req, res, next) => {
  try {
    const hospitalId = await getHospitalId(req.user.id);
    if (!hospitalId) return res.status(404).json({ error: 'Hospital profile not found' });

    const [invoiceRows, occupancyRows] = await Promise.all([
      pool.query(
        `SELECT DATE_TRUNC('month', issue_date) AS month,
                SUM(total) AS revenue,
                COUNT(*) AS invoice_count
         FROM invoices
         WHERE provider_id = $1 AND status = 'paid'
         GROUP BY 1
         ORDER BY 1 DESC
         LIMIT 12`,
        [req.user.id]
      ),
      pool.query(
        `SELECT
           COUNT(*) AS total_beds,
           COUNT(*) FILTER (WHERE status = 'occupied') AS occupied_beds,
           ROUND(
             COUNT(*) FILTER (WHERE status = 'occupied')::numeric / NULLIF(COUNT(*), 0) * 100, 1
           ) AS occupancy_rate
         FROM beds
         WHERE hospital_id = $1`,
        [hospitalId]
      ),
    ]);

    res.json({ revenue: invoiceRows.rows, bed_occupancy: occupancyRows.rows[0] });
  } catch (err) { next(err); }
});

module.exports = router;

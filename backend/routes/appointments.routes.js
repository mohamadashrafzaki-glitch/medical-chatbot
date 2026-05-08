const router = require('express').Router();
const { query } = require('../config/database');
const { authenticate, authorize } = require('../middleware/auth');
const { validate, schemas } = require('../middleware/validation');
const { v4: uuidv4 } = require('uuid');

router.use(authenticate);

// POST /api/appointments/book
router.post('/book', authorize('patient'), validate(schemas.bookAppointment), async (req, res, next) => {
  try {
    const { doctorId, locationId, appointmentDate, startTime, appointmentType, notes } = req.body;

    // Get doctor pricing
    const doctor = await query('SELECT consultation_price, currency FROM doctors WHERE id = $1', [doctorId]);
    if (doctor.rows.length === 0) return res.status(404).json({ error: 'Doctor not found' });

    const fee = doctor.rows[0].consultation_price;
    const serviceCharge = fee * 0.05;
    const tax = (fee + serviceCharge) * 0.05;

    // Check insurance
    const insurance = await query('SELECT coverage_percentage FROM insurance_info WHERE user_id = $1 AND is_primary = true', [req.user.id]);
    const coverage = insurance.rows.length > 0 ? (fee + serviceCharge + tax) * (insurance.rows[0].coverage_percentage / 100) : 0;
    const totalDue = fee + serviceCharge + tax - coverage;
    const confirmationId = 'MED-' + Math.random().toString(36).substring(2, 8).toUpperCase();

    const result = await query(
      `INSERT INTO appointments (patient_id, doctor_id, location_id, appointment_date, start_time,
       status, appointment_type, notes, consultation_fee, total_due, confirmation_id)
       VALUES ($1,$2,$3,$4,$5,'confirmed',$6,$7,$8,$9,$10) RETURNING *`,
      [req.user.id, doctorId, locationId, appointmentDate, startTime, appointmentType, notes, fee, totalDue, confirmationId]
    );

    // Create schedule item
    await query(
      `INSERT INTO schedule_items (patient_id, item_date, item_time, item_type, title, detail, icon_name, color_class, text_color_class, appointment_id)
       VALUES ($1,$2,$3,'appointment',$4,$5,'Stethoscope','bg-purple-100','text-purple-800',$6)`,
      [req.user.id, appointmentDate, startTime, appointmentType || 'Consultation', notes || '', result.rows[0].id]
    );

    // Send notification
    await query(
      `INSERT INTO notifications (user_id, type, title, message, icon_name, color_class, bg_class)
       VALUES ($1, 'appointment', 'Appointment Confirmed', $2, 'Check', 'text-purple-600', 'bg-purple-50')`,
      [req.user.id, `Appointment confirmed for ${appointmentDate} at ${startTime}`]
    );

    // Notify via socket
    const io = req.app.get('io');
    if (io) io.to(`user:${req.user.id}`).emit('notification', { type: 'appointment', message: 'Appointment confirmed' });

    res.status(201).json(result.rows[0]);
  } catch (err) { next(err); }
});

// GET /api/appointments
router.get('/', async (req, res, next) => {
  try {
    const { status, from, to } = req.query;
    let sql, params;

    if (req.user.role === 'patient') {
      sql = `SELECT a.*, p.first_name as doctor_first, p.last_name as doctor_last, d.specialization
             FROM appointments a
             JOIN doctors d ON d.id = a.doctor_id
             JOIN user_profiles p ON p.user_id = d.user_id
             WHERE a.patient_id = $1`;
      params = [req.user.id];
    } else {
      const doc = await query('SELECT id FROM doctors WHERE user_id = $1', [req.user.id]);
      if (doc.rows.length === 0) return res.status(403).json({ error: 'Not a doctor' });
      sql = `SELECT a.*, pp.first_name as patient_first, pp.last_name as patient_last
             FROM appointments a JOIN user_profiles pp ON pp.user_id = a.patient_id
             WHERE a.doctor_id = $1`;
      params = [doc.rows[0].id];
    }

    if (status) { sql += ` AND a.status = $${params.length + 1}`; params.push(status); }
    if (from) { sql += ` AND a.appointment_date >= $${params.length + 1}`; params.push(from); }
    if (to) { sql += ` AND a.appointment_date <= $${params.length + 1}`; params.push(to); }
    sql += ' ORDER BY a.appointment_date DESC, a.start_time DESC';

    const result = await query(sql, params);
    res.json(result.rows);
  } catch (err) { next(err); }
});

// PUT /api/appointments/:id/cancel
router.put('/:id/cancel', async (req, res, next) => {
  try {
    await query(`UPDATE appointments SET status = 'cancelled' WHERE id = $1 AND (patient_id = $2 OR doctor_id IN (SELECT id FROM doctors WHERE user_id = $2))`,
      [req.params.id, req.user.id]);
    res.json({ message: 'Appointment cancelled' });
  } catch (err) { next(err); }
});

module.exports = router;

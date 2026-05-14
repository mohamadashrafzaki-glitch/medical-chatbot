const router = require('express').Router();
const { query } = require('../config/database');
const { authenticate, authorize } = require('../middleware/auth');
const { validate, schemas } = require('../middleware/validation');
const { v4: uuidv4 } = require('uuid');
const { sendPushToUser } = require('../utils/fcm');

router.use(authenticate);

// POST /api/appointments/book (any authenticated user can book as a patient)
router.post('/book', validate(schemas.bookAppointment), async (req, res, next) => {
  try {
    const { doctorId, locationId, appointmentDate, startTime, appointmentType, notes } = req.body;

    // Get doctor pricing
    const doctor = await query(
      `SELECT d.consultation_price, d.currency, p.first_name, p.last_name
       FROM doctors d
       JOIN users u ON u.id = d.user_id
       JOIN user_profiles p ON p.user_id = d.user_id
       WHERE d.id = $1 AND u.is_active = true AND d.license_verified = 'verified'`,
      [doctorId]
    );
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
      `INSERT INTO schedule_items (patient_id, item_date, item_time, item_type, title, detail, doctor_name, icon_name, color_class, text_color_class)
       VALUES ($1,$2,$3,'appointment',$4,$5,$6,'Stethoscope','bg-purple-100','text-purple-800')`,
      [req.user.id, appointmentDate, startTime, appointmentType || 'Consultation', notes || '',
       `Dr. ${doctor.rows[0].first_name || ''} ${doctor.rows[0].last_name || ''}`.trim() || null]
    );

    // Send notification
    await query(
      `INSERT INTO notifications (user_id, type, title, message, icon_name, color_class, bg_class)
       VALUES ($1, 'appointment', 'Appointment Confirmed', $2, 'Check', 'text-purple-600', 'bg-purple-50')`,
      [req.user.id, `Appointment confirmed for ${appointmentDate} at ${startTime}`]
    );

    // Notify via socket + push
    const io = req.app.get('io');
    if (io) io.to(`user:${req.user.id}`).emit('notification', { type: 'appointment', message: 'Appointment confirmed' });
    sendPushToUser(req.user.id, 'Appointment Confirmed', `Your appointment on ${appointmentDate} at ${startTime} is confirmed.`).catch(() => {});

    res.status(201).json(result.rows[0]);
  } catch (err) { next(err); }
});

// GET /api/appointments
router.get('/', async (req, res, next) => {
  try {
    const { status, from, to } = req.query;
    let sql, params;

    if (req.user.role === 'doctor' && req.query.view !== 'patient') {
      const doc = await query('SELECT id FROM doctors WHERE user_id = $1', [req.user.id]);
      if (doc.rows.length === 0) return res.status(403).json({ error: 'Not a doctor' });
      sql = `SELECT a.*, pp.first_name as patient_first, pp.last_name as patient_last
             FROM appointments a JOIN user_profiles pp ON pp.user_id = a.patient_id
             WHERE a.doctor_id = $1`;
      params = [doc.rows[0].id];
    } else {
      // patient, admin, hospital, lab, pharmacy — and doctors with ?view=patient — see their own bookings
      sql = `SELECT a.*, p.first_name as doctor_first, p.last_name as doctor_last, d.specialization
             FROM appointments a
             JOIN doctors d ON d.id = a.doctor_id
             JOIN user_profiles p ON p.user_id = d.user_id
             WHERE a.patient_id = $1`;
      params = [req.user.id];
    }

    if (status) { sql += ` AND a.status = $${params.length + 1}`; params.push(status); }
    if (from)   { sql += ` AND a.appointment_date >= $${params.length + 1}`; params.push(from); }
    if (to)     { sql += ` AND a.appointment_date <= $${params.length + 1}`; params.push(to); }

    // upcoming=true → future non-cancelled appointments sorted nearest-first
    if (req.query.upcoming === 'true') {
      sql += ` AND a.appointment_date >= CURRENT_DATE AND a.status NOT IN ('cancelled', 'completed')`;
      sql += ' ORDER BY a.appointment_date ASC, a.start_time ASC';
    } else {
      sql += ' ORDER BY a.appointment_date DESC, a.start_time DESC';
    }

    // limit=N support (used by homepage to fetch the single next appointment)
    const lim = parseInt(req.query.limit, 10);
    if (!isNaN(lim) && lim > 0) { sql += ` LIMIT $${params.length + 1}`; params.push(lim); }

    const result = await query(sql, params);
    res.json(result.rows);
  } catch (err) { next(err); }
});

// PUT /api/appointments/:id/status (doctor: confirm or complete)
router.put('/:id/status', authorize('doctor'), async (req, res, next) => {
  try {
    const { status } = req.body;
    if (!['confirmed', 'completed'].includes(status)) {
      return res.status(400).json({ error: 'Status must be confirmed or completed' });
    }
    const doc = await query('SELECT id FROM doctors WHERE user_id = $1', [req.user.id]);
    if (doc.rows.length === 0) return res.status(403).json({ error: 'Not a doctor' });
    const result = await query(
      `UPDATE appointments SET status = $1 WHERE id = $2 AND doctor_id = $3 RETURNING *`,
      [status, req.params.id, doc.rows[0].id]
    );
    if (result.rows.length === 0) return res.status(404).json({ error: 'Appointment not found' });
    res.json(result.rows[0]);
  } catch (err) { next(err); }
});

// PUT /api/appointments/:id/cancel
router.put('/:id/cancel', async (req, res, next) => {
  try {
    const appt = await query(
      `SELECT patient_id FROM appointments WHERE id = $1 AND (patient_id = $2 OR doctor_id IN (SELECT id FROM doctors WHERE user_id = $2))`,
      [req.params.id, req.user.id]
    );
    if (appt.rows.length === 0) return res.status(404).json({ error: 'Appointment not found' });

    await query(`UPDATE appointments SET status = 'cancelled' WHERE id = $1`, [req.params.id]);

    const patientId = appt.rows[0].patient_id;
    sendPushToUser(patientId, 'Appointment Cancelled', 'Your appointment has been cancelled.').catch(() => {});

    res.json({ message: 'Appointment cancelled' });
  } catch (err) { next(err); }
});

// POST /api/appointments/refer-lab (doctor refers patient to a lab)
router.post('/refer-lab', authorize('doctor'), validate(schemas.labReferral), async (req, res, next) => {
  try {
    const { patientId, labId, tests, reason, urgency } = req.body;

    const doc = await query('SELECT id FROM doctors WHERE user_id = $1', [req.user.id]);
    if (doc.rows.length === 0) return res.status(403).json({ error: 'Not a doctor' });

    const labExists = await query('SELECT id FROM labs WHERE id = $1', [labId]);
    if (labExists.rows.length === 0) return res.status(404).json({ error: 'Lab not found' });

    // Create referral record
    const referralRow = await query(
      `INSERT INTO referrals (from_doctor_id, to_lab_id, patient_id, reason, urgency)
       VALUES ($1, $2, $3, $4, $5) RETURNING id`,
      [doc.rows[0].id, labId, patientId, reason, urgency || 'normal']
    );

    // Create lab order
    const orderNum = 'LAB-' + Date.now().toString(36).toUpperCase();
    const orderRow = await query(
      `INSERT INTO lab_orders (patient_id, lab_id, referring_doctor_id, order_number, source, notes)
       VALUES ($1, $2, $3, $4, 'doctor_referral', $5) RETURNING id`,
      [patientId, labId, doc.rows[0].id, orderNum, reason]
    );
    const orderId = orderRow.rows[0].id;

    for (const testName of tests) {
      await query('INSERT INTO lab_order_items (order_id, test_name) VALUES ($1, $2)', [orderId, testName]);
    }

    // Notify patient
    await query(
      `INSERT INTO notifications (user_id, type, title, message)
       VALUES ($1, 'update', 'Lab Referral', $2)`,
      [patientId, `Your doctor has referred you to a lab. Order #${orderNum}`]
    );
    sendPushToUser(patientId, 'Lab Referral', `Your doctor referred you to a lab. Order #${orderNum}`).catch(() => {});

    // Notify lab
    const labUser = await query('SELECT user_id FROM labs WHERE id = $1', [labId]);
    if (labUser.rows.length > 0) {
      sendPushToUser(labUser.rows[0].user_id, 'New Referral Order', `Doctor referral order #${orderNum} received`).catch(() => {});
    }

    res.status(201).json({
      referralId: referralRow.rows[0].id,
      orderId,
      orderNumber: orderNum,
      message: 'Lab referral created'
    });
  } catch (err) { next(err); }
});

module.exports = router;

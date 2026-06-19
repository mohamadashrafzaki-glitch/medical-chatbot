const router = require('express').Router();
const crypto = require('crypto');
const { pool, query } = require('../config/database');
const { authenticate, authorize } = require('../middleware/auth');
const { validate, validateQuery, schemas } = require('../middleware/validation');
const { v4: uuidv4 } = require('uuid');
const { sendPushToUser } = require('../utils/fcm');
const { emitToUser } = require('../utils/realtime');
const { decryptField } = require('../utils/fieldEncryption');
const { resultDocumentUrl } = require('../utils/fileToken');

router.use(authenticate);

// POST /api/appointments/book — atomic slot reservation with pessimistic lock
router.post('/book', validate(schemas.bookAppointment), async (req, res, next) => {
  const client = await pool.connect();
  try {
    const { doctorId, locationId, appointmentDate, startTime, appointmentType, notes, chatSessionId } = req.body;
    // Coerce missing/"null"-string types to a sane default (client may send literal "null").
    const apptType = appointmentType && appointmentType !== 'null' ? appointmentType : 'Consultation';

    const doctor = await client.query(
      `SELECT d.consultation_price, d.currency, p.first_name, p.last_name, d.user_id as doctor_user_id
       FROM doctors d
       JOIN users u ON u.id = d.user_id
       JOIN user_profiles p ON p.user_id = d.user_id
       WHERE d.id = $1 AND u.is_active = true AND d.license_verified = 'verified'`,
      [doctorId]
    );
    if (doctor.rows.length === 0) return res.status(404).json({ error: 'Doctor not found' });

    const fee = parseFloat(doctor.rows[0].consultation_price);
    const serviceCharge = fee * 0.05;
    const tax = (fee + serviceCharge) * 0.05;
    const insurance = await client.query(
      'SELECT coverage_percentage FROM insurance_info WHERE user_id = $1 AND is_primary = true',
      [req.user.id]
    );
    const coverage = insurance.rows.length > 0
      ? (fee + serviceCharge + tax) * (insurance.rows[0].coverage_percentage / 100) : 0;
    const totalDue = fee + serviceCharge + tax - coverage;
    const confirmationId = 'MED-' + crypto.randomBytes(4).toString('hex').toUpperCase();

    await client.query('BEGIN');

    // Pessimistic lock — any concurrent transaction trying to book the same slot
    // will block here until this transaction commits or rolls back.
    const conflict = await client.query(
      `SELECT id FROM appointments
       WHERE doctor_id = $1 AND appointment_date = $2 AND start_time = $3
       AND status NOT IN ('cancelled', 'no_show')
       FOR UPDATE`,
      [doctorId, appointmentDate, startTime]
    );
    if (conflict.rows.length > 0) {
      await client.query('ROLLBACK');
      return res.status(409).json({ error: 'This time slot is already booked. Please choose another time.' });
    }

    const result = await client.query(
      `INSERT INTO appointments (patient_id, doctor_id, location_id, appointment_date, start_time,
       status, appointment_type, notes, consultation_fee, total_due, confirmation_id, chat_session_id)
       VALUES ($1,$2,$3,$4,$5,'pending',$6,$7,$8,$9,$10,$11) RETURNING *`,
      [req.user.id, doctorId, locationId, appointmentDate, startTime, apptType, notes, fee, totalDue, confirmationId, chatSessionId || null]
    );

    await client.query(
      `INSERT INTO schedule_items (patient_id, item_date, item_time, item_type, title, detail, doctor_name, icon_name, color_class, text_color_class)
       VALUES ($1,$2,$3,'appointment',$4,$5,$6,'Stethoscope','bg-purple-100','text-purple-800')`,
      [req.user.id, appointmentDate, startTime, apptType, notes || '',
       `Dr. ${doctor.rows[0].first_name || ''} ${doctor.rows[0].last_name || ''}`.trim() || null]
    );

    await client.query(
      `INSERT INTO notifications (user_id, type, title, message, icon_name, color_class, bg_class)
       VALUES ($1, 'appointment', 'Appointment Requested', $2, 'Clock', 'text-purple-600', 'bg-purple-50')`,
      [req.user.id, `Appointment requested for ${appointmentDate} at ${startTime} — pending doctor confirmation`]
    );

    // Insert 3 appointment reminders
    const newApptId = result.rows[0].id;
    await client.query(
      `INSERT INTO appointment_reminders (appointment_id, patient_id, remind_at, stage) VALUES
       ($1, $2, ($3::date + $4::time) - INTERVAL '24 hours', '24h'),
       ($1, $2, ($3::date + $4::time) - INTERVAL '2 hours',  '2h'),
       ($1, $2, ($3::date + $4::time) - INTERVAL '30 minutes', '30min')`,
      [newApptId, req.user.id, appointmentDate, startTime]
    );

    await client.query('COMMIT');

    emitToUser(req.app, req.user.id, 'notification', { type: 'appointment', message: 'Appointment requested — pending confirmation' });
    emitToUser(req.app, doctor.rows[0].doctor_user_id, 'new_appointment', {
      appointmentId: newApptId,
      appointmentDate,
      startTime,
      appointmentType: apptType,
    });
    sendPushToUser(req.user.id, 'Appointment Requested', `Your appointment request for ${appointmentDate} at ${startTime} is pending doctor confirmation.`).catch(() => {});

    res.status(201).json(result.rows[0]);
  } catch (err) {
    await client.query('ROLLBACK').catch(() => {});
    if (err.code === '23505') {
      return res.status(409).json({ error: 'This time slot is already booked' });
    }
    next(err);
  } finally {
    client.release();
  }
});

// GET /api/appointments
router.get('/', validateQuery(schemas.listAppointments), async (req, res, next) => {
  try {
    const { status, from, to } = req.query;
    let sql, params;

    if (req.user.role === 'doctor' && req.query.view !== 'patient') {
      const doc = await query('SELECT id FROM doctors WHERE user_id = $1', [req.user.id]);
      if (doc.rows.length === 0) return res.status(403).json({ error: 'Not a doctor' });
      sql = `SELECT a.*, pp.first_name as patient_first, pp.last_name as patient_last,
                    pp.require_join_now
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
      sql += ' ORDER BY a.appointment_date ASC, a.start_time ASC NULLS LAST';
    } else {
      sql += ' ORDER BY a.appointment_date DESC, a.start_time DESC NULLS LAST';
    }

    // limit=N support (used by homepage to fetch the single next appointment);
    // defaults to 200 so the list is never unbounded.
    const lim = parseInt(req.query.limit, 10);
    sql += ` LIMIT $${params.length + 1}`;
    params.push(!isNaN(lim) && lim > 0 ? lim : 200);

    const result = await query(sql, params);
    res.json(result.rows);
  } catch (err) { next(err); }
});

// PUT /api/appointments/referrals/:id/upload — lab/radiology uploads result
router.put('/referrals/:id/upload', authorize('lab', 'hospital'), validate(schemas.referralUpload), async (req, res, next) => {
  try {
    const { resultsPayloadUrl, notes } = req.body;

    const ref = await query(
      `UPDATE referrals SET results_payload_url = $1, results_uploaded_at = NOW(), status = 'uploaded',
       notes = COALESCE($3, notes)
       WHERE id = $2 RETURNING patient_id, type`,
      [resultsPayloadUrl, req.params.id, notes || null]
    );
    if (ref.rows.length === 0) return res.status(404).json({ error: 'Referral not found' });

    const { patient_id, type } = ref.rows[0];

    await query(
      `INSERT INTO notifications (user_id, type, title, message)
       VALUES ($1, 'update', 'Test Results Ready', $2)`,
      [patient_id, `Your ${type === 'xray' ? 'radiology' : 'lab'} results are now available. Please review with your doctor.`]
    );

    await query(
      `INSERT INTO medical_histories (patient_id, event_type, event_date, referral_id, notes, document_url)
       VALUES ($1, 'lab_result', CURRENT_DATE, $2, $3, $4)`,
      [patient_id, req.params.id, notes || 'Results uploaded', resultsPayloadUrl]
    );

    emitToUser(req.app, patient_id, 'referral_result_ready', { referralId: req.params.id });
    sendPushToUser(patient_id, 'Test Results Ready', 'Your results are available. Schedule a follow-up to review them.').catch(() => {});

    res.json({ message: 'Results uploaded', referralId: req.params.id });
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
      `INSERT INTO lab_orders (patient_id, lab_id, referring_doctor_id, order_number, source, notes, referral_id)
       VALUES ($1, $2, $3, $4, 'doctor_referral', $5, $6) RETURNING id`,
      [patientId, labId, doc.rows[0].id, orderNum, reason, referralRow.rows[0].id]
    );
    const orderId = orderRow.rows[0].id;

    // TODO batch insert — bounded by Joi .max() on tests; safe to leave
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

// PUT /api/appointments/:id/status (doctor: confirm or complete)
router.put('/:id/status', authorize('doctor'), validate(schemas.appointmentStatus), async (req, res, next) => {
  try {
    const { status } = req.body;
    const doc = await query('SELECT id FROM doctors WHERE user_id = $1', [req.user.id]);
    if (doc.rows.length === 0) return res.status(403).json({ error: 'Not a doctor' });
    const result = await query(
      `UPDATE appointments SET status = $1 WHERE id = $2 AND doctor_id = $3 RETURNING *`,
      [status, req.params.id, doc.rows[0].id]
    );
    if (result.rows.length === 0) return res.status(404).json({ error: 'Appointment not found' });
    emitToUser(req.app, req.user.id, 'appointment_status_changed', { id: req.params.id, status });
    res.json(result.rows[0]);
  } catch (err) { next(err); }
});

// PUT /api/appointments/:id/complete-visit — post-visit dispatcher
// Body: { nextAction: 'none'|'followup'|'lab'|'xray', diagnosis?, labId?, tests?[], xrayType?, referralNotes?, followupDate? }
router.put('/:id/complete-visit', authorize('doctor'), validate(schemas.completeVisit), async (req, res, next) => {
  const client = await pool.connect();
  try {
    const { nextAction = 'none', diagnosis, labId, tests = [], xrayType, referralNotes, followupDate, referrals = [], medications = [] } = req.body;

    const doc = await client.query('SELECT id, user_id FROM doctors WHERE user_id = $1', [req.user.id]);
    if (doc.rows.length === 0) return res.status(403).json({ error: 'Not a doctor' });
    const doctorId = doc.rows[0].id;

    const appt = await client.query(
      `SELECT a.*, pp.first_name as patient_first, pp.last_name as patient_last,
              dp.first_name as doc_first, dp.last_name as doc_last
       FROM appointments a
       JOIN user_profiles pp ON pp.user_id = a.patient_id
       JOIN user_profiles dp ON dp.user_id = $2
       WHERE a.id = $1 AND a.doctor_id = $3`,
      [req.params.id, req.user.id, doctorId]
    );
    if (appt.rows.length === 0) return res.status(404).json({ error: 'Appointment not found' });
    const apt = appt.rows[0];

    await client.query('BEGIN');

    // Mark completed
    await client.query(
      `UPDATE appointments SET status = 'completed' WHERE id = $1`,
      [req.params.id]
    );

    // Write medical history entry
    await client.query(
      `INSERT INTO medical_histories (patient_id, event_type, event_date, appointment_id, doctor_name, diagnosis, notes)
       VALUES ($1, 'appointment', $2, $3, $4, $5, $6)`,
      [apt.patient_id, apt.appointment_date, req.params.id,
       `Dr. ${apt.doc_first} ${apt.doc_last}`, diagnosis || null, referralNotes || null]
    );

    let referralId = null;
    const referralIds = [];

    // Creates one referrals row (+ optional lab assignment, lab_order, lab_order_items,
    // and a per-referral medical_histories event) for a single referral spec.
    // Returns the new referral id.
    async function createReferral({ type, labId: refLabId, tests: refTests = [], notes }) {
      const refType = type;
      const isImaging = refType === 'xray' || refType === 'mri';
      const ref = await client.query(
        `INSERT INTO referrals (from_doctor_id, patient_id, appointment_id, type, reason, notes, status)
         VALUES ($1, $2, $3, $4, $5, $6, 'pending') RETURNING id`,
        [doctorId, apt.patient_id, req.params.id, refType,
         diagnosis || `${refType.toUpperCase()} referral`, notes || null]
      );
      const newRefId = ref.rows[0].id;

      // Validate the chosen lab (if any). A null/invalid lab leaves the order
      // unassigned so the patient can pick a lab later via
      // PUT /api/medical-history/referrals/:id/destination.
      let validLab = null;
      if (refLabId) {
        const labCheck = await client.query('SELECT id, user_id FROM labs WHERE id = $1', [refLabId]);
        if (labCheck.rows.length > 0) {
          validLab = labCheck.rows[0];
          await client.query(`UPDATE referrals SET to_lab_id = $1 WHERE id = $2`, [refLabId, newRefId]);
        }
      }

      // Always create the lab_order (lab_id is nullable) so the referral is
      // trackable and visible to the referring doctor, and the requested tests
      // are preserved even before a lab is chosen.
      const orderNum = (isImaging ? 'XRAY-' : 'LAB-') + Date.now().toString(36).toUpperCase();
      const order = await client.query(
        `INSERT INTO lab_orders (patient_id, lab_id, referring_doctor_id, order_number, source, notes, referral_id)
         VALUES ($1, $2, $3, $4, 'doctor_referral', $5, $6) RETURNING id`,
        [apt.patient_id, validLab ? refLabId : null, doctorId, orderNum, notes || null, newRefId]
      );
      for (const t of refTests) {
        await client.query('INSERT INTO lab_order_items (order_id, test_name) VALUES ($1, $2)', [order.rows[0].id, t]);
      }
      if (validLab && validLab.user_id) {
        emitToUser(req.app, validLab.user_id, 'new_lab_order', { orderId: order.rows[0].id, orderNum, type: refType });
      }

      // Per-referral medical_histories event row
      await client.query(
        `INSERT INTO medical_histories (patient_id, event_type, event_date, appointment_id, doctor_name, diagnosis, notes)
         VALUES ($1, 'referral', $2, $3, $4, $5, $6)`,
        [apt.patient_id, apt.appointment_date, req.params.id,
         `Dr. ${apt.doc_first} ${apt.doc_last}`, diagnosis || null, notes || `${refType.toUpperCase()} referral`]
      );

      return newRefId;
    }

    if (Array.isArray(referrals) && referrals.length > 0) {
      // Multi-referral path: one referrals row + lab_order per entry, all in this transaction.
      for (const r of referrals) {
        const id = await createReferral({ type: r.type, labId: r.labId, tests: r.tests, notes: r.notes });
        referralIds.push(id);
      }
      referralId = referralIds[0] || null;

      await client.query(
        `INSERT INTO notifications (user_id, type, title, message)
         VALUES ($1, 'update', $2, $3)`,
        [apt.patient_id, 'Referrals Issued',
         referrals.length > 1
           ? `Your doctor issued ${referrals.length} referrals. Please schedule your tests.`
           : 'Your doctor has issued a referral. Please schedule your test.']
      );

    } else if (nextAction === 'lab' || nextAction === 'xray') {
      // Legacy single-referral path (back-compat)
      const refType = nextAction === 'xray' ? 'xray' : 'lab';
      const id = await createReferral({ type: refType, labId, tests, notes: referralNotes });
      referralId = id;
      referralIds.push(id);

      await client.query(
        `INSERT INTO notifications (user_id, type, title, message)
         VALUES ($1, 'update', $2, $3)`,
        [apt.patient_id,
         nextAction === 'xray' ? 'X-Ray Referral' : 'Lab Referral',
         `Your doctor has issued a ${nextAction === 'xray' ? 'radiology' : 'lab'} referral. Please schedule your test.`]
      );

    } else if (nextAction === 'followup') {
      const fireAt = followupDate ? new Date(followupDate) : new Date(Date.now() + 7 * 24 * 60 * 60 * 1000);
      await client.query(
        `INSERT INTO followup_reminders (patient_id, appointment_id, fire_at)
         VALUES ($1, $2, $3)`,
        [apt.patient_id, req.params.id, fireAt]
      );
      // Surface the follow-up on the patient timeline (mirrors referral/prescription paths).
      // event_date uses the same date driving fire_at so the timeline matches the reminder.
      await client.query(
        `INSERT INTO medical_histories (patient_id, event_type, event_date, appointment_id, doctor_name, diagnosis, notes)
         VALUES ($1, 'followup', $2, $3, $4, $5, $6)`,
        [apt.patient_id, fireAt, req.params.id,
         `Dr. ${apt.doc_first} ${apt.doc_last}`, diagnosis || null,
         'Follow-up recommended']
      );
      await client.query(
        `INSERT INTO notifications (user_id, type, title, message)
         VALUES ($1, 'appointment', 'Follow-up Recommended', $2)`,
        [apt.patient_id, `Your doctor recommends a follow-up consultation.`]
      );
      // Materialize the follow-up as a real (time-less) appointment so it surfaces in the
      // doctor's GET / list + schedule. start_time stays NULL until a doctor/staff sets it
      // via PUT /:id/set-time; no appointment_reminders yet (no time). Same txn client →
      // rolls back with the rest if completion fails.
      await client.query(
        `INSERT INTO appointments (patient_id, doctor_id, location_id, appointment_date, start_time, status, appointment_type)
         VALUES ($1, $2, $3, $4, NULL, 'pending', 'Follow-up')`,
        [apt.patient_id, apt.doctor_id, apt.location_id || null, followupDate || fireAt]
      );
    }

    // Prescriptions: persist the visit's medication list so the patient's
    // "My Medications" tab (medications table) AND Medical History → Prescriptions
    // (prescriptions ⊕ prescription_items) both surface it. All inside this txn —
    // a failure here rolls back the whole completion (ROLLBACK in catch).
    const rxList = Array.isArray(medications)
      ? medications.filter(m => m && typeof m.name === 'string' && m.name.trim())
      : [];
    let prescriptionId = null;
    if (rxList.length > 0) {
      const doctorName = `Dr. ${apt.doc_first} ${apt.doc_last}`;

      // One prescriptions header row for this visit.
      const rx = await client.query(
        `INSERT INTO prescriptions (appointment_id, patient_id, doctor_id, diagnosis, notes)
         VALUES ($1, $2, $3, $4, $5) RETURNING id`,
        [req.params.id, apt.patient_id, doctorId, diagnosis || null, referralNotes || null]
      );
      prescriptionId = rx.rows[0].id;

      for (const m of rxList) {
        const name = m.name.trim();
        const dosage = m.dosage || null;
        const frequency = m.frequency || null;
        const duration = m.duration || null;
        const instructions = m.instructions || null;
        const price = (m.price === null || m.price === undefined) ? 0 : m.price;

        // Prescription line item (Medical History → Prescriptions reads this).
        await client.query(
          `INSERT INTO prescription_items (prescription_id, medication_name, dosage, frequency, duration, instructions)
           VALUES ($1, $2, $3, $4, $5, $6)`,
          [prescriptionId, name, dosage, frequency, duration, instructions]
        );

        // Patient-linked medications row (My Medications tab + refill target),
        // with price set so refill pricing has a value to work from.
        await client.query(
          `INSERT INTO medications (patient_id, name, dosage, frequency, prescribing_doctor, price)
           VALUES ($1, $2, $3, $4, $5, $6)`,
          [apt.patient_id, name, dosage, frequency, doctorName, price]
        );
      }

      // Timeline pill: one prescription event for the whole set.
      await client.query(
        `INSERT INTO medical_histories (patient_id, event_type, event_date, appointment_id, doctor_name, diagnosis, notes)
         VALUES ($1, 'prescription', $2, $3, $4, $5, $6)`,
        [apt.patient_id, apt.appointment_date, req.params.id, doctorName, diagnosis || null,
         rxList.length > 1 ? `${rxList.length} medications prescribed` : `${rxList[0].name.trim()} prescribed`]
      );

      await client.query(
        `INSERT INTO notifications (user_id, type, title, message)
         VALUES ($1, 'update', 'New Prescription', $2)`,
        [apt.patient_id,
         rxList.length > 1
           ? `Your doctor prescribed ${rxList.length} medications. Check My Medications.`
           : 'Your doctor issued a new prescription. Check My Medications.']
      );
    }

    await client.query('COMMIT');

    emitToUser(req.app, apt.patient_id, 'appointment_completed', { appointmentId: req.params.id, nextAction });

    // Fire referral_result_ready + FCM ONCE for the whole referral set.
    const referralCount = referralIds.length;
    if (referralCount > 0) {
      emitToUser(req.app, apt.patient_id, 'referral_result_ready', { appointmentId: req.params.id, referralIds });
    }

    const pushMsg = referralCount > 1
      ? `Your doctor issued ${referralCount} referrals — please schedule your tests.`
      : nextAction === 'followup'
      ? 'Your doctor recommends a follow-up consultation.'
      : referralCount === 1
      ? (nextAction === 'xray' ? 'X-Ray referral issued — please schedule your scan.' : 'Lab referral issued — please schedule your test.')
      : 'Your visit is complete.';
    sendPushToUser(apt.patient_id, 'Visit Complete', pushMsg).catch(() => {});

    res.json({ message: 'Visit completed', nextAction, referralId, referralIds, prescriptionId });
  } catch (err) {
    await client.query('ROLLBACK').catch(() => {});
    next(err);
  } finally {
    client.release();
  }
});

// PUT /api/appointments/:id/cancel
router.put('/:id/cancel', authorize('patient', 'doctor'), async (req, res, next) => {
  try {
    const appt = await query(
      `SELECT patient_id FROM appointments WHERE id = $1 AND (patient_id = $2 OR doctor_id IN (SELECT id FROM doctors WHERE user_id = $2))`,
      [req.params.id, req.user.id]
    );
    if (appt.rows.length === 0) return res.status(404).json({ error: 'Appointment not found' });

    await query(`UPDATE appointments SET status = 'cancelled' WHERE id = $1`, [req.params.id]);

    await query(
      `UPDATE appointment_reminders SET is_cancelled = true WHERE appointment_id = $1 AND sent_at IS NULL`,
      [req.params.id]
    );

    const patientId = appt.rows[0].patient_id;
    sendPushToUser(patientId, 'Appointment Cancelled', 'Your appointment has been cancelled.').catch(() => {});

    res.json({ message: 'Appointment cancelled' });
  } catch (err) { next(err); }
});

// POST /api/appointments/:id/reschedule
router.post('/:id/reschedule', authorize('patient'), async (req, res, next) => {
  const client = await pool.connect();
  try {
    const { newDate, newTime, notes } = req.body;
    if (!newDate || !newTime) return res.status(400).json({ error: 'newDate and newTime required' });

    const appt = await client.query(
      `SELECT * FROM appointments WHERE id = $1 AND patient_id = $2 AND status NOT IN ('cancelled','completed')`,
      [req.params.id, req.user.id]
    );
    if (appt.rows.length === 0) return res.status(404).json({ error: 'Appointment not found' });

    await client.query('BEGIN');

    // Pessimistic lock — same double-booking guard used in POST /book.
    const conflict = await client.query(
      `SELECT id FROM appointments
       WHERE doctor_id = $1 AND appointment_date = $2 AND start_time = $3
       AND status NOT IN ('cancelled', 'no_show') AND id != $4
       FOR UPDATE`,
      [appt.rows[0].doctor_id, newDate, newTime, req.params.id]
    );
    if (conflict.rows.length > 0) {
      await client.query('ROLLBACK');
      return res.status(409).json({ error: 'This time slot is already booked. Please choose another time.' });
    }

    // COALESCE: absent/null notes keeps the existing value; a sent string (even '') replaces it
    await client.query(
      `UPDATE appointments SET appointment_date = $1, start_time = $2, notes = COALESCE($4, notes) WHERE id = $3`,
      [newDate, newTime, req.params.id, typeof notes === 'string' ? notes : null]
    );

    // Cancel old unsent reminders and insert new ones
    await client.query(
      `DELETE FROM appointment_reminders WHERE appointment_id = $1 AND sent_at IS NULL`,
      [req.params.id]
    );
    await client.query(
      `INSERT INTO appointment_reminders (appointment_id, patient_id, remind_at, stage) VALUES
       ($1, $2, ($3::date + $4::time) - INTERVAL '24 hours', '24h'),
       ($1, $2, ($3::date + $4::time) - INTERVAL '2 hours',  '2h'),
       ($1, $2, ($3::date + $4::time) - INTERVAL '30 minutes', '30min')`,
      [req.params.id, req.user.id, newDate, newTime]
    );

    await client.query('COMMIT');

    sendPushToUser(req.user.id, 'Appointment Rescheduled', `Your appointment has been moved to ${newDate} at ${newTime}.`).catch(() => {});
    res.json({ message: 'Appointment rescheduled', newDate, newTime });
  } catch (err) {
    await client.query('ROLLBACK').catch(() => {});
    if (err.code === '23505') {
      return res.status(409).json({ error: 'This time slot is already booked' });
    }
    next(err);
  } finally {
    client.release();
  }
});

// PUT /api/appointments/:id/set-time — doctor/staff assign a time to a time-less appointment (e.g. follow-up)
// Doctor: may set time only on their own appointment. Staff: no clinic-scope model exists, so
// the appointment must simply exist (404 otherwise) — never silently allow cross-clinic writes.
router.put('/:id/set-time', authorize('doctor', 'staff'), validate(schemas.setAppointmentTime), async (req, res, next) => {
  const client = await pool.connect();
  try {
    const { startTime, appointmentDate, notes } = req.body;

    // Resolve ownership/scope.
    let appt;
    if (req.user.role === 'doctor') {
      const doc = await client.query('SELECT id FROM doctors WHERE user_id = $1', [req.user.id]);
      if (doc.rows.length === 0) return res.status(403).json({ error: 'Not a doctor' });
      appt = await client.query(
        `SELECT * FROM appointments WHERE id = $1 AND doctor_id = $2 AND status NOT IN ('cancelled','completed')`,
        [req.params.id, doc.rows[0].id]
      );
    } else {
      // staff
      appt = await client.query(
        `SELECT * FROM appointments WHERE id = $1 AND status NOT IN ('cancelled','completed')`,
        [req.params.id]
      );
    }
    if (appt.rows.length === 0) return res.status(404).json({ error: 'Appointment not found' });

    const row = appt.rows[0];
    const targetDate = appointmentDate || row.appointment_date;

    await client.query('BEGIN');

    // Pessimistic double-booking guard — same pattern as POST /book + reschedule.
    const conflict = await client.query(
      `SELECT id FROM appointments
       WHERE doctor_id = $1 AND appointment_date = $2 AND start_time = $3
       AND status NOT IN ('cancelled', 'no_show') AND id != $4
       FOR UPDATE`,
      [row.doctor_id, targetDate, startTime, req.params.id]
    );
    if (conflict.rows.length > 0) {
      await client.query('ROLLBACK');
      return res.status(409).json({ error: 'This time slot is already booked. Please choose another time.' });
    }

    // COALESCE on date keeps existing when appointmentDate absent; notes optional.
    const updated = await client.query(
      `UPDATE appointments
       SET start_time = $1, appointment_date = COALESCE($2, appointment_date), notes = COALESCE($4, notes)
       WHERE id = $3 RETURNING *`,
      [startTime, appointmentDate || null, req.params.id, typeof notes === 'string' ? notes : null]
    );

    // (Re)insert the 3 reminder rows now that the appointment has a concrete time.
    await client.query(
      `DELETE FROM appointment_reminders WHERE appointment_id = $1 AND sent_at IS NULL`,
      [req.params.id]
    );
    await client.query(
      `INSERT INTO appointment_reminders (appointment_id, patient_id, remind_at, stage) VALUES
       ($1, $2, ($3::date + $4::time) - INTERVAL '24 hours', '24h'),
       ($1, $2, ($3::date + $4::time) - INTERVAL '2 hours',  '2h'),
       ($1, $2, ($3::date + $4::time) - INTERVAL '30 minutes', '30min')`,
      [req.params.id, row.patient_id, targetDate, startTime]
    );

    await client.query('COMMIT');

    emitToUser(req.app, row.patient_id, 'appointment_status_changed', { id: req.params.id, status: row.status });
    sendPushToUser(row.patient_id, 'Appointment Scheduled', `Your appointment is set for ${targetDate} at ${startTime}.`).catch(() => {});

    res.json(updated.rows[0]);
  } catch (err) {
    await client.query('ROLLBACK').catch(() => {});
    if (err.code === '23505') {
      return res.status(409).json({ error: 'This time slot is already booked' });
    }
    next(err);
  } finally {
    client.release();
  }
});

// PUT /api/appointments/:id/patient-join — patient signals they are ready; unlocks doctor profile view
router.put('/:id/patient-join', authorize('patient'), async (req, res, next) => {
  try {
    const result = await query(
      `UPDATE appointments SET patient_joined_at = NOW()
       WHERE id = $1 AND patient_id = $2 AND status = 'confirmed'
       RETURNING id, patient_joined_at`,
      [req.params.id, req.user.id]
    );
    if (result.rows.length === 0) return res.status(404).json({ error: 'Confirmed appointment not found' });
    res.json({ joined: true, patientJoinedAt: result.rows[0].patient_joined_at });
  } catch (err) { next(err); }
});

// GET /api/appointments/:id/patient-profile — doctor fetches patient profile for an appointment
// Access gate: patient_joined_at IS NOT NULL, OR patient's require_join_now = false
router.get('/:id/patient-profile', authorize('doctor'), async (req, res, next) => {
  try {
    const doc = await query('SELECT id FROM doctors WHERE user_id = $1', [req.user.id]);
    if (doc.rows.length === 0) return res.status(403).json({ error: 'Not a doctor' });

    const apt = await query(
      `SELECT a.patient_id, a.patient_joined_at, a.status, pp.require_join_now
       FROM appointments a
       JOIN user_profiles pp ON pp.user_id = a.patient_id
       WHERE a.id = $1 AND a.doctor_id = $2`,
      [req.params.id, doc.rows[0].id]
    );
    if (apt.rows.length === 0) return res.status(404).json({ error: 'Appointment not found' });

    const { patient_id, patient_joined_at, status, require_join_now } = apt.rows[0];
    if (!patient_joined_at && require_join_now && status !== 'completed') {
      return res.status(403).json({ error: 'Patient has not joined yet' });
    }

    const [profileResult, historyResult, medsResult, rxResult, pastApptResult, labResult] = await Promise.all([
      query(
        `SELECT p.first_name, p.last_name, p.date_of_birth, p.gender, p.blood_type,
                p.allergies_encrypted AS allergies,
                p.organ_donor, p.emergency_contact_name, p.emergency_contact_phone,
                p.chronic_diseases_encrypted, p.previous_operations_encrypted, p.transplants_encrypted
         FROM user_profiles p WHERE p.user_id = $1`,
        [patient_id]
      ),
      query(
        `SELECT event_type, TO_CHAR(event_date, 'DD Mon YYYY') AS event_date, doctor_name, diagnosis, notes
         FROM medical_histories WHERE patient_id = $1
         ORDER BY event_date DESC, created_at DESC LIMIT 10`,
        [patient_id]
      ),
      query(
        `SELECT name, dosage, frequency, prescribing_doctor
         FROM medications WHERE patient_id = $1 ORDER BY created_at DESC`,
        [patient_id]
      ),
      query(
        `SELECT p.id, TO_CHAR(p.prescribed_at, 'DD Mon YYYY') AS prescribed_at,
                p.diagnosis, p.notes,
                u.first_name || ' ' || u.last_name AS doctor_name,
                COALESCE(
                  json_agg(json_build_object(
                    'name', pi.medication_name,
                    'dosage', pi.dosage,
                    'frequency', pi.frequency,
                    'duration', pi.duration
                  )) FILTER (WHERE pi.id IS NOT NULL),
                  '[]'
                ) AS items
         FROM prescriptions p
         LEFT JOIN prescription_items pi ON pi.prescription_id = p.id
         JOIN doctors d ON d.id = p.doctor_id
         JOIN user_profiles u ON u.user_id = d.user_id
         WHERE p.patient_id = $1
         GROUP BY p.id, u.first_name, u.last_name
         ORDER BY p.prescribed_at DESC LIMIT 20`,
        [patient_id]
      ),
      query(
        `SELECT TO_CHAR(a.appointment_date, 'DD Mon YYYY') AS date,
                a.appointment_type,
                u.first_name || ' ' || u.last_name AS doctor_name
         FROM appointments a
         JOIN doctors d ON d.id = a.doctor_id
         JOIN user_profiles u ON u.user_id = d.user_id
         WHERE a.patient_id = $1 AND a.status = 'completed'
         ORDER BY a.appointment_date DESC LIMIT 10`,
        [patient_id]
      ),
      // All released lab results for the patient — ANY referring doctor.
      // Access already gated above (caller is the patient's treating doctor for this appt).
      query(
        `SELECT lr.id, TO_CHAR(lr.result_date, 'DD Mon YYYY') AS result_date,
                lr.file_url, lo.order_number, l.name AS lab_name,
                COALESCE(
                  json_agg(json_build_object(
                    'id', lri.id, 'testName', lri.test_name, 'value', lri.value,
                    'unit', lri.unit, 'referenceRange', lri.reference_range,
                    'flag', COALESCE(lri.flag, 'normal')
                  ) ORDER BY lri.test_name) FILTER (WHERE lri.id IS NOT NULL),
                  '[]'
                ) AS items
           FROM lab_results lr
           JOIN lab_orders lo             ON lo.id = lr.order_id
           LEFT JOIN labs l               ON l.id = lr.lab_id
           LEFT JOIN lab_result_items lri ON lri.result_id = lr.id
          WHERE lr.patient_id = $1 AND lr.is_released = true
          GROUP BY lr.id, lo.order_number, l.name
          ORDER BY lr.result_date DESC LIMIT 30`,
        [patient_id]
      ),
    ]);

    if (profileResult.rows.length === 0) return res.status(404).json({ error: 'Patient profile not found' });

    const profile = profileResult.rows[0];
    const { decrypt } = require('../utils/crypto');
    profile.allergies = decrypt(profile.allergies);
    // Encrypted-only clinical PII: decrypt the encrypted col (null when null).
    // Never return raw ciphertext to the doctor.
    profile.chronic_diseases = decryptField(profile.chronic_diseases_encrypted);
    profile.previous_operations = decryptField(profile.previous_operations_encrypted);
    profile.transplants = decryptField(profile.transplants_encrypted);
    delete profile.chronic_diseases_encrypted;
    delete profile.previous_operations_encrypted;
    delete profile.transplants_encrypted;

    res.json({
      profile,
      medicalHistory: historyResult.rows,
      medications: medsResult.rows,
      prescriptions: rxResult.rows,
      pastAppointments: pastApptResult.rows,
      labResults: labResult.rows.map(r => ({
        ...r,
        documentUrl: resultDocumentUrl(req, { storedFileUrl: r.file_url, userId: req.user.id, resultId: r.id }),
      })),
    });
  } catch (err) { next(err); }
});

// POST /api/appointments/:id/review — patient submits rating for a completed appointment
router.post('/:id/review', authorize('patient'), async (req, res, next) => {
  try {
    const { rating, comment } = req.body;
    const parsedRating = parseInt(rating, 10);
    if (!Number.isInteger(parsedRating) || parsedRating < 1 || parsedRating > 5) {
      return res.status(400).json({ error: 'rating must be an integer between 1 and 5' });
    }
    if (comment && comment.length > 500) {
      return res.status(400).json({ error: 'comment must not exceed 500 characters' });
    }

    const apt = await query(
      `SELECT patient_id, doctor_id, status FROM appointments WHERE id = $1`,
      [req.params.id]
    );
    if (apt.rows.length === 0) return res.status(404).json({ error: 'Appointment not found' });
    if (apt.rows[0].patient_id !== req.user.id) return res.status(403).json({ error: 'Forbidden' });
    if (apt.rows[0].status !== 'completed') return res.status(400).json({ error: 'Can only review completed appointments' });

    const doctorId = apt.rows[0].doctor_id;

    const review = await query(
      `INSERT INTO doctor_reviews (appointment_id, patient_id, doctor_id, rating, comment)
       VALUES ($1, $2, $3, $4, $5) RETURNING *`,
      [req.params.id, req.user.id, doctorId, parsedRating, comment || null]
    );

    await query(
      `UPDATE doctors
       SET rating = (SELECT ROUND(AVG(rating)::numeric, 2) FROM doctor_reviews WHERE doctor_id = $1 AND is_visible = true),
           review_count = (SELECT COUNT(*) FROM doctor_reviews WHERE doctor_id = $1 AND is_visible = true)
       WHERE id = $1`,
      [doctorId]
    );

    res.status(201).json(review.rows[0]);
  } catch (err) {
    if (err.code === '23505') return res.status(409).json({ error: 'Review already submitted for this appointment' });
    next(err);
  }
});

module.exports = router;

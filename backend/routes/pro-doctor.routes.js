'use strict';

const express = require('express');
const router = express.Router();
const Joi = require('joi');
const { pool } = require('../config/database');
const { authenticate, authorize } = require('../middleware/auth');
const { requirePremium } = require('../middleware/premium');
const { encrypt, decrypt } = require('../utils/crypto');

router.use(authenticate, authorize('doctor'), requirePremium);

// ─── Helpers ─────────────────────────────────────────────────────────────────

async function getDoctorId(userId) {
  const { rows } = await pool.query(
    'SELECT id FROM doctors WHERE user_id = $1',
    [userId]
  );
  return rows[0]?.id || null;
}

// ─── NOTE TEMPLATES ──────────────────────────────────────────────────────────

const noteTemplateSchema = Joi.object({
  title:   Joi.string().min(1).max(255).required(),
  content: Joi.string().min(1).max(10000).required(),
});

router.get('/note-templates', async (req, res, next) => {
  try {
    const doctorId = await getDoctorId(req.user.id);
    if (!doctorId) return res.status(404).json({ error: 'Doctor profile not found' });
    const { rows } = await pool.query(
      `SELECT * FROM note_templates WHERE doctor_id = $1 ORDER BY created_at DESC`,
      [doctorId]
    );
    res.json({ templates: rows });
  } catch (err) { next(err); }
});

router.post('/note-templates', async (req, res, next) => {
  try {
    const { error, value } = noteTemplateSchema.validate(req.body, { abortEarly: false, stripUnknown: true });
    if (error) return res.status(400).json({ error: 'Validation failed', details: error.details.map(d => d.message) });

    const doctorId = await getDoctorId(req.user.id);
    if (!doctorId) return res.status(404).json({ error: 'Doctor profile not found' });

    const { rows: [template] } = await pool.query(
      `INSERT INTO note_templates (doctor_id, title, content) VALUES ($1, $2, $3) RETURNING *`,
      [doctorId, value.title, value.content]
    );
    res.status(201).json({ template });
  } catch (err) { next(err); }
});

router.put('/note-templates/:id', async (req, res, next) => {
  try {
    const { title, content } = req.body;
    const doctorId = await getDoctorId(req.user.id);
    if (!doctorId) return res.status(404).json({ error: 'Doctor profile not found' });

    const { rows: [template] } = await pool.query(
      `UPDATE note_templates
       SET title   = COALESCE($3, title),
           content = COALESCE($4, content)
       WHERE id = $1 AND doctor_id = $2
       RETURNING *`,
      [req.params.id, doctorId, title || null, content || null]
    );
    if (!template) return res.status(404).json({ error: 'Template not found' });
    res.json({ template });
  } catch (err) { next(err); }
});

router.delete('/note-templates/:id', async (req, res, next) => {
  try {
    const doctorId = await getDoctorId(req.user.id);
    if (!doctorId) return res.status(404).json({ error: 'Doctor profile not found' });

    const { rows: [template] } = await pool.query(
      `DELETE FROM note_templates WHERE id = $1 AND doctor_id = $2 RETURNING id`,
      [req.params.id, doctorId]
    );
    if (!template) return res.status(404).json({ error: 'Template not found' });
    res.json({ deleted: true });
  } catch (err) { next(err); }
});

// ─── TELEMEDICINE ─────────────────────────────────────────────────────────────

const telemedicineSchema = Joi.object({
  patient_id:       Joi.string().uuid().required(),
  appointment_id:   Joi.string().uuid().allow(null, ''),
  session_url:      Joi.string().uri().max(2048).required(),
  status:           Joi.string().valid('scheduled', 'active', 'completed', 'cancelled').default('scheduled'),
  scheduled_at:     Joi.date().iso().required(),
  duration_minutes: Joi.number().integer().min(1).max(480).required(),
});

router.get('/telemedicine', async (req, res, next) => {
  try {
    const doctorId = await getDoctorId(req.user.id);
    if (!doctorId) return res.status(404).json({ error: 'Doctor profile not found' });

    // F-067: paginate telemedicine sessions
    const limit  = Math.min(Math.max(parseInt(req.query.limit)  || 50, 1), 200);
    const offset = Math.max(parseInt(req.query.offset) || 0, 0);
    const { rows } = await pool.query(
      `SELECT * FROM telemedicine_sessions WHERE doctor_id = $1 ORDER BY scheduled_at DESC LIMIT $2 OFFSET $3`,
      [doctorId, limit, offset]
    );
    const { rows: [{ count }] } = await pool.query(
      `SELECT COUNT(*) FROM telemedicine_sessions WHERE doctor_id = $1`,
      [doctorId]
    );
    const sessions = rows.map(({ session_url_encrypted, ...r }) => ({ ...r, session_url: decrypt(session_url_encrypted) }));
    res.json({ sessions, total: parseInt(count), limit, offset });
  } catch (err) { next(err); }
});

router.post('/telemedicine', async (req, res, next) => {
  try {
    const { error, value } = telemedicineSchema.validate(req.body, { abortEarly: false, stripUnknown: true });
    if (error) return res.status(400).json({ error: 'Validation failed', details: error.details.map(d => d.message) });

    const doctorId = await getDoctorId(req.user.id);
    if (!doctorId) return res.status(404).json({ error: 'Doctor profile not found' });

    const encryptedUrl = encrypt(value.session_url);
    const { rows: [session] } = await pool.query(
      `INSERT INTO telemedicine_sessions
         (doctor_id, patient_id, appointment_id, session_url_encrypted, status, scheduled_at, duration_minutes)
       VALUES ($1, $2, $3, $4, $5, $6, $7)
       RETURNING *`,
      [doctorId, value.patient_id, value.appointment_id || null, encryptedUrl, value.status, value.scheduled_at, value.duration_minutes]
    );
    res.status(201).json({ session: { ...session, session_url: value.session_url } });
  } catch (err) { next(err); }
});

router.put('/telemedicine/:id', async (req, res, next) => {
  try {
    const { status, scheduled_at, duration_minutes } = req.body;
    const doctorId = await getDoctorId(req.user.id);
    if (!doctorId) return res.status(404).json({ error: 'Doctor profile not found' });

    const { rows: [session] } = await pool.query(
      `UPDATE telemedicine_sessions
       SET status           = COALESCE($3, status),
           scheduled_at     = COALESCE($4::timestamptz, scheduled_at),
           duration_minutes = COALESCE($5::integer, duration_minutes)
       WHERE id = $1 AND doctor_id = $2
       RETURNING *`,
      [req.params.id, doctorId, status || null, scheduled_at || null, duration_minutes || null]
    );
    if (!session) return res.status(404).json({ error: 'Session not found' });
    res.json({ session: { ...session, session_url: decrypt(session.session_url_encrypted) } });
  } catch (err) { next(err); }
});

// ─── WAITLIST ─────────────────────────────────────────────────────────────────

const waitlistSchema = Joi.object({
  patient_id:     Joi.string().uuid().required(),
  preferred_date: Joi.date().iso().required(),
  preferred_time: Joi.string().max(10).allow(null, ''),
  notes:          Joi.string().max(2000).allow(null, ''),
});

router.get('/waitlist', async (req, res, next) => {
  try {
    const doctorId = await getDoctorId(req.user.id);
    if (!doctorId) return res.status(404).json({ error: 'Doctor profile not found' });

    const { rows } = await pool.query(
      `SELECT aw.*, (COALESCE(up.first_name,'') || ' ' || COALESCE(up.last_name,'')) AS patient_name
       FROM appointment_waitlist aw
       LEFT JOIN user_profiles up ON up.user_id = aw.patient_id
       WHERE aw.doctor_id = $1 AND aw.status = 'waiting'
       ORDER BY aw.preferred_date, aw.created_at`,
      [doctorId]
    );
    res.json({ waitlist: rows });
  } catch (err) { next(err); }
});

router.post('/waitlist', async (req, res, next) => {
  try {
    const { error, value } = waitlistSchema.validate(req.body, { abortEarly: false, stripUnknown: true });
    if (error) return res.status(400).json({ error: 'Validation failed', details: error.details.map(d => d.message) });

    const doctorId = await getDoctorId(req.user.id);
    if (!doctorId) return res.status(404).json({ error: 'Doctor profile not found' });

    const { rows: [entry] } = await pool.query(
      `INSERT INTO appointment_waitlist
         (doctor_id, patient_id, preferred_date, preferred_time, notes, status)
       VALUES ($1, $2, $3, $4, $5, 'waiting')
       RETURNING *`,
      [doctorId, value.patient_id, value.preferred_date, value.preferred_time || null, value.notes || null]
    );
    res.status(201).json({ entry });
  } catch (err) { next(err); }
});

router.delete('/waitlist/:id', async (req, res, next) => {
  try {
    const doctorId = await getDoctorId(req.user.id);
    if (!doctorId) return res.status(404).json({ error: 'Doctor profile not found' });

    const { rows: [entry] } = await pool.query(
      `DELETE FROM appointment_waitlist WHERE id = $1 AND doctor_id = $2 RETURNING id`,
      [req.params.id, doctorId]
    );
    if (!entry) return res.status(404).json({ error: 'Waitlist entry not found' });
    res.json({ deleted: true });
  } catch (err) { next(err); }
});

// ─── INSURANCE CLAIMS ─────────────────────────────────────────────────────────

const insuranceClaimSchema = Joi.object({
  patient_id:       Joi.string().uuid().required(),
  appointment_id:   Joi.string().uuid().allow(null, ''),
  insurer_name:     Joi.string().min(1).max(255).required(),
  claim_reference:  Joi.string().min(1).max(255).required(),
  claim_amount:     Joi.number().positive().required(),
  submitted_at:     Joi.date().iso().allow(null, ''),
  notes:            Joi.string().max(2000).allow(null, ''),
});

router.get('/insurance-claims', async (req, res, next) => {
  try {
    const doctorId = await getDoctorId(req.user.id);
    if (!doctorId) return res.status(404).json({ error: 'Doctor profile not found' });

    // F-067: paginate insurance claims
    const limit  = Math.min(Math.max(parseInt(req.query.limit)  || 50, 1), 200);
    const offset = Math.max(parseInt(req.query.offset) || 0, 0);
    const { rows } = await pool.query(
      `SELECT ic.*, (COALESCE(up.first_name,'') || ' ' || COALESCE(up.last_name,'')) AS patient_name
       FROM insurance_claims ic
       LEFT JOIN user_profiles up ON up.user_id = ic.patient_id
       WHERE ic.doctor_id = $1
       ORDER BY ic.created_at DESC
       LIMIT $2 OFFSET $3`,
      [doctorId, limit, offset]
    );
    const { rows: [{ count }] } = await pool.query(
      `SELECT COUNT(*) FROM insurance_claims WHERE doctor_id = $1`,
      [doctorId]
    );
    const claims = rows.map(r => ({ ...r, claim_reference: decrypt(r.claim_reference_encrypted) }));
    res.json({ claims, total: parseInt(count), limit, offset });
  } catch (err) { next(err); }
});

router.post('/insurance-claims', async (req, res, next) => {
  try {
    const { error, value } = insuranceClaimSchema.validate(req.body, { abortEarly: false, stripUnknown: true });
    if (error) return res.status(400).json({ error: 'Validation failed', details: error.details.map(d => d.message) });

    const doctorId = await getDoctorId(req.user.id);
    if (!doctorId) return res.status(404).json({ error: 'Doctor profile not found' });

    const encRef = encrypt(value.claim_reference);
    const { rows: [claim] } = await pool.query(
      `INSERT INTO insurance_claims
         (doctor_id, patient_id, appointment_id, insurer_name, claim_reference_encrypted, claim_amount, submitted_at, notes, status)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, 'submitted')
       RETURNING *`,
      [doctorId, value.patient_id, value.appointment_id || null, value.insurer_name, encRef,
       value.claim_amount, value.submitted_at || null, value.notes || null]
    );
    res.status(201).json({ claim: { ...claim, claim_reference: value.claim_reference } });
  } catch (err) { next(err); }
});

router.put('/insurance-claims/:id/status', async (req, res, next) => {
  try {
    const { status } = req.body;
    const VALID = ['submitted', 'approved', 'rejected', 'paid'];
    if (!status || !VALID.includes(status)) {
      return res.status(400).json({ error: `status must be one of: ${VALID.join(', ')}` });
    }

    const doctorId = await getDoctorId(req.user.id);
    if (!doctorId) return res.status(404).json({ error: 'Doctor profile not found' });

    const { rows: [claim] } = await pool.query(
      `UPDATE insurance_claims
       SET status      = $3,
           approved_at = CASE WHEN $4 THEN NOW() ELSE approved_at END
       WHERE id = $1 AND doctor_id = $2
       RETURNING *`,
      [req.params.id, doctorId, status, status === 'approved']
    );
    if (!claim) return res.status(404).json({ error: 'Claim not found' });
    res.json({ claim: { ...claim, claim_reference: decrypt(claim.claim_reference_encrypted) } });
  } catch (err) { next(err); }
});

// ─── ANALYTICS: REVENUE ───────────────────────────────────────────────────────
// F-068: TODO — revenue aggregation logic is duplicated in billing.routes.js.
//               Extract shared logic into a utils/revenueAnalytics.js helper.

router.get('/analytics/revenue', async (req, res, next) => {
  try {
    const { from, to } = req.query;
    if (!from || !to) return res.status(400).json({ error: 'from and to date params required' });

    const [invoiceRows, apptRows] = await Promise.all([
      pool.query(
        `SELECT DATE_TRUNC('month', issue_date) AS month,
                SUM(total) AS revenue,
                COUNT(*) AS invoice_count
         FROM invoices
         WHERE provider_id = $1 AND issue_date BETWEEN $2 AND $3
         GROUP BY 1
         ORDER BY 1 DESC`,
        [req.user.id, from, to]
      ),
      pool.query(
        `SELECT DATE_TRUNC('month', a.appointment_date) AS month,
                COUNT(*) AS appointment_count
         FROM appointments a
         JOIN doctors d ON d.id = a.doctor_id
         WHERE d.user_id = $1 AND a.appointment_date BETWEEN $2 AND $3
         GROUP BY 1
         ORDER BY 1 DESC`,
        [req.user.id, from, to]
      ),
    ]);

    res.json({ revenue: invoiceRows.rows, appointments: apptRows.rows });
  } catch (err) { next(err); }
});

module.exports = router;

const router = require('express').Router();
const { pool, query } = require('../config/database');
const { hardDeleteUser } = require('../utils/deleteUser');
const { authenticate } = require('../middleware/auth');
const { validate, schemas } = require('../middleware/validation');

router.use(authenticate);

// POST /api/gdpr/consent
// Log user consent for AI data sharing, analytics, etc.
router.post('/consent', validate(schemas.gdprConsent), async (req, res, next) => {
  try {
    const { consentType, granted } = req.body;
    await query(
      `INSERT INTO user_consents (user_id, consent_type, granted, ip_address, user_agent)
       VALUES ($1, $2, $3, $4, $5)`,
      [req.user.id, consentType, granted, req.ip, req.headers['user-agent'] || null]
    );
    res.json({ message: 'Consent recorded', consentType, granted });
  } catch (err) { next(err); }
});

// GET /api/gdpr/consents
// View own consent history
router.get('/consents', async (req, res, next) => {
  try {
    const result = await query(
      'SELECT consent_type, granted, created_at FROM user_consents WHERE user_id = $1 ORDER BY created_at DESC',
      [req.user.id]
    );
    res.json(result.rows);
  } catch (err) { next(err); }
});

// GET /api/gdpr/export
// GDPR Article 20 - Data portability: export all personal data
router.get('/export', async (req, res, next) => {
  try {
    const [profile, insurance, medications, appointments, reports, notifications, consents] = await Promise.all([
      query(
        `SELECT u.email, u.role, u.preferred_language, u.created_at,
                p.first_name, p.last_name, p.phone, p.date_of_birth, p.gender,
                p.blood_type, p.city, p.country
         FROM users u LEFT JOIN user_profiles p ON p.user_id = u.id WHERE u.id = $1`,
        [req.user.id]
      ),
      query('SELECT provider, member_id, coverage_percentage FROM insurance_info WHERE user_id = $1', [req.user.id]),
      query('SELECT name, dosage, frequency, prescribing_doctor, created_at FROM medications WHERE patient_id = $1', [req.user.id]),
      query(
        `SELECT a.appointment_date, a.start_time, a.status, a.appointment_type,
                dp.first_name AS doctor_first, dp.last_name AS doctor_last
         FROM appointments a
         LEFT JOIN doctors d ON d.id = a.doctor_id
         LEFT JOIN user_profiles dp ON dp.user_id = d.user_id
         WHERE a.patient_id = $1`,
        [req.user.id]
      ),
      query(
        'SELECT title, report_date, doctor_name, symptoms, diagnosis, created_at FROM reports WHERE patient_id = $1',
        [req.user.id]
      ),
      // F-060: cap notifications to prevent unbounded export payload
      query(
        'SELECT type, title, message, is_read, created_at FROM notifications WHERE user_id = $1 ORDER BY created_at DESC LIMIT 1000',
        [req.user.id]
      ),
      query(
        'SELECT consent_type, granted, created_at FROM user_consents WHERE user_id = $1',
        [req.user.id]
      )
    ]);

    res.json({
      exported_at: new Date().toISOString(),
      notice: 'This export contains all personal data MediMe holds about you.',
      profile: profile.rows[0] || null,
      insurance: insurance.rows,
      medications: medications.rows,
      appointments: appointments.rows,
      reports: reports.rows,
      notifications: notifications.rows,
      consents: consents.rows
    });
  } catch (err) { next(err); }
});

// POST /api/gdpr/cookie-consent
// Record cookie category consent for GDPR audit trail (PECR / GDPR Art. 7)
// Table: cookie_consents (migration 017) — user_id nullable for pre-auth consent
router.post('/cookie-consent', validate(schemas.cookieConsent), async (req, res, next) => {
  try {
    const { categories_accepted } = req.body;
    await query(
      `INSERT INTO cookie_consents (user_id, categories_accepted, ip_address, user_agent)
       VALUES ($1, $2, $3, $4)`,
      [req.user.id, categories_accepted, req.ip, req.headers['user-agent'] || null]
    );
    res.json({ success: true, message: 'Cookie consent recorded' });
  } catch (err) { next(err); }
});

// DELETE /api/gdpr/delete
// GDPR Article 17 - Right to erasure: immediately and permanently delete the account.
// Appointments are preserved (patient_id SET NULL via FK). All other user data removed.
router.delete('/delete', async (req, res, next) => {
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    await hardDeleteUser(client, req.user.id);
    await client.query('COMMIT');
    res.json({ message: 'Your account and all associated personal data have been permanently deleted.' });
  } catch (err) {
    await client.query('ROLLBACK');
    next(err);
  } finally {
    client.release();
  }
});

module.exports = router;

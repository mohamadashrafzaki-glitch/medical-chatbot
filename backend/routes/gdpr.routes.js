const router = require('express').Router();
const { query } = require('../config/database');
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
      query(
        'SELECT type, title, message, is_read, created_at FROM notifications WHERE user_id = $1',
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
// Record cookie category consent for GDPR audit trail
router.post('/cookie-consent', validate(schemas.cookieConsent), async (req, res, next) => {
  try {
    await query(
      `CREATE TABLE IF NOT EXISTS cookie_consents (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        categories_accepted JSONB NOT NULL,
        ip TEXT,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      )`,
      []
    );
    await query(
      `INSERT INTO cookie_consents (user_id, categories_accepted, ip)
       VALUES ($1, $2, $3)`,
      [req.user.id, JSON.stringify(req.body.categories_accepted), req.ip]
    );
    res.json({ success: true, message: 'Cookie consent recorded' });
  } catch (err) { next(err); }
});

// DELETE /api/gdpr/delete
// GDPR Article 17 - Right to erasure: request account deletion
router.delete('/delete', async (req, res, next) => {
  try {
    // Check if there's already a pending request
    const existing = await query(
      "SELECT id FROM data_deletion_requests WHERE user_id = $1 AND status = 'pending'",
      [req.user.id]
    );
    if (existing.rows.length > 0) {
      return res.status(409).json({ error: 'A deletion request is already pending for this account' });
    }

    // Insert deletion request — schedule wipe 30 days out (GDPR Art. 17 window)
    await query(
      "INSERT INTO data_deletion_requests (user_id, requested_by_ip, scheduled_wipe_at) VALUES ($1, $2, NOW() + INTERVAL '30 days')",
      [req.user.id, req.ip]
    );

    // Immediately deactivate the account (can't log in anymore)
    await query("UPDATE users SET is_active = false, refresh_token_hash = NULL, fcm_token = NULL WHERE id = $1", [req.user.id]);

    res.json({
      message: 'Account deletion requested. Your account has been deactivated. All personal data will be permanently deleted within 30 days per GDPR Article 17.'
    });
  } catch (err) { next(err); }
});

module.exports = router;

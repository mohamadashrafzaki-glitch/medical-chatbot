const router = require('express').Router();
const crypto = require('crypto');
const logger = require('../utils/logger');
const { pool, query } = require('../config/database');
const { hardDeleteUser } = require('../utils/deleteUser');
const { encrypt, decrypt } = require('../utils/crypto');
const { encryptField, decryptField } = require('../utils/fieldEncryption');
const { authenticate, authorize } = require('../middleware/auth');
const { validate, schemas } = require('../middleware/validation');
const { hashPassword, comparePassword } = require('../utils/jwt');
const { sendMail } = require('../utils/mailer');
const { otpRateLimiter } = require('../middleware/rateLimiter');

// Brute-force guard for email-change OTP verification — mirrors the
// registration OTP pattern. After MAX_OTP_ATTEMPTS bad codes the pending
// change is invalidated and the user must request a fresh code.
const MAX_OTP_ATTEMPTS = 5;

router.use(authenticate);

// GET /api/users/profile
router.get('/profile', async (req, res, next) => {
  try {
    const base = await query(
      `SELECT u.id, u.email, u.role, u.is_email_verified, u.mfa_enabled, u.preferred_language, u.created_at,
              p.first_name, p.last_name, p.phone, p.date_of_birth, p.gender,
              p.blood_type, p.avatar_url, p.city, p.country,
              p.allergies_encrypted AS allergies, p.chronic_diseases,
              p.chronic_diseases_encrypted, p.previous_operations_encrypted, p.transplants_encrypted,
              p.marital_status,
              p.previous_operations, p.transplants, p.organ_donor,
              p.emergency_contact_name, p.emergency_contact_relationship, p.emergency_contact_phone,
              p.national_id_last4, p.id_type, p.require_join_now
       FROM users u LEFT JOIN user_profiles p ON p.user_id = u.id WHERE u.id = $1`,
      [req.user.id]
    );
    if (base.rows.length === 0) return res.status(404).json({ error: 'Profile not found' });

    const profile = base.rows[0];
    profile.allergies = decrypt(profile.allergies);

    // Dual-read clinical PII: prefer decrypted encrypted col, fall back to
    // legacy plaintext col for rows not yet backfilled. Never leak ciphertext.
    profile.chronic_diseases =
      decryptField(profile.chronic_diseases_encrypted) ?? profile.chronic_diseases;
    profile.previous_operations =
      decryptField(profile.previous_operations_encrypted) ?? profile.previous_operations;
    profile.transplants =
      decryptField(profile.transplants_encrypted) ?? profile.transplants;
    delete profile.chronic_diseases_encrypted;
    delete profile.previous_operations_encrypted;
    delete profile.transplants_encrypted;

    // Attach subscription_tier from the role-specific table
    const tierTableMap = {
      doctor: 'SELECT subscription_tier, specialization, consultation_price FROM doctors WHERE user_id = $1',
      pharmacy: 'SELECT subscription_tier FROM pharmacies WHERE user_id = $1',
      lab: 'SELECT subscription_tier FROM labs WHERE user_id = $1',
      hospital: 'SELECT subscription_tier FROM hospitals WHERE user_id = $1',
    };
    if (tierTableMap[profile.role]) {
      const ext = await query(tierTableMap[profile.role], [req.user.id]);
      if (ext.rows.length > 0) Object.assign(profile, ext.rows[0]);
    } else if (profile.role === 'staff') {
      // Staff have no role-specific entity table. Premium gating in
      // middleware/premium.js reads the subscriptions table by the staff
      // member's own user_id, so resolve subscription_tier the same way.
      const sub = await query(
        'SELECT tier FROM subscriptions WHERE user_id = $1 AND is_active = true LIMIT 1',
        [req.user.id]
      );
      profile.subscription_tier = sub.rows.length > 0 ? sub.rows[0].tier : 'free';
    }

    res.json(profile);
  } catch (err) { next(err); }
});

// PUT /api/users/profile
router.put('/profile', validate(schemas.updateProfile), async (req, res, next) => {
  try {
    const {
      firstName, lastName, phone, dateOfBirth, gender, bloodType, city, country, language,
      allergies, chronicDiseases, maritalStatus,
      previousOperations, transplants, organDonor,
      emergencyContactName, emergencyContactRelationship, emergencyContactPhone,
      nationalIdNumber, idType, requireJoinNow,
    } = req.body;

    const nationalIdEncrypted = nationalIdNumber ? encrypt(nationalIdNumber) : undefined;
    const nationalIdLast4     = nationalIdNumber ? nationalIdNumber.slice(-4) : undefined;

    // Unified null-coercion for clinical PII: an explicit '' clears BOTH the
    // plaintext and the encrypted column (no stale ciphertext the read fallback
    // could resurrect). `undefined` (field omitted) leaves both untouched via COALESCE.
    const chronicV  = chronicDiseases    !== undefined ? (chronicDiseases    || null) : null;
    const prevOpsV  = previousOperations !== undefined ? (previousOperations || null) : null;
    const transV    = transplants        !== undefined ? (transplants        || null) : null;

    await query(
      `UPDATE user_profiles SET
         first_name                     = COALESCE($1,  first_name),
         last_name                      = COALESCE($2,  last_name),
         phone                          = COALESCE($3,  phone),
         date_of_birth                  = COALESCE($4,  date_of_birth),
         gender                         = COALESCE($5,  gender),
         blood_type                     = COALESCE($6,  blood_type),
         city                           = COALESCE($7,  city),
         country                        = COALESCE($8,  country),
         allergies_encrypted            = COALESCE($9,  allergies_encrypted),
         chronic_diseases               = COALESCE($10, chronic_diseases),
         chronic_diseases_encrypted     = COALESCE($23, chronic_diseases_encrypted),
         marital_status                 = COALESCE($11, marital_status),
         previous_operations            = COALESCE($12, previous_operations),
         previous_operations_encrypted  = COALESCE($24, previous_operations_encrypted),
         transplants                    = COALESCE($13, transplants),
         transplants_encrypted          = COALESCE($25, transplants_encrypted),
         organ_donor                    = CASE WHEN $14::boolean IS NOT NULL THEN $14 ELSE organ_donor END,
         emergency_contact_name         = COALESCE($15, emergency_contact_name),
         emergency_contact_relationship = COALESCE($16, emergency_contact_relationship),
         emergency_contact_phone        = COALESCE($17, emergency_contact_phone),
         national_id_encrypted          = COALESCE($19, national_id_encrypted),
         national_id_last4              = COALESCE($20, national_id_last4),
         id_type                        = COALESCE($21, id_type),
         require_join_now               = CASE WHEN $22::boolean IS NOT NULL THEN $22 ELSE require_join_now END
       WHERE user_id = $18`,
      [
        firstName || null, lastName || null, phone || null, dateOfBirth || null, gender || null, bloodType || null, city || null, country || null,
        allergies !== undefined ? encrypt(allergies) : null,
        chronicV,
        maritalStatus || null,
        prevOpsV,
        transV,
        organDonor !== undefined ? organDonor : null,
        emergencyContactName !== undefined ? emergencyContactName || null : null,
        emergencyContactRelationship !== undefined ? emergencyContactRelationship || null : null,
        emergencyContactPhone !== undefined ? emergencyContactPhone || null : null,
        req.user.id,
        nationalIdEncrypted || null,
        nationalIdLast4 || null,
        idType || null,
        requireJoinNow !== undefined ? requireJoinNow : null,
        chronicV ? encryptField(chronicV) : null,
        prevOpsV ? encryptField(prevOpsV) : null,
        transV ? encryptField(transV) : null,
      ]
    );
    if (language) {
      await query('UPDATE users SET preferred_language = $1 WHERE id = $2', [language, req.user.id]);
    }
    res.json({ message: 'Profile updated' });
  } catch (err) { next(err); }
});

// GET /api/users/insurance
router.get('/insurance', async (req, res, next) => {
  try {
    const result = await query('SELECT * FROM insurance_info WHERE user_id = $1', [req.user.id]);
    res.json(result.rows);
  } catch (err) { next(err); }
});

// POST /api/users/insurance
router.post('/insurance', validate(schemas.insurance), async (req, res, next) => {
  try {
    const { provider, memberId, coveragePercentage } = req.body;
    const result = await query(
      `INSERT INTO insurance_info (user_id, provider, member_id, coverage_percentage) VALUES ($1,$2,$3,$4) RETURNING *`,
      [req.user.id, provider, memberId, coveragePercentage || 0]
    );
    res.status(201).json(result.rows[0]);
  } catch (err) { next(err); }
});

// PUT /api/users/insurance/:id
router.put('/insurance/:id', validate(schemas.updateInsurance), async (req, res, next) => {
  try {
    const { provider, memberId, coveragePercentage, isPrimary } = req.body;
    const result = await query(
      `UPDATE insurance_info SET
         provider            = COALESCE($1, provider),
         member_id           = COALESCE($2, member_id),
         coverage_percentage = COALESCE($3, coverage_percentage),
         is_primary          = COALESCE($4, is_primary)
       WHERE id = $5 AND user_id = $6
       RETURNING *`,
      [provider || null, memberId || null, coveragePercentage ?? null, isPrimary ?? null,
       req.params.id, req.user.id]
    );
    if (!result.rows.length) return res.status(404).json({ error: 'Insurance record not found' });
    res.json(result.rows[0]);
  } catch (err) { next(err); }
});

// GET /api/users/payment-methods
router.get('/payment-methods', async (req, res, next) => {
  try {
    const result = await query(
      'SELECT id, card_type, last_four, is_default, created_at FROM payment_methods WHERE user_id = $1',
      [req.user.id]
    );
    res.json(result.rows);
  } catch (err) { next(err); }
});

// PUT /api/users/change-password
router.put('/change-password', validate(schemas.changePassword), async (req, res, next) => {
  try {
    const { currentPassword, newPassword } = req.body;

    const result = await query('SELECT password_hash FROM users WHERE id = $1', [req.user.id]);
    if (!result.rows.length) return res.status(404).json({ error: 'User not found' });

    const valid = await comparePassword(currentPassword, result.rows[0].password_hash);
    if (!valid) return res.status(400).json({ error: 'Current password is incorrect' });

    const hash = await hashPassword(newPassword);
    await query('UPDATE users SET password_hash = $1 WHERE id = $2', [hash, req.user.id]);
    res.json({ message: 'Password updated successfully' });
  } catch (err) { next(err); }
});

// PATCH /api/users/email — request email change (self) or super-admin changes any user
// Body: { newEmail, targetUserId? }
router.patch('/email', otpRateLimiter, async (req, res, next) => {
  try {
    const { newEmail, targetUserId } = req.body;
    if (!newEmail || !newEmail.includes('@')) return res.status(400).json({ error: 'Valid newEmail required' });

    // Determine target user
    let targetId = req.user.id;
    if (targetUserId && targetUserId !== req.user.id) {
      if (!req.user.is_super_admin) {
        return res.status(403).json({ error: 'Only the super admin can update other users\' email.' });
      }
      targetId = targetUserId;
    }

    // Check uniqueness
    const conflict = await query(
      'SELECT id FROM users WHERE LOWER(email) = LOWER($1) AND id != $2',
      [newEmail.trim(), targetId]
    );
    if (conflict.rows.length > 0) return res.status(409).json({ error: 'Email already in use by another account.' });

    // Store pending email + OTP
    const code = crypto.randomInt(100000, 1000000).toString();
    const expires = new Date(Date.now() + 15 * 60 * 1000);
    await query(
      'UPDATE users SET pending_email=$1, pending_email_code=$2, pending_email_expires_at=$3, pending_email_attempts=0 WHERE id=$4',
      [newEmail.trim(), code, expires, targetId]
    );

    sendMail({
      to: newEmail.trim(),
      subject: 'MediMe — Confirm Your New Email',
      html: `<div style="font-family:Inter,Arial,sans-serif;padding:32px;max-width:520px;margin:0 auto">
        <h2 style="color:#2563eb">MediMe</h2>
        <p>Enter this code to confirm your new email address:</p>
        <div style="font-size:36px;font-weight:800;letter-spacing:8px;color:#2563eb;text-align:center;padding:24px;background:#f0f9ff;border-radius:12px">${code}</div>
        <p style="color:#94a3b8;font-size:13px">Expires in 15 minutes. If you did not request this, ignore this email.</p>
      </div>`,
      text: `Your MediMe email change code: ${code} (expires in 15 minutes)`,
    }).catch(e => logger.error({ err: e }, '[MAILER] send failed'));

    res.json({ message: 'Verification code sent to new email.', targetId });
  } catch (err) { next(err); }
});

// POST /api/users/verify-email-change — finalize email change with OTP
// Body: { code, targetUserId? }
router.post('/verify-email-change', otpRateLimiter, async (req, res, next) => {
  try {
    const { code, targetUserId } = req.body;
    if (!code) return res.status(400).json({ error: 'code required' });

    let targetId = req.user.id;
    if (targetUserId && targetUserId !== req.user.id) {
      if (!req.user.is_super_admin) {
        return res.status(403).json({ error: 'Only the super admin can verify other users\' email change.' });
      }
      targetId = targetUserId;
    }

    const result = await query(
      'SELECT pending_email, pending_email_code, pending_email_expires_at, pending_email_attempts FROM users WHERE id = $1',
      [targetId]
    );
    const u = result.rows[0];
    if (!u?.pending_email) return res.status(400).json({ error: 'No pending email change found.' });

    // Brute-force lockout — too many bad codes invalidates the pending change.
    if ((u.pending_email_attempts || 0) >= MAX_OTP_ATTEMPTS) {
      await query(
        'UPDATE users SET pending_email=NULL, pending_email_code=NULL, pending_email_expires_at=NULL, pending_email_attempts=0 WHERE id=$1',
        [targetId]
      );
      return res.status(429).json({ error: 'Too many invalid attempts. Please request a new verification code.' });
    }

    if (new Date() > new Date(u.pending_email_expires_at)) return res.status(400).json({ error: 'Code expired. Please request a new one.' });
    if (u.pending_email_code !== code) {
      await query('UPDATE users SET pending_email_attempts = pending_email_attempts + 1 WHERE id = $1', [targetId]);
      return res.status(400).json({ error: 'Invalid verification code.' });
    }

    await query(
      'UPDATE users SET email=$1, is_email_verified=true, pending_email=NULL, pending_email_code=NULL, pending_email_expires_at=NULL, pending_email_attempts=0 WHERE id=$2',
      [u.pending_email, targetId]
    );

    res.json({ message: 'Email updated successfully.', email: u.pending_email });
  } catch (err) { next(err); }
});

// DELETE /api/users/me — permanently delete the authenticated user's account.
// Appointments are preserved (patient_id SET NULL via FK). All other user data removed.
router.delete('/me', async (req, res, next) => {
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    await hardDeleteUser(client, req.user.id);
    await client.query('COMMIT');
    res.json({ message: 'Account deleted' });
  } catch (err) {
    await client.query('ROLLBACK');
    next(err);
  } finally {
    client.release();
  }
});

// PUT /api/users/fcm-token
router.put('/fcm-token', validate(schemas.fcmToken), async (req, res, next) => {
  try {
    const { fcmToken, deviceId } = req.body;
    await query('UPDATE users SET fcm_token = $1 WHERE id = $2', [fcmToken, req.user.id]);
    // Per-session token: lets the login-approval gate push to the OTHER
    // devices' sessions instead of the single last-writer users.fcm_token.
    if (typeof deviceId === 'string' && deviceId.trim()) {
      await query(
        'UPDATE user_sessions SET fcm_token = $1 WHERE user_id = $2 AND device_id = $3',
        [fcmToken, req.user.id, deviceId.trim().slice(0, 128)]
      );
    }
    res.json({ message: 'FCM token updated' });
  } catch (err) { next(err); }
});

module.exports = router;

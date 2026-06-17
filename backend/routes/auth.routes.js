const router = require('express').Router();
const crypto = require('crypto');
const logger = require('../utils/logger');
const { query, pool } = require('../config/database');
const { validate, schemas } = require('../middleware/validation');
const { authRateLimiter } = require('../middleware/rateLimiter');
const { authenticate } = require('../middleware/auth');
const { generateAccessToken, generateRefreshToken, hashPassword, comparePassword, hashToken, generateMfaToken, verifyMfaToken } = require('../utils/jwt');
const { encryptSecret, generateTotpSecret, generateQrCodeDataUrl, verifyTotp } = require('../utils/mfa');
const { sendMail } = require('../utils/mailer');
const { encryptField } = require('../utils/fieldEncryption');
const { sendPushToUser, sendPushNotification } = require('../utils/fcm');
const { emitToUser } = require('../utils/realtime');
const jwt = require('jsonwebtoken');

// Device-approval login gate: how long a pending approval stays valid.
const LOGIN_APPROVAL_TTL_MS = 2 * 60 * 1000; // 2 minutes

// Optional client-supplied device identifier. Lets a device that lost its
// tokens replace its own stale session row on re-login instead of stacking a
// new one (which would strand the old row and misfire the approval gate).
function normalizeDeviceId(value) {
  if (typeof value !== 'string') return null;
  const trimmed = value.trim();
  if (!trimmed) return null;
  return trimmed.slice(0, 128);
}

// Map the app's biologicalSex value to the user_profiles.biological_sex CHECK set
// ('male','female','intersex','undisclosed'). The app sends "other", which is NOT
// in the CHECK set, so it maps to 'undisclosed'. Anything empty/unknown → null
// (column is nullable). Never returns a value outside the CHECK set.
function normalizeBiologicalSex(value) {
  if (typeof value !== 'string') return null;
  const v = value.trim().toLowerCase();
  if (v === 'male' || v === 'female' || v === 'intersex' || v === 'undisclosed') return v;
  if (v === 'other') return 'undisclosed';
  return null;
}

// Strict ISO 8601 date guard for registration. Accepts ONLY YYYY-MM-DD that is a
// real calendar date (rejects DD/MM, 2024-13-01, 2024-02-30, etc.). Never coerces.
// Returns true for null/undefined/'' so the field stays optional.
function isValidIsoDateOrEmpty(value) {
  if (value === null || value === undefined || value === '') return true;
  if (typeof value !== 'string') return false;
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(value);
  if (!m) return false;
  const year = Number(m[1]);
  const month = Number(m[2]);
  const day = Number(m[3]);
  if (month < 1 || month > 12 || day < 1 || day > 31) return false;
  const d = new Date(Date.UTC(year, month - 1, day));
  // Round-trip check rejects impossible dates (e.g. Feb 30 → normalised to Mar).
  return d.getUTCFullYear() === year && d.getUTCMonth() === month - 1 && d.getUTCDate() === day;
}

// Per-device session row. Replaces the single users.refresh_token_hash column so
// each device keeps its own refresh token (no cross-device eviction on login).
async function createSession(userId, refreshToken, req, fcmToken, deviceId) {
  const deviceLabel = (req && req.headers && req.headers['user-agent'])
    ? String(req.headers['user-agent']).slice(0, 255)
    : null;
  if (deviceId) {
    // Same physical device re-authenticating — replace its old row so a stale
    // session never lingers for this device (no unique constraint on
    // (user_id, device_id), so delete-then-insert).
    await query(
      'DELETE FROM user_sessions WHERE user_id = $1 AND device_id = $2',
      [userId, deviceId]
    );
  }
  await query(
    `INSERT INTO user_sessions (user_id, refresh_token_hash, device_label, fcm_token, device_id, expires_at)
     VALUES ($1, $2, $3, $4, $5, now() + INTERVAL '90 days')`,
    [userId, hashToken(refreshToken), deviceLabel, fcmToken || null, deviceId || null]
  );
}

// GET /api/auth/check-email?email=...
router.get('/check-email', async (req, res, next) => {
  try {
    const { email } = req.query;
    if (!email) return res.status(400).json({ error: 'email required' });
    const trimmed = email.trim();
    const { rows } = await query(
      `SELECT 1 FROM users WHERE LOWER(TRIM(email)) = LOWER($1) AND role = 'patient'`,
      [trimmed]
    );
    res.json({ available: rows.length === 0 });
  } catch (err) { next(err); }
});

// POST /api/auth/register
router.post('/register', authRateLimiter, validate(schemas.register), async (req, res, next) => {
  try {
    const PROVIDER_ROLES = ['doctor', 'hospital', 'pharmacy', 'lab'];
    if (PROVIDER_ROLES.includes(req.body.role)) {
      return res.status(403).json({
        error: 'Provider self-registration is not available. Contact sales@medime.dev to set up your account.'
      });
    }

    const { email, password, role, firstName, lastName, phone, language,
            specialization, licenseNumber, hospitalName, pharmacyName, labName,
            availableServices,
            gender, biologicalSex, dateOfBirth, bloodType, city, country, maritalStatus,
            chronicDiseases, previousOperations, transplants, organDonor,
            nationalId, national_id_number, idType,
            emergencyContactName, emergencyContactPhone, emergencyContactRelationship,
            allergies } = req.body;

    // Boundary validation (fail-loud): reject a non-ISO dateOfBirth BEFORE any
    // insert so neither the existing-user upsert path nor the new-user path ever
    // runs against a bad value. Never silently coerce DD/MM.
    if (!isValidIsoDateOrEmpty(dateOfBirth)) {
      return res.status(400).json({ error: 'dateOfBirth must be ISO 8601 (YYYY-MM-DD)' });
    }

    // Normalize incoming biologicalSex to the CHECK set before any insert.
    const normalizedBiologicalSex = normalizeBiologicalSex(biologicalSex);

    // National ID, emergency contact and allergies — derive once, persist in both
    // the existing-user upsert and the new-user transactional insert. The raw
    // national ID is encrypted (AES-256-CBC) the same way patient-registration's
    // step2 handler does it via encryptField(); only the last 4 chars are kept in
    // plaintext for display/lookup. Allergies are likewise encrypted at rest.
    // Prefer the `nationalId` key, fall back to the legacy `national_id_number`.
    const rawNationalId = (typeof nationalId === 'string' && nationalId.trim() !== '')
      ? nationalId.trim()
      : (typeof national_id_number === 'string' && national_id_number.trim() !== ''
          ? national_id_number.trim()
          : null);
    const nationalIdEncrypted = rawNationalId ? encryptField(rawNationalId) : null;
    const nationalIdLast4 = rawNationalId ? rawNationalId.slice(-4) : null;
    const normalizedIdType = (typeof idType === 'string' && idType.trim() !== '')
      ? idType.trim()
      : null;
    const rawAllergies = (typeof allergies === 'string' && allergies.trim() !== '')
      ? allergies.trim()
      : null;
    const allergiesEncrypted = rawAllergies ? encryptField(rawAllergies) : null;
    const emergencyName = (typeof emergencyContactName === 'string' && emergencyContactName.trim() !== '')
      ? emergencyContactName.trim()
      : null;
    const emergencyPhone = (typeof emergencyContactPhone === 'string' && emergencyContactPhone.trim() !== '')
      ? emergencyContactPhone.trim()
      : null;
    const emergencyRelationship = (typeof emergencyContactRelationship === 'string' && emergencyContactRelationship.trim() !== '')
      ? emergencyContactRelationship.trim()
      : null;

    // Check if email exists (case-insensitive)
    const existing = await query(
      'SELECT id, role, is_email_verified FROM users WHERE LOWER(email) = LOWER($1)',
      [email.trim()]
    );

    if (existing.rows.length > 0) {
      const exUser = existing.rows[0];
      // Already a patient
      if (exUser.role === 'patient') {
        return res.status(409).json({ error: 'You already have a patient account. Please log in.' });
      }

      // Existing user without patient role — upsert patient profile
      await query(
        `INSERT INTO user_profiles (user_id, first_name, last_name, phone, gender, biological_sex, date_of_birth,
           blood_type, city, country, marital_status, chronic_diseases, previous_operations, transplants, organ_donor,
           national_id_encrypted, national_id_last4, id_type,
           emergency_contact_name, emergency_contact_phone, emergency_contact_relationship, allergies_encrypted,
           chronic_diseases_encrypted, previous_operations_encrypted, transplants_encrypted)
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,$18,$19,$20,$21,$22,$23,$24,$25)
         ON CONFLICT (user_id) DO UPDATE SET
           first_name = EXCLUDED.first_name, last_name = EXCLUDED.last_name,
           phone = COALESCE(EXCLUDED.phone, user_profiles.phone),
           gender = COALESCE(EXCLUDED.gender, user_profiles.gender),
           biological_sex = COALESCE(EXCLUDED.biological_sex, user_profiles.biological_sex),
           date_of_birth = COALESCE(EXCLUDED.date_of_birth, user_profiles.date_of_birth),
           blood_type = COALESCE(EXCLUDED.blood_type, user_profiles.blood_type),
           city = COALESCE(EXCLUDED.city, user_profiles.city),
           country = COALESCE(EXCLUDED.country, user_profiles.country),
           marital_status = COALESCE(EXCLUDED.marital_status, user_profiles.marital_status),
           chronic_diseases = COALESCE(EXCLUDED.chronic_diseases, user_profiles.chronic_diseases),
           previous_operations = COALESCE(EXCLUDED.previous_operations, user_profiles.previous_operations),
           transplants = COALESCE(EXCLUDED.transplants, user_profiles.transplants),
           organ_donor = COALESCE(EXCLUDED.organ_donor, user_profiles.organ_donor),
           national_id_encrypted = COALESCE(EXCLUDED.national_id_encrypted, user_profiles.national_id_encrypted),
           national_id_last4 = COALESCE(EXCLUDED.national_id_last4, user_profiles.national_id_last4),
           id_type = COALESCE(EXCLUDED.id_type, user_profiles.id_type),
           emergency_contact_name = COALESCE(EXCLUDED.emergency_contact_name, user_profiles.emergency_contact_name),
           emergency_contact_phone = COALESCE(EXCLUDED.emergency_contact_phone, user_profiles.emergency_contact_phone),
           emergency_contact_relationship = COALESCE(EXCLUDED.emergency_contact_relationship, user_profiles.emergency_contact_relationship),
           allergies_encrypted = COALESCE(EXCLUDED.allergies_encrypted, user_profiles.allergies_encrypted),
           chronic_diseases_encrypted = COALESCE(EXCLUDED.chronic_diseases_encrypted, user_profiles.chronic_diseases_encrypted),
           previous_operations_encrypted = COALESCE(EXCLUDED.previous_operations_encrypted, user_profiles.previous_operations_encrypted),
           transplants_encrypted = COALESCE(EXCLUDED.transplants_encrypted, user_profiles.transplants_encrypted)`,
        [exUser.id, firstName, lastName, phone || null, gender || null, normalizedBiologicalSex, dateOfBirth || null,
         bloodType || null, city || null, country || null, maritalStatus || null,
         chronicDiseases || null, previousOperations || null, transplants || null,
         organDonor != null ? (organDonor === true || organDonor === 'true') : null,
         nationalIdEncrypted, nationalIdLast4, normalizedIdType,
         emergencyName, emergencyPhone, emergencyRelationship, allergiesEncrypted,
         chronicDiseases ? encryptField(chronicDiseases) : null,
         previousOperations ? encryptField(previousOperations) : null,
         transplants ? encryptField(transplants) : null]
      );

      if (exUser.is_email_verified) {
        // Already verified — issue tokens with patient role for this session
        const accessToken = generateAccessToken(exUser.id, 'patient');
        const refreshToken = generateRefreshToken(exUser.id);
        const tokenHash = hashToken(refreshToken);
        const expiresAt = new Date(Date.now() + 7 * 24 * 60 * 60 * 1000);
        await query(
          'INSERT INTO refresh_tokens (user_id, token_hash, expires_at) VALUES ($1, $2, $3)',
          [exUser.id, tokenHash, expiresAt]
        );
        return res.status(200).json({
          accessToken,
          refreshToken,
          user: { id: exUser.id, email, role: 'patient' },
        });
      }

      // Not yet verified — re-send OTP
      const verificationCode = crypto.randomInt(100000, 1000000).toString();
      const verificationExpires = new Date(Date.now() + 15 * 60 * 1000);
      await query(
        'UPDATE users SET email_verification_code=$1, email_verification_expires_at=$2 WHERE id=$3',
        [verificationCode, verificationExpires, exUser.id]
      );
      sendMail({
        to: email,
        subject: 'MediMe — Verify Your Email',
        html: `<div style="font-family:Inter,Arial,sans-serif;padding:32px;max-width:520px;margin:0 auto">
          <h2 style="color:#2563eb">MediMe</h2>
          <p>Your verification code:</p>
          <div style="font-size:36px;font-weight:800;letter-spacing:8px;color:#2563eb;text-align:center;padding:24px;background:#f0f9ff;border-radius:12px">${verificationCode}</div>
          <p style="color:#94a3b8;font-size:13px">Expires in 15 minutes.</p></div>`,
        text: `Your MediMe verification code: ${verificationCode}`,
      }).catch(e => logger.error({ err: e }, '[MAILER] send failed'));
      return res.status(201).json({ requiresEmailVerification: true, email });
    }

    const passwordHash = await hashPassword(password);

    // Send email verification code
    const verificationCode = crypto.randomInt(100000, 1000000).toString();
    const verificationExpires = new Date(Date.now() + 15 * 60 * 1000); // 15 min

    // All-or-nothing: the users row and every dependent row (profile, role record,
    // subscription, verification code) commit together. If user_profiles or any
    // INSERT rejects, the whole thing rolls back so users.email is never left
    // orphaned — the patient can retry instead of hitting a permanent 409.
    const client = await pool.connect();
    let user;
    try {
      await client.query('BEGIN');

      // Create user
      const userResult = await client.query(
        `INSERT INTO users (email, password_hash, role, preferred_language)
         VALUES ($1, $2, $3, $4) RETURNING id, email, role`,
        [email, passwordHash, role, language || 'en']
      );
      user = userResult.rows[0];

      // Create profile
      await client.query(
        `INSERT INTO user_profiles
           (user_id, first_name, last_name, phone, gender, biological_sex, date_of_birth, blood_type,
            city, country, marital_status, chronic_diseases, previous_operations, transplants, organ_donor,
            national_id_encrypted, national_id_last4, id_type,
            emergency_contact_name, emergency_contact_phone, emergency_contact_relationship, allergies_encrypted,
            chronic_diseases_encrypted, previous_operations_encrypted, transplants_encrypted)
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,$18,$19,$20,$21,$22,$23,$24,$25)`,
        [user.id, firstName, lastName, phone || null,
         gender || null, normalizedBiologicalSex, dateOfBirth || null, bloodType || null,
         city || null, country || null, maritalStatus || null,
         chronicDiseases || null, previousOperations || null, transplants || null,
         organDonor === true || organDonor === 'true',
         nationalIdEncrypted, nationalIdLast4, normalizedIdType,
         emergencyName, emergencyPhone, emergencyRelationship, allergiesEncrypted,
         chronicDiseases ? encryptField(chronicDiseases) : null,
         previousOperations ? encryptField(previousOperations) : null,
         transplants ? encryptField(transplants) : null]
      );

      // Role-specific records
      if (role === 'doctor') {
        await client.query(
          `INSERT INTO doctors (user_id, specialization, license_number) VALUES ($1, $2, $3)`,
          [user.id, specialization, licenseNumber]
        );
      } else if (role === 'hospital') {
        await client.query(
          `INSERT INTO hospitals (user_id, name, license_number) VALUES ($1, $2, $3)`,
          [user.id, hospitalName, licenseNumber]
        );
      } else if (role === 'pharmacy') {
        await client.query(
          `INSERT INTO pharmacies (user_id, name, license_number) VALUES ($1, $2, $3)`,
          [user.id, pharmacyName, licenseNumber]
        );
      } else if (role === 'lab') {
        await client.query(
          `INSERT INTO labs (user_id, name, license_number, available_services) VALUES ($1, $2, $3, $4)`,
          [user.id, labName, licenseNumber, Array.isArray(availableServices) ? availableServices : []]
        );
      }

      // Create default subscription
      if (['doctor', 'hospital', 'pharmacy', 'lab'].includes(role)) {
        await client.query(
          `INSERT INTO subscriptions (user_id, tier, is_active, features) VALUES ($1, 'basic', true, $2)`,
          [user.id, JSON.stringify({ receive_requests: true })]
        );
      }

      // Persist email verification code
      await client.query(
        'UPDATE users SET email_verification_code = $1, email_verification_expires_at = $2 WHERE id = $3',
        [verificationCode, verificationExpires, user.id]
      );

      await client.query('COMMIT');
    } catch (e) {
      await client.query('ROLLBACK');
      throw e;
    } finally {
      client.release();
    }

    sendMail({
      to: email,
      subject: 'MediMe — Verify Your Email',
      html: `
        <div style="font-family:Inter,Arial,sans-serif;max-width:520px;margin:0 auto;padding:32px;background:#fff;border-radius:12px;border:1px solid #e2e8f0">
          <div style="margin-bottom:24px"><span style="font-size:24px;font-weight:800;color:#2563eb">MediMe</span></div>
          <h2 style="color:#1e293b;margin-bottom:8px;font-size:20px">Verify Your Email</h2>
          <p style="color:#475569;line-height:1.6;margin-bottom:24px">Enter this code in the app to complete your registration. It expires in <strong>15 minutes</strong>.</p>
          <div style="text-align:center;padding:24px;background:#f0f9ff;border-radius:12px;margin-bottom:24px">
            <span style="font-size:36px;font-weight:800;letter-spacing:8px;color:#2563eb">${verificationCode}</span>
          </div>
          <p style="color:#94a3b8;font-size:13px">If you didn't create a MediMe account, ignore this email.</p>
        </div>
      `,
      text: `Your MediMe verification code: ${verificationCode} (expires in 15 minutes)`,
    }).catch(e => logger.error({ err: e }, '[MAILER] verification send failed'));

    res.status(201).json({
      requiresEmailVerification: true,
      email: user.email,
      userId: user.id,
    });
  } catch (err) { next(err); }
});

// POST /api/auth/login
router.post('/login', authRateLimiter, validate(schemas.login), async (req, res, next) => {
  try {
    const { email, password } = req.body;
    const deviceId = normalizeDeviceId(req.body.deviceId);

    const result = await query(
      `SELECT u.id, u.email, u.password_hash, u.role, u.is_active, u.failed_login_attempts, u.locked_until,
              u.is_email_verified, u.mfa_enabled, u.mfa_preference, u.is_super_admin,
              p.first_name, p.last_name
       FROM users u LEFT JOIN user_profiles p ON p.user_id = u.id
       WHERE LOWER(u.email) = LOWER($1)`,
      [email.trim()]
    );

    if (result.rows.length === 0) {
      return res.status(401).json({ error: 'Invalid credentials' });
    }

    const user = result.rows[0];

    if (user.locked_until && new Date(user.locked_until) > new Date()) {
      return res.status(423).json({ error: 'Account temporarily locked. Try again later.' });
    }

    if (!user.is_active) {
      return res.status(403).json({ error: 'Account is deactivated' });
    }

    // Patients must use the mobile app — block web portal logins
    const reqOrigin = req.get('origin') || req.get('referer') || '';
    const isWebPortal = ['medime.dev', 'provider.medime.dev', 'admin.medime.dev'].some(d => reqOrigin.includes(d));
    if (user.role === 'patient' && isWebPortal) {
      return res.status(403).json({ error: 'Patient access is restricted to the MediMe mobile application.' });
    }

    const validPassword = await comparePassword(password, user.password_hash);
    if (!validPassword) {
      const attempts = (user.failed_login_attempts || 0) + 1;
      const lockUntil = attempts >= 5 ? new Date(Date.now() + 15 * 60 * 1000) : null;
      await query('UPDATE users SET failed_login_attempts = $1, locked_until = $2 WHERE id = $3',
        [attempts, lockUntil, user.id]);
      return res.status(401).json({ error: 'Invalid credentials' });
    }

    // Reset failed attempts
    await query(
      'UPDATE users SET failed_login_attempts = 0, locked_until = NULL, last_login_at = NOW() WHERE id = $1',
      [user.id]
    );

    // Block unverified users
    if (!user.is_email_verified) {
      return res.status(403).json({ error: 'email_not_verified', email: user.email });
    }

    // MFA gate
    if (user.mfa_enabled) {
      const mfaToken = generateMfaToken(user.id);
      return res.status(206).json({
        requiresMfa: true,
        mfaToken,
        mfaPreference: user.mfa_preference,
      });
    }

    const accessToken = generateAccessToken(user.id, user.role);
    const refreshToken = generateRefreshToken(user.id);
    await createSession(user.id, refreshToken, req, null, deviceId);

    const roles = [user.role];
    res.json({
      user: { id: user.id, email: user.email, role: user.role, roles, first_name: user.first_name, last_name: user.last_name, mfa_enabled: user.mfa_enabled, is_super_admin: user.is_super_admin === true },
      accessToken,
      refreshToken
    });
  } catch (err) { next(err); }
});

// POST /api/auth/send-verification  — resend code (rate-limited by authRateLimiter)
router.post('/send-verification', authRateLimiter, async (req, res, next) => {
  try {
    const { email } = req.body;
    if (!email) return res.status(400).json({ error: 'Email required' });

    const result = await query(
      'SELECT id, is_email_verified FROM users WHERE LOWER(email) = LOWER($1)',
      [email]
    );
    if (!result.rows.length) return res.json({ message: 'If the account exists, a code has been sent.' });

    const user = result.rows[0];
    if (user.is_email_verified) return res.json({ message: 'Email already verified.' });

    const code = crypto.randomInt(100000, 1000000).toString();
    const expires = new Date(Date.now() + 15 * 60 * 1000);
    await query(
      'UPDATE users SET email_verification_code = $1, email_verification_expires_at = $2 WHERE id = $3',
      [code, expires, user.id]
    );

    sendMail({
      to: email,
      subject: 'MediMe — Your Verification Code',
      html: `
        <div style="font-family:Inter,Arial,sans-serif;max-width:520px;margin:0 auto;padding:32px;background:#fff;border-radius:12px;border:1px solid #e2e8f0">
          <span style="font-size:24px;font-weight:800;color:#2563eb">MediMe</span>
          <h2 style="color:#1e293b;margin-top:16px">Your Verification Code</h2>
          <div style="text-align:center;padding:24px;background:#f0f9ff;border-radius:12px;margin:16px 0">
            <span style="font-size:36px;font-weight:800;letter-spacing:8px;color:#2563eb">${code}</span>
          </div>
          <p style="color:#94a3b8;font-size:13px">Expires in 15 minutes.</p>
        </div>
      `,
      text: `Your MediMe verification code: ${code}`,
    }).catch(e => logger.error({ err: e }, '[MAILER] resend verification failed'));

    res.json({ message: 'If the account exists, a code has been sent.' });
  } catch (err) { next(err); }
});

// POST /api/auth/verify-email
router.post('/verify-email', async (req, res, next) => {
  try {
    const { email, code } = req.body;
    if (!email || !code) return res.status(400).json({ error: 'Email and code required' });

    const result = await query(
      `SELECT id, role, is_active, email_verification_code, email_verification_expires_at, is_email_verified
       FROM users WHERE LOWER(email) = LOWER($1)`,
      [email]
    );
    if (!result.rows.length) return res.status(400).json({ error: 'Invalid code' });

    const user = result.rows[0];
    if (user.is_active === false) {
      return res.status(403).json({ error: 'Account is deactivated' });
    }
    if (user.is_email_verified) {
      // already verified — just issue tokens
    } else if (
      user.email_verification_code !== String(code) ||
      !user.email_verification_expires_at ||
      new Date(user.email_verification_expires_at) < new Date()
    ) {
      return res.status(400).json({ error: 'Invalid or expired verification code' });
    }

    await query(
      'UPDATE users SET is_email_verified = TRUE, email_verification_code = NULL, email_verification_expires_at = NULL WHERE id = $1',
      [user.id]
    );

    const accessToken = generateAccessToken(user.id, user.role);
    const refreshToken = generateRefreshToken(user.id);
    await createSession(user.id, refreshToken, req);

    const profileResult = await query('SELECT first_name, last_name FROM user_profiles WHERE user_id = $1', [user.id]);
    const profile = profileResult.rows[0] || {};

    const verRoles = [user.role];
    res.json({
      user: {
        id: user.id,
        email,
        role: user.role,
        roles: verRoles,
        first_name: profile.first_name,
        last_name: profile.last_name,
        is_email_verified: true,
      },
      accessToken,
      refreshToken,
    });
  } catch (err) { next(err); }
});

// POST /api/auth/mfa/setup — authenticated: generate TOTP secret + QR code
router.post('/mfa/setup', authenticate, async (req, res, next) => {
  try {
    const userResult = await query('SELECT mfa_enabled FROM users WHERE id = $1', [req.user.id]);
    if (userResult.rows[0]?.mfa_enabled) {
      return res.status(409).json({ error: 'MFA is already enabled. Disable it first before re-setup.' });
    }
    const secret = generateTotpSecret();
    const qrCodeDataUrl = await generateQrCodeDataUrl(secret.base32, req.user.email);
    // Store encrypted secret but don't enable yet — user must confirm first
    const encryptedSecret = encryptSecret(secret.base32);
    await query('UPDATE users SET mfa_secret_encrypted = $1 WHERE id = $2', [encryptedSecret, req.user.id]);
    res.json({ qrCodeDataUrl, manualEntryKey: secret.base32 });
  } catch (err) { next(err); }
});

// POST /api/auth/mfa/enable — authenticated: verify first TOTP code to activate MFA
router.post('/mfa/enable', authenticate, async (req, res, next) => {
  try {
    const { totpCode } = req.body;
    if (!totpCode) return res.status(400).json({ error: 'TOTP code required' });

    const result = await query('SELECT mfa_secret_encrypted FROM users WHERE id = $1', [req.user.id]);
    const { mfa_secret_encrypted } = result.rows[0];
    if (!mfa_secret_encrypted) return res.status(400).json({ error: 'Call /mfa/setup first' });

    if (!await verifyTotp(mfa_secret_encrypted, totpCode)) {
      return res.status(400).json({ error: 'Invalid TOTP code' });
    }

    await query(
      "UPDATE users SET mfa_enabled = TRUE, mfa_preference = 'totp' WHERE id = $1",
      [req.user.id]
    );
    res.json({ message: 'MFA enabled successfully' });
  } catch (err) { next(err); }
});

// POST /api/auth/mfa/verify — with mfa_token header: verify TOTP → issue full tokens
router.post('/mfa/verify', async (req, res, next) => {
  try {
    const { mfaToken, totpCode } = req.body;
    if (!mfaToken || !totpCode) return res.status(400).json({ error: 'mfaToken and totpCode required' });
    const deviceId = normalizeDeviceId(req.body.deviceId);

    let decoded;
    try {
      decoded = verifyMfaToken(mfaToken);
    } catch (e) {
      return res.status(401).json({ error: 'Invalid or expired MFA token' });
    }

    const result = await query(
      `SELECT u.id, u.email, u.role, u.mfa_secret_encrypted, u.mfa_enabled, u.is_super_admin, u.fcm_token,
              p.first_name, p.last_name
       FROM users u LEFT JOIN user_profiles p ON p.user_id = u.id
       WHERE u.id = $1`,
      [decoded.userId]
    );
    if (!result.rows.length) return res.status(401).json({ error: 'User not found' });

    const user = result.rows[0];
    if (!user.mfa_enabled || !user.mfa_secret_encrypted) {
      return res.status(400).json({ error: 'MFA not enabled for this account' });
    }

    if (!await verifyTotp(user.mfa_secret_encrypted, totpCode)) {
      return res.status(401).json({ error: 'Invalid TOTP code' });
    }

    // Device-approval second gate: if the user already has at least one LIVE
    // session, require an existing device to approve this new sign-in before
    // tokens are issued. If no live session exists, skip to avoid lockout.
    // Same-device skip: a deviceId that already owns a live session is this
    // physical device re-authenticating — never gate it behind its own row.
    let isSameDevice = false;
    if (deviceId) {
      const sameDevice = await query(
        `SELECT 1 FROM user_sessions
         WHERE user_id = $1 AND device_id = $2 AND expires_at > now()`,
        [user.id, deviceId]
      );
      isSameDevice = sameDevice.rows.length > 0;
    }
    // Only OTHER devices count as live sessions for the gate — exclude rows
    // carrying the incoming deviceId so a stale row for this same device can
    // never push an approval request back to the device that is signing in.
    // Legacy NULL-device sessions (old app builds without device identity) are
    // exempt from the gate until all clients ship device identity.
    const liveSession = isSameDevice
      ? { rows: [] }
      : await query(
          deviceId
            ? `SELECT fcm_token FROM user_sessions
               WHERE user_id = $1 AND expires_at > now()
                 AND (device_id IS DISTINCT FROM $2)
                 AND device_id IS NOT NULL
               ORDER BY last_used_at DESC NULLS LAST, created_at DESC`
            : `SELECT fcm_token FROM user_sessions
               WHERE user_id = $1 AND expires_at > now()
                 AND device_id IS NOT NULL
               ORDER BY last_used_at DESC NULLS LAST, created_at DESC`,
          deviceId ? [user.id, deviceId] : [user.id]
        );
    if (liveSession.rows.length) {
      const userAgent = req.headers['user-agent'] || null;
      const ip = req.ip || null;
      const approvalResult = await query(
        `INSERT INTO login_approvals (user_id, status, device_fingerprint, ip, user_agent, expires_at)
         VALUES ($1, 'pending', $2, $3, $4, NOW() + INTERVAL '2 minutes')
         RETURNING id, created_at`,
        [user.id, userAgent, ip, userAgent]
      );
      const approval = approvalResult.rows[0];
      const payload = {
        approvalId: approval.id,
        ip,
        userAgent,
        createdAt: approval.created_at,
      };
      // Notify the existing device(s) — fire-and-forget so a slow FCM call never
      // blocks login. Target each OTHER live session's own token; users.fcm_token
      // is a single last-writer slot and may belong to the requesting device.
      const pushPayload = { type: 'login_approval', approvalId: String(approval.id) };
      const pushTitle = 'New sign-in request';
      const pushBody = 'Approve or deny a new sign-in to your MediMe account.';
      const sessionTokens = [...new Set(liveSession.rows.map(r => r.fcm_token).filter(Boolean))];
      if (sessionTokens.length) {
        for (const t of sessionTokens) {
          sendPushNotification(t, pushTitle, pushBody, pushPayload)
            .catch(e => logger.error({ err: e }, '[LOGIN-APPROVAL] FCM send failed'));
        }
      } else {
        // No per-session tokens yet (sessions created by older builds) — legacy fallback.
        sendPushToUser(user.id, pushTitle, pushBody, pushPayload)
          .catch(e => logger.error({ err: e }, '[LOGIN-APPROVAL] FCM send failed'));
      }
      emitToUser(req.app, user.id, 'login_approval_requested', payload);
      return res.json({ requiresApproval: true, approvalId: approval.id });
    }

    const accessToken = generateAccessToken(user.id, user.role);
    const refreshToken = generateRefreshToken(user.id);
    await createSession(user.id, refreshToken, req, null, deviceId);
    await query('UPDATE users SET last_login_at = NOW() WHERE id = $1', [user.id]);

    const mfaRoles = [user.role];
    res.json({
      user: {
        id: user.id,
        email: user.email,
        role: user.role,
        roles: mfaRoles,
        first_name: user.first_name,
        last_name: user.last_name,
        is_email_verified: true,
        mfa_enabled: true,
        is_super_admin: user.is_super_admin === true,
      },
      accessToken,
      refreshToken,
    });
  } catch (err) { next(err); }
});

// POST /api/auth/login-approval/:id/approve — existing device approves a pending new sign-in
router.post('/login-approval/:id/approve', authenticate, async (req, res, next) => {
  try {
    const { id } = req.params;
    const result = await query(
      `UPDATE login_approvals
         SET status = 'approved'
       WHERE id = $1 AND user_id = $2 AND status = 'pending' AND expires_at > NOW()
       RETURNING id`,
      [id, req.user.id]
    );
    if (!result.rows.length) {
      return res.status(400).json({ error: 'Approval request is invalid, expired, or already handled.' });
    }
    res.json({ ok: true });
  } catch (err) { next(err); }
});

// POST /api/auth/login-approval/:id/deny — existing device denies a pending new sign-in
router.post('/login-approval/:id/deny', authenticate, async (req, res, next) => {
  try {
    const { id } = req.params;
    const result = await query(
      `UPDATE login_approvals
         SET status = 'denied'
       WHERE id = $1 AND user_id = $2 AND status = 'pending' AND expires_at > NOW()
       RETURNING id`,
      [id, req.user.id]
    );
    if (!result.rows.length) {
      return res.status(400).json({ error: 'Approval request is invalid, expired, or already handled.' });
    }
    res.json({ ok: true });
  } catch (err) { next(err); }
});

// GET /api/auth/login-approval/:id — UNAUTHENTICATED poll for the waiting new sign-in client.
// Identified by approval id only (the waiting client has no token yet). Single-use: tokens are
// issued exactly once, then the row is deleted so a second poll cannot re-issue.
router.get('/login-approval/:id', async (req, res, next) => {
  try {
    const { id } = req.params;
    const result = await query(
      `SELECT id, user_id, status, expires_at FROM login_approvals WHERE id = $1`,
      [id]
    );
    if (!result.rows.length) {
      return res.status(404).json({ error: 'Approval request not found' });
    }

    const approval = result.rows[0];

    // Expire stale pending rows on read.
    if (new Date(approval.expires_at) <= new Date()) {
      if (approval.status === 'pending') {
        await query(`UPDATE login_approvals SET status = 'expired' WHERE id = $1`, [id]);
      }
      return res.json({ status: 'expired' });
    }

    if (approval.status === 'pending') return res.json({ status: 'pending' });
    if (approval.status === 'denied') return res.json({ status: 'denied' });
    if (approval.status === 'expired') return res.json({ status: 'expired' });

    // status === 'approved' → issue tokens once, then consume the row (single-use).
    const userResult = await query(
      `SELECT u.id, u.email, u.role, u.is_super_admin, p.first_name, p.last_name
       FROM users u LEFT JOIN user_profiles p ON p.user_id = u.id
       WHERE u.id = $1`,
      [approval.user_id]
    );
    if (!userResult.rows.length) {
      await query('DELETE FROM login_approvals WHERE id = $1', [id]);
      return res.status(404).json({ error: 'User not found' });
    }
    const user = userResult.rows[0];

    const accessToken = generateAccessToken(user.id, user.role);
    const refreshToken = generateRefreshToken(user.id);
    await createSession(user.id, refreshToken, req);
    await query('UPDATE users SET last_login_at = NOW() WHERE id = $1', [user.id]);

    // Consume the approval so tokens are never re-issued from the same row.
    await query('DELETE FROM login_approvals WHERE id = $1', [id]);

    res.json({
      status: 'approved',
      accessToken,
      refreshToken,
      user: {
        id: user.id,
        email: user.email,
        role: user.role,
        roles: [user.role],
        first_name: user.first_name,
        last_name: user.last_name,
        is_email_verified: true,
        mfa_enabled: true,
        is_super_admin: user.is_super_admin === true,
      },
    });
  } catch (err) { next(err); }
});

// DELETE /api/auth/mfa — authenticated: disable MFA
router.delete('/mfa', authenticate, async (req, res, next) => {
  try {
    await query(
      "UPDATE users SET mfa_enabled = FALSE, mfa_secret_encrypted = NULL, mfa_preference = 'none' WHERE id = $1",
      [req.user.id]
    );
    res.json({ message: 'MFA disabled' });
  } catch (err) { next(err); }
});

// POST /api/auth/refresh
router.post('/refresh', async (req, res, next) => {
  try {
    const { refreshToken } = req.body;
    if (!refreshToken) return res.status(400).json({ error: 'Refresh token required' });
    const deviceId = normalizeDeviceId(req.body.deviceId);

    jwt.verify(refreshToken, process.env.JWT_REFRESH_SECRET);
    const tokenHash = hashToken(refreshToken);

    // Match against per-device session rows, not the legacy users column.
    let result = await query(
      `SELECT s.id AS session_id, s.user_id, u.role, u.is_active
       FROM user_sessions s JOIN users u ON u.id = s.user_id
       WHERE s.refresh_token_hash = $1 AND s.expires_at > now()`,
      [tokenHash]
    );
    if (result.rows.length === 0) {
      // Rotation grace window: if the app was force-closed after the backend
      // rotated but before it persisted the new token, the previous token is
      // honoured for 60 seconds so the device can recover instead of 401ing.
      result = await query(
        `SELECT s.id AS session_id, s.user_id, u.role, u.is_active
         FROM user_sessions s JOIN users u ON u.id = s.user_id
         WHERE s.prev_refresh_token_hash = $1
           AND s.prev_rotated_at > now() - INTERVAL '60 seconds'
           AND s.expires_at > now()`,
        [tokenHash]
      );
    }
    if (result.rows.length === 0) {
      return res.status(401).json({ error: 'Invalid refresh token' });
    }
    if (result.rows[0].is_active === false) {
      return res.status(401).json({ error: 'Account is deactivated' });
    }

    const session = result.rows[0];
    const newAccessToken = generateAccessToken(session.user_id, session.role);
    const newRefreshToken = generateRefreshToken(session.user_id);
    // Rotate this one session row only — other devices keep their tokens.
    // The presented hash becomes the graced predecessor (works for both the
    // normal path and a grace-window re-rotation: exactly one stale-but-graced
    // predecessor stays valid at a time). Backfill device_id when supplied.
    await query(
      `UPDATE user_sessions
       SET refresh_token_hash = $1,
           prev_refresh_token_hash = $2,
           prev_rotated_at = now(),
           device_id = COALESCE(device_id, $3),
           last_used_at = now(),
           expires_at = now() + INTERVAL '90 days'
       WHERE id = $4`,
      [hashToken(newRefreshToken), tokenHash, deviceId, session.session_id]
    );

    res.json({ accessToken: newAccessToken, refreshToken: newRefreshToken });
  } catch (err) {
    return res.status(401).json({ error: 'Invalid refresh token' });
  }
});

// POST /api/auth/logout
router.post('/logout', authenticate, async (req, res, next) => {
  try {
    const { refreshToken } = req.body || {};
    if (refreshToken) {
      // Single-device logout: remove only the calling session (its fcm_token
      // goes with it, so it can never strand the device-approval gate).
      await query(
        'DELETE FROM user_sessions WHERE refresh_token_hash = $1 AND user_id = $2',
        [hashToken(refreshToken), req.user.id]
      );
    } else {
      // No refresh token available — full logout: drop every session for the user.
      await query('DELETE FROM user_sessions WHERE user_id = $1', [req.user.id]);
    }
    res.json({ message: 'Logged out successfully' });
  } catch (err) { next(err); }
});

// POST /api/auth/forgot-password
router.post('/forgot-password', authRateLimiter, async (req, res, next) => {
  try {
    const { email } = req.body;
    if (!email) return res.status(400).json({ error: 'Email required' });

    // Always use the patient-facing origin; never expose admin portal in reset links
    const safePortalUrl = 'https://medime.dev';

    const userResult = await query(
      'SELECT id, email FROM users WHERE LOWER(email) = LOWER($1) AND is_active = true',
      [email]
    );

    // Always return 200 — never reveal whether email exists
    const MSG = 'If an account with that email exists, a password reset link has been sent.';
    if (!userResult.rows.length) return res.json({ message: MSG });

    const user = userResult.rows[0];
    const token = crypto.randomBytes(32).toString('hex');
    const tokenHash = crypto.createHash('sha256').update(token).digest('hex');
    const expiresAt = new Date(Date.now() + 60 * 60 * 1000); // 1 hour

    await query('DELETE FROM password_reset_tokens WHERE user_id = $1', [user.id]);
    await query(
      'INSERT INTO password_reset_tokens (user_id, token_hash, expires_at) VALUES ($1, $2, $3)',
      [user.id, tokenHash, expiresAt]
    );

    const resetLink = `${safePortalUrl}/reset-password?token=${token}`;

    // Fire-and-forget — respond immediately so the user isn't waiting on the email
    res.json({ message: MSG });

    sendMail({
      to: user.email,
      subject: 'MediMe — Password Reset Request',
      html: `
        <div style="font-family:Inter,Arial,sans-serif;max-width:520px;margin:0 auto;padding:32px;background:#fff;border-radius:12px;border:1px solid #e2e8f0">
          <div style="margin-bottom:24px"><span style="font-size:24px;font-weight:800;color:#2563eb">MediMe</span></div>
          <h2 style="color:#1e293b;margin-bottom:8px;font-size:20px">Password Reset Request</h2>
          <p style="color:#475569;line-height:1.6;margin-bottom:24px">
            We received a request to reset the password for your account (<strong>${user.email}</strong>).
            Click the button below to set a new password. This link expires in <strong>1 hour</strong>.
          </p>
          <a href="${resetLink}" style="display:inline-block;padding:14px 28px;background:#2563eb;color:#fff;text-decoration:none;border-radius:8px;font-weight:600;font-size:15px">
            Reset My Password
          </a>
          <p style="color:#94a3b8;font-size:13px;margin-top:24px;line-height:1.6">
            If you didn't request a password reset, you can safely ignore this email — your password won't change.<br><br>
            Or copy this link into your browser:<br>
            <a href="${resetLink}" style="color:#2563eb;word-break:break-all">${resetLink}</a>
          </p>
          <hr style="border:none;border-top:1px solid #e2e8f0;margin:24px 0">
          <p style="color:#94a3b8;font-size:12px">MediMe Healthcare Platform · This is an automated message, please do not reply.</p>
        </div>
      `,
      text: `MediMe Password Reset\n\nClick the link below to reset your password (expires in 1 hour):\n\n${resetLink}\n\nIf you didn't request this, ignore this email.`,
    }).catch(e => logger.error({ err: e }, '[MAILER] forgot-password send failed'));
  } catch (err) { next(err); }
});

// POST /api/auth/reset-password
router.post('/reset-password', async (req, res, next) => {
  try {
    const { token, newPassword } = req.body;
    if (!token || !newPassword) return res.status(400).json({ error: 'Token and new password are required' });
    if (newPassword.length < 8) return res.status(400).json({ error: 'Password must be at least 8 characters' });

    const tokenHash = crypto.createHash('sha256').update(token).digest('hex');
    const result = await query(
      'SELECT id, user_id FROM password_reset_tokens WHERE token_hash = $1 AND used_at IS NULL AND expires_at > NOW()',
      [tokenHash]
    );
    if (!result.rows.length) {
      return res.status(400).json({ error: 'This reset link is invalid or has expired. Please request a new one.' });
    }

    const { id: tokenId, user_id } = result.rows[0];
    const hash = await hashPassword(newPassword);

    await query(
      'UPDATE users SET password_hash = $1, failed_login_attempts = 0, locked_until = NULL WHERE id = $2',
      [hash, user_id]
    );
    await query('UPDATE password_reset_tokens SET used_at = NOW() WHERE id = $1', [tokenId]);

    res.json({ message: 'Password reset successfully. You can now log in with your new password.' });
  } catch (err) { next(err); }
});

module.exports = router;

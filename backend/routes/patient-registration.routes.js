'use strict';

/**
 * Multi-step patient self-registration
 *
 * Flow:
 *   POST /step1            → create user draft, send email OTP, return registrationToken
 *   POST /step1/verify-otp → verify OTP, unlock session for step 2
 *   POST /step2            → identity + national ID (stub verification)
 *   POST /step3            → address + emergency contact
 *   POST /step4            → clinical profile (optional)
 *   POST /step4/skip       → skip clinical step, complete registration
 *
 * Each step 2+ requires the `X-Registration-Token` header issued by step 1.
 * The session table enforces forward-only progression.
 */

const router  = require('express').Router();
const crypto  = require('crypto');
const logger  = require('../utils/logger');
const { query } = require('../config/database');
const { validate, registrationSchemas } = require('../middleware/validation');
const { otpRateLimiter, registrationRateLimiter } = require('../middleware/rateLimiter');
const { hashPassword, generateAccessToken, generateRefreshToken, hashToken } = require('../utils/jwt');
const { sendMail } = require('../utils/mailer');
const { encryptField, decryptField } = require('../utils/fieldEncryption');

// ── Constants ─────────────────────────────────────────────────────────────
const SESSION_TTL_MS   = 30 * 60 * 1000;  // 30 minutes per step
const OTP_TTL_MS       = 15 * 60 * 1000;  // 15 minutes
const MAX_OTP_ATTEMPTS = 5;

// ── Helpers ───────────────────────────────────────────────────────────────

/** Raw token → SHA-256 hex (used as the DB lookup key) */
function hashSessionToken(raw) {
  return crypto.createHash('sha256').update(raw).digest('hex');
}

/** Generate a cryptographically secure registration session token */
function generateSessionToken() {
  return crypto.randomBytes(32).toString('hex');
}

/** Generate a 6-digit numeric OTP */
function generateOtp() {
  return Math.floor(100000 + Math.random() * 900000).toString();
}

/**
 * Middleware: validate the X-Registration-Token header and load the session.
 * Attaches `req.regSession` and `req.regUser` on success.
 * @param {number} requiredStep - minimum step the session must have reached
 */
function requireRegistrationSession(requiredStep) {
  return async (req, res, next) => {
    const raw = req.headers['x-registration-token'];
    if (!raw) {
      return res.status(401).json({ error: 'Registration token required' });
    }

    const tokenHash = hashSessionToken(raw);

    const { rows } = await query(
      `SELECT s.*, u.email, u.id AS uid
       FROM patient_registration_sessions s
       JOIN users u ON u.id = s.user_id
       WHERE s.session_token_hash = $1`,
      [tokenHash]
    ).catch(() => ({ rows: [] }));

    if (!rows.length) {
      return res.status(401).json({ error: 'Invalid or expired registration session' });
    }

    const session = rows[0];

    if (new Date(session.expires_at) < new Date()) {
      return res.status(401).json({ error: 'Registration session expired. Please start again.' });
    }

    if (session.completed_at) {
      return res.status(409).json({ error: 'Registration already completed' });
    }

    // Email must be verified before proceeding past step 1
    if (requiredStep >= 2 && !session.email_verified) {
      return res.status(403).json({
        error: 'Email not verified. Complete OTP verification before continuing.',
        step: 'step1/verify-otp',
      });
    }

    // Enforce forward-only step progression
    if (session.current_step < requiredStep) {
      return res.status(403).json({
        error: `Must complete step ${session.current_step} before accessing step ${requiredStep}`,
        currentStep: session.current_step,
      });
    }

    req.regSession = session;
    req.regUserId  = session.uid;
    next();
  };
}

/** Extend session TTL on each successful step (resets the 30-minute window) */
async function extendSession(sessionId) {
  const newExpiry = new Date(Date.now() + SESSION_TTL_MS);
  await query(
    'UPDATE patient_registration_sessions SET expires_at = $1 WHERE id = $2',
    [newExpiry, sessionId]
  );
}

/** Issue final access + refresh tokens and mark session complete */
async function completeRegistration(sessionId, userId, role) {
  const accessToken  = generateAccessToken(userId, role);
  const refreshToken = generateRefreshToken(userId);

  await Promise.all([
    query('UPDATE users SET refresh_token_hash = $1 WHERE id = $2', [hashToken(refreshToken), userId]),
    query(
      'UPDATE patient_registration_sessions SET completed_at = NOW(), current_step = 5 WHERE id = $1',
      [sessionId]
    ),
    query(
      'UPDATE user_profiles SET registration_step_completed = 4 WHERE user_id = $1',
      [userId]
    ),
  ]);

  return { accessToken, refreshToken };
}

// ══════════════════════════════════════════════════════════════════════════
// STEP 1 — Core account: name, email, password
// POST /api/patient-registration/step1
// ══════════════════════════════════════════════════════════════════════════
router.post(
  '/step1',
  registrationRateLimiter,
  validate(registrationSchemas.step1),
  async (req, res, next) => {
    try {
      const { first_name, last_name, email, password } = req.body;
      const normalizedEmail = email.trim().toLowerCase();

      // Block if email already registered and verified as a patient
      const { rows: existing } = await query(
        `SELECT id, role, is_email_verified
         FROM users
         WHERE LOWER(email) = $1`,
        [normalizedEmail]
      );

      if (existing.length > 0) {
        const ex = existing[0];
        if (ex.role === 'patient' && ex.is_email_verified) {
          return res.status(409).json({
            error: 'An account with this email already exists. Please sign in.',
          });
        }
        // Unverified draft — clean it up so registration can restart cleanly
        if (ex.role === 'patient' && !ex.is_email_verified) {
          // Delete stale session + draft user so we can re-create fresh
          await query('DELETE FROM patient_registration_sessions WHERE user_id = $1', [ex.id]);
          await query('DELETE FROM users WHERE id = $1', [ex.id]);
        }
      }

      const passwordHash = await hashPassword(password);

      // Create draft user (not yet verified; is_email_verified = FALSE by default)
      const { rows: [user] } = await query(
        `INSERT INTO users (email, password_hash, role, is_email_verified, preferred_language)
         VALUES ($1, $2, 'patient', FALSE, 'en')
         RETURNING id, email, role`,
        [normalizedEmail, passwordHash]
      );

      // Create stub profile row so subsequent steps can UPDATE
      await query(
        `INSERT INTO user_profiles (user_id, first_name, last_name, registration_step_completed)
         VALUES ($1, $2, $3, 0)
         ON CONFLICT (user_id) DO UPDATE
           SET first_name = EXCLUDED.first_name,
               last_name  = EXCLUDED.last_name`,
        [user.id, first_name.trim(), last_name.trim()]
      );

      // Generate OTP
      const otp     = generateOtp();
      const otpHash = crypto.createHash('sha256').update(otp).digest('hex');
      const otpExpiry = new Date(Date.now() + OTP_TTL_MS);

      await query(
        `UPDATE users
         SET email_verification_code         = $1,
             email_verification_expires_at   = $2
         WHERE id = $3`,
        [otpHash, otpExpiry, user.id]
      );

      // Create registration session (locked until OTP verified)
      const rawToken   = generateSessionToken();
      const tokenHash  = hashSessionToken(rawToken);
      const sessionExpiry = new Date(Date.now() + SESSION_TTL_MS);

      await query(
        `INSERT INTO patient_registration_sessions
           (session_token_hash, user_id, current_step, email_verified, expires_at)
         VALUES ($1, $2, 1, FALSE, $3)`,
        [tokenHash, user.id, sessionExpiry]
      );

      // Send OTP email (fire-and-forget — don't block response)
      sendMail({
        to: normalizedEmail,
        subject: 'MediMe — Your Verification Code',
        html: `
          <div style="font-family:Inter,Arial,sans-serif;max-width:520px;margin:0 auto;padding:32px;
                      background:#fff;border-radius:12px;border:1px solid #e2e8f0">
            <div style="margin-bottom:20px">
              <span style="font-size:22px;font-weight:800;color:#0d9488">MediMe</span>
            </div>
            <h2 style="color:#111827;font-size:20px;margin-bottom:8px">Verify your email</h2>
            <p style="color:#374151;line-height:1.6;margin-bottom:24px">
              Hi ${first_name}, enter this code in the app to continue your registration.
              It expires in <strong>15 minutes</strong>.
            </p>
            <div style="text-align:center;padding:24px;background:#f0fdfa;border-radius:12px;
                        border:1.5px solid #99f6e4;margin-bottom:24px">
              <span style="font-size:38px;font-weight:800;letter-spacing:10px;color:#0d9488">
                ${otp}
              </span>
            </div>
            <p style="color:#9ca3af;font-size:13px">
              If you didn't create a MediMe account, ignore this email safely.
            </p>
          </div>
        `,
        text: `Your MediMe verification code: ${otp} (expires in 15 minutes)`,
      }).catch(e => logger.error({ err: e }, '[MAILER] step1 OTP send failed'));

      return res.status(201).json({
        registrationToken: rawToken,
        step: 1,
        nextStep: 'step1/verify-otp',
        message: 'OTP sent to your email address.',
        email: normalizedEmail,
      });
    } catch (err) { next(err); }
  }
);

// ══════════════════════════════════════════════════════════════════════════
// STEP 1 — OTP Verification
// POST /api/patient-registration/step1/verify-otp
// ══════════════════════════════════════════════════════════════════════════
router.post(
  '/step1/verify-otp',
  otpRateLimiter,   // 5 attempts / 15 min per IP
  requireRegistrationSession(1),
  validate(registrationSchemas.verifyOtp),
  async (req, res, next) => {
    try {
      const { otp } = req.body;
      const session = req.regSession;

      // Guard: max OTP attempts per session (brute-force protection)
      if (session.otp_attempts >= MAX_OTP_ATTEMPTS) {
        return res.status(429).json({
          error: 'Too many incorrect attempts. Start registration again.',
          maxAttemptsReached: true,
        });
      }

      // Load user OTP data
      const { rows: [user] } = await query(
        `SELECT email_verification_code, email_verification_expires_at
         FROM users WHERE id = $1`,
        [req.regUserId]
      );

      const submittedHash = crypto.createHash('sha256').update(String(otp)).digest('hex');
      const isExpired = !user.email_verification_expires_at ||
                        new Date(user.email_verification_expires_at) < new Date();
      const isMatch   = user.email_verification_code === submittedHash;

      if (!isMatch || isExpired) {
        // Increment attempt counter
        await query(
          'UPDATE patient_registration_sessions SET otp_attempts = otp_attempts + 1 WHERE id = $1',
          [session.id]
        );
        const remaining = MAX_OTP_ATTEMPTS - (session.otp_attempts + 1);
        return res.status(400).json({
          error: isExpired ? 'OTP has expired. Request a new one.' : 'Incorrect code.',
          attemptsRemaining: Math.max(0, remaining),
        });
      }

      // Mark email verified, clear OTP, advance session to step 2
      await Promise.all([
        query(
          `UPDATE users
           SET is_email_verified              = TRUE,
               email_verification_code        = NULL,
               email_verification_expires_at  = NULL
           WHERE id = $1`,
          [req.regUserId]
        ),
        query(
          `UPDATE patient_registration_sessions
           SET email_verified  = TRUE,
               current_step    = 2,
               otp_attempts    = 0,
               expires_at      = $1
           WHERE id = $2`,
          [new Date(Date.now() + SESSION_TTL_MS), session.id]
        ),
      ]);

      return res.json({
        verified: true,
        step: 1,
        nextStep: 'step2',
        message: 'Email verified. Continue to step 2.',
      });
    } catch (err) { next(err); }
  }
);

// ══════════════════════════════════════════════════════════════════════════
// STEP 2 — Personal identity
// POST /api/patient-registration/step2
// ══════════════════════════════════════════════════════════════════════════
router.post(
  '/step2',
  registrationRateLimiter,
  requireRegistrationSession(2),
  validate(registrationSchemas.step2),
  async (req, res, next) => {
    try {
      const {
        date_of_birth,
        biological_sex,
        phone_number,
        national_id_number,
        id_type,
      } = req.body;

      // Encrypt national ID before persistence — raw value never stored
      const nationalIdEncrypted = encryptField(national_id_number);
      const nationalIdLast4     = national_id_number.slice(-4);

      // ── Stub: external national identity / health-record verification ──
      // Replace this with a real integration (e.g. national eHealth API):
      //   const verified = await NationalIdService.verify(national_id_number, date_of_birth);
      // For now we optimistically mark as verified after format validation.
      const identityVerified   = true;
      const identityVerifiedAt = new Date();
      // ────────────────────────────────────────────────────────────────────

      await query(
        `UPDATE user_profiles
         SET date_of_birth          = $1,
             biological_sex         = $2,
             phone                  = $3,
             national_id_encrypted  = $4,
             identity_verified      = $5,
             identity_verified_at   = $6,
             national_id_last4      = $7,
             id_type                = $8,
             registration_step_completed = 2
         WHERE user_id = $9`,
        [
          date_of_birth,
          biological_sex,
          phone_number,
          nationalIdEncrypted,
          identityVerified,
          identityVerifiedAt,
          nationalIdLast4,
          id_type,
          req.regUserId,
        ]
      );

      // Also store phone on users table for login / MFA use
      await query(
        'UPDATE users SET phone = $1 WHERE id = $2',
        [phone_number, req.regUserId]
      ).catch(() => {/* phone column may not exist on all installs */});

      await query(
        `UPDATE patient_registration_sessions
         SET current_step = 3, expires_at = $1
         WHERE id = $2`,
        [new Date(Date.now() + SESSION_TTL_MS), req.regSession.id]
      );

      return res.json({
        step: 2,
        nextStep: 'step3',
        identityVerified,
        message: 'Identity information saved. Continue to step 3.',
      });
    } catch (err) { next(err); }
  }
);

// ══════════════════════════════════════════════════════════════════════════
// STEP 3 — Address + emergency contact
// POST /api/patient-registration/step3
// ══════════════════════════════════════════════════════════════════════════
router.post(
  '/step3',
  registrationRateLimiter,
  requireRegistrationSession(3),
  validate(registrationSchemas.step3),
  async (req, res, next) => {
    try {
      const {
        street_address,
        city,
        governorate_or_state,
        emergency_contact_name,
        emergency_contact_relationship,
        emergency_contact_phone,
      } = req.body;

      await query(
        `UPDATE user_profiles
         SET street_address                   = $1,
             city                             = $2,
             governorate_or_state             = $3,
             emergency_contact_name           = $4,
             emergency_contact_relationship   = $5,
             emergency_contact_phone          = $6,
             registration_step_completed      = 3
         WHERE user_id = $7`,
        [
          street_address,
          city,
          governorate_or_state,
          emergency_contact_name,
          emergency_contact_relationship,
          emergency_contact_phone,
          req.regUserId,
        ]
      );

      await query(
        `UPDATE patient_registration_sessions
         SET current_step = 4, expires_at = $1
         WHERE id = $2`,
        [new Date(Date.now() + SESSION_TTL_MS), req.regSession.id]
      );

      return res.json({
        step: 3,
        nextStep: 'step4',
        message: 'Address and emergency contact saved. Almost done!',
      });
    } catch (err) { next(err); }
  }
);

// ══════════════════════════════════════════════════════════════════════════
// STEP 4 — Clinical baseline (optional)
// POST /api/patient-registration/step4
// ══════════════════════════════════════════════════════════════════════════
router.post(
  '/step4',
  registrationRateLimiter,
  requireRegistrationSession(4),
  validate(registrationSchemas.step4),
  async (req, res, next) => {
    try {
      const {
        chronic_conditions  = [],
        known_allergies     = [],
        current_medications = [],
        blood_type,
      } = req.body;

      // Encrypt sensitive clinical arrays before storage
      const chronicEncrypted     = encryptField(JSON.stringify(chronic_conditions));
      const allergiesEncrypted   = encryptField(JSON.stringify(known_allergies));
      const medicationsEncrypted = encryptField(JSON.stringify(current_medications));

      await query(
        `UPDATE user_profiles
         SET chronic_conditions_encrypted    = $1,
             known_allergies_encrypted       = $2,
             current_medications_encrypted   = $3,
             blood_type                      = $4,
             registration_step_completed     = 4
         WHERE user_id = $5`,
        [
          chronicEncrypted,
          allergiesEncrypted,
          medicationsEncrypted,
          blood_type || null,
          req.regUserId,
        ]
      );

      const { accessToken, refreshToken } = await completeRegistration(
        req.regSession.id,
        req.regUserId,
        'patient'
      );

      const { rows: [profile] } = await query(
        'SELECT first_name, last_name FROM user_profiles WHERE user_id = $1',
        [req.regUserId]
      );

      return res.status(201).json({
        step: 4,
        complete: true,
        user: {
          id:        req.regUserId,
          email:     req.regSession.email,
          role:      'patient',
          firstName: profile.first_name,
          lastName:  profile.last_name,
        },
        accessToken,
        refreshToken,
      });
    } catch (err) { next(err); }
  }
);

// ══════════════════════════════════════════════════════════════════════════
// STEP 4 — Skip clinical profile
// POST /api/patient-registration/step4/skip
// ══════════════════════════════════════════════════════════════════════════
router.post(
  '/step4/skip',
  registrationRateLimiter,
  requireRegistrationSession(4),
  async (req, res, next) => {
    try {
      await query(
        'UPDATE user_profiles SET registration_step_completed = 4 WHERE user_id = $1',
        [req.regUserId]
      );

      const { accessToken, refreshToken } = await completeRegistration(
        req.regSession.id,
        req.regUserId,
        'patient'
      );

      const { rows: [profile] } = await query(
        'SELECT first_name, last_name FROM user_profiles WHERE user_id = $1',
        [req.regUserId]
      );

      return res.status(201).json({
        step: 4,
        complete: true,
        skippedClinical: true,
        user: {
          id:        req.regUserId,
          email:     req.regSession.email,
          role:      'patient',
          firstName: profile.first_name,
          lastName:  profile.last_name,
        },
        accessToken,
        refreshToken,
      });
    } catch (err) { next(err); }
  }
);

// ══════════════════════════════════════════════════════════════════════════
// Resend OTP (rate-limited)
// POST /api/patient-registration/step1/resend-otp
// ══════════════════════════════════════════════════════════════════════════
router.post(
  '/step1/resend-otp',
  otpRateLimiter,
  requireRegistrationSession(1),
  async (req, res, next) => {
    try {
      if (req.regSession.email_verified) {
        return res.status(400).json({ error: 'Email already verified.' });
      }

      const otp    = generateOtp();
      const otpHash = crypto.createHash('sha256').update(otp).digest('hex');

      await Promise.all([
        query(
          `UPDATE users
           SET email_verification_code       = $1,
               email_verification_expires_at = $2
           WHERE id = $3`,
          [otpHash, new Date(Date.now() + OTP_TTL_MS), req.regUserId]
        ),
        query(
          'UPDATE patient_registration_sessions SET otp_attempts = 0 WHERE id = $1',
          [req.regSession.id]
        ),
      ]);

      sendMail({
        to: req.regSession.email,
        subject: 'MediMe — New Verification Code',
        html: `
          <div style="font-family:Inter,Arial,sans-serif;max-width:520px;margin:0 auto;padding:32px;
                      background:#fff;border-radius:12px;border:1px solid #e2e8f0">
            <span style="font-size:22px;font-weight:800;color:#0d9488">MediMe</span>
            <h2 style="color:#111827;margin-top:16px">Your new verification code</h2>
            <div style="text-align:center;padding:24px;background:#f0fdfa;border-radius:12px;
                        border:1.5px solid #99f6e4;margin:16px 0">
              <span style="font-size:38px;font-weight:800;letter-spacing:10px;color:#0d9488">
                ${otp}
              </span>
            </div>
            <p style="color:#9ca3af;font-size:13px">Expires in 15 minutes.</p>
          </div>
        `,
        text: `Your new MediMe verification code: ${otp}`,
      }).catch(e => logger.error({ err: e }, '[MAILER] resend OTP failed'));

      return res.json({ message: 'New OTP sent.' });
    } catch (err) { next(err); }
  }
);

module.exports = router;

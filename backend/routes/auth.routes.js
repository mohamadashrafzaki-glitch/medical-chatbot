const router = require('express').Router();
const crypto = require('crypto');
const { query } = require('../config/database');
const { validate, schemas } = require('../middleware/validation');
const { authRateLimiter } = require('../middleware/rateLimiter');
const { authenticate } = require('../middleware/auth');
const { generateAccessToken, generateRefreshToken, hashPassword, comparePassword, hashToken } = require('../utils/jwt');
const { sendMail } = require('../utils/mailer');
const jwt = require('jsonwebtoken');

// POST /api/auth/register
router.post('/register', authRateLimiter, validate(schemas.register), async (req, res, next) => {
  try {
    const { email, password, role, firstName, lastName, phone, language,
            specialization, licenseNumber, hospitalName, pharmacyName, labName,
            availableServices,
            gender, dateOfBirth, bloodType, city, country, maritalStatus,
            chronicDiseases, previousOperations, transplants, organDonor } = req.body;

    // Check if email exists
    const existing = await query('SELECT id FROM users WHERE email = $1', [email]);
    if (existing.rows.length > 0) {
      return res.status(409).json({ error: 'Email already registered' });
    }

    const passwordHash = await hashPassword(password);

    // Create user
    const userResult = await query(
      `INSERT INTO users (email, password_hash, role, preferred_language)
       VALUES ($1, $2, $3, $4) RETURNING id, email, role`,
      [email, passwordHash, role, language || 'en']
    );
    const user = userResult.rows[0];

    // Create profile
    await query(
      `INSERT INTO user_profiles
         (user_id, first_name, last_name, phone, gender, date_of_birth, blood_type,
          city, country, marital_status, chronic_diseases, previous_operations, transplants, organ_donor)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14)`,
      [user.id, firstName, lastName, phone || null,
       gender || null, dateOfBirth || null, bloodType || null,
       city || null, country || null, maritalStatus || null,
       chronicDiseases || null, previousOperations || null, transplants || null,
       organDonor === true || organDonor === 'true']
    );

    // Role-specific records
    if (role === 'doctor') {
      await query(
        `INSERT INTO doctors (user_id, specialization, license_number) VALUES ($1, $2, $3)`,
        [user.id, specialization, licenseNumber]
      );
    } else if (role === 'hospital') {
      await query(
        `INSERT INTO hospitals (user_id, name, license_number) VALUES ($1, $2, $3)`,
        [user.id, hospitalName, licenseNumber]
      );
    } else if (role === 'pharmacy') {
      await query(
        `INSERT INTO pharmacies (user_id, name, license_number) VALUES ($1, $2, $3)`,
        [user.id, pharmacyName, licenseNumber]
      );
    } else if (role === 'lab') {
      await query(
        `INSERT INTO labs (user_id, name, license_number, available_services) VALUES ($1, $2, $3, $4)`,
        [user.id, labName, licenseNumber, Array.isArray(availableServices) ? availableServices : []]
      );
    }

    // Create default subscription
    if (['doctor', 'hospital', 'pharmacy', 'lab'].includes(role)) {
      await query(
        `INSERT INTO subscriptions (user_id, tier, is_active, features) VALUES ($1, 'basic', true, $2)`,
        [user.id, JSON.stringify({ receive_requests: true })]
      );
    }

    // Generate tokens
    const accessToken = generateAccessToken(user.id, user.role);
    const refreshToken = generateRefreshToken(user.id);
    await query('UPDATE users SET refresh_token_hash = $1 WHERE id = $2', [hashToken(refreshToken), user.id]);

    res.status(201).json({
      user: { id: user.id, email: user.email, role: user.role, firstName, lastName },
      accessToken,
      refreshToken
    });
  } catch (err) { next(err); }
});

// POST /api/auth/login
router.post('/login', authRateLimiter, validate(schemas.login), async (req, res, next) => {
  try {
    const { email, password } = req.body;

    const result = await query(
      `SELECT u.id, u.email, u.password_hash, u.role, u.is_active, u.failed_login_attempts, u.locked_until,
              p.first_name, p.last_name
       FROM users u LEFT JOIN user_profiles p ON p.user_id = u.id
       WHERE u.email = $1`,
      [email]
    );

    if (result.rows.length === 0) {
      return res.status(401).json({ error: 'Invalid credentials' });
    }

    const user = result.rows[0];

    // Check lock
    if (user.locked_until && new Date(user.locked_until) > new Date()) {
      return res.status(423).json({ error: 'Account temporarily locked. Try again later.' });
    }

    if (!user.is_active) {
      return res.status(403).json({ error: 'Account is deactivated' });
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

    const accessToken = generateAccessToken(user.id, user.role);
    const refreshToken = generateRefreshToken(user.id);
    await query('UPDATE users SET refresh_token_hash = $1 WHERE id = $2', [hashToken(refreshToken), user.id]);

    res.json({
      user: { id: user.id, email: user.email, role: user.role, firstName: user.first_name, lastName: user.last_name },
      accessToken,
      refreshToken
    });
  } catch (err) { next(err); }
});

// POST /api/auth/refresh
router.post('/refresh', async (req, res, next) => {
  try {
    const { refreshToken } = req.body;
    if (!refreshToken) return res.status(400).json({ error: 'Refresh token required' });

    const decoded = jwt.verify(refreshToken, process.env.JWT_REFRESH_SECRET);
    const tokenHash = hashToken(refreshToken);

    const result = await query('SELECT id, role, refresh_token_hash FROM users WHERE id = $1', [decoded.userId]);
    if (result.rows.length === 0 || result.rows[0].refresh_token_hash !== tokenHash) {
      return res.status(401).json({ error: 'Invalid refresh token' });
    }

    const user = result.rows[0];
    const newAccessToken = generateAccessToken(user.id, user.role);
    const newRefreshToken = generateRefreshToken(user.id);
    await query('UPDATE users SET refresh_token_hash = $1 WHERE id = $2', [hashToken(newRefreshToken), user.id]);

    res.json({ accessToken: newAccessToken, refreshToken: newRefreshToken });
  } catch (err) {
    return res.status(401).json({ error: 'Invalid refresh token' });
  }
});

// POST /api/auth/logout
router.post('/logout', authenticate, async (req, res, next) => {
  try {
    await query('UPDATE users SET refresh_token_hash = NULL WHERE id = $1', [req.user.id]);
    res.json({ message: 'Logged out successfully' });
  } catch (err) { next(err); }
});

// POST /api/auth/forgot-password
router.post('/forgot-password', authRateLimiter, async (req, res, next) => {
  try {
    const { email, portalUrl } = req.body;
    if (!email) return res.status(400).json({ error: 'Email required' });

    // Validate portalUrl against CORS whitelist to prevent open redirect
    const allowedOrigins = (process.env.CORS_ORIGIN || 'https://medime.dev,https://admin.medime.dev')
      .split(',').map(s => s.trim());
    const safePortalUrl = allowedOrigins.includes(portalUrl) ? portalUrl : allowedOrigins[0];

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

    const resetLink = `${safePortalUrl}/reset-password.html?token=${token}`;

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
    }).catch(e => console.error('[MAILER] forgot-password send failed:', e.message));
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

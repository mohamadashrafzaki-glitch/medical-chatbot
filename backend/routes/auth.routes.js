const router = require('express').Router();
const { query } = require('../config/database');
const { validate, schemas } = require('../middleware/validation');
const { authRateLimiter } = require('../middleware/rateLimiter');
const { authenticate } = require('../middleware/auth');
const { generateAccessToken, generateRefreshToken, hashPassword, comparePassword, hashToken } = require('../utils/jwt');
const jwt = require('jsonwebtoken');

// POST /api/auth/register
router.post('/register', authRateLimiter, validate(schemas.register), async (req, res, next) => {
  try {
    const { email, password, role, firstName, lastName, phone, language,
            specialization, licenseNumber, hospitalName, pharmacyName } = req.body;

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
      `INSERT INTO user_profiles (user_id, first_name, last_name, phone)
       VALUES ($1, $2, $3, $4)`,
      [user.id, firstName, lastName, phone || null]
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
    }

    // Create default subscription
    if (['doctor', 'hospital', 'pharmacy'].includes(role)) {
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

module.exports = router;

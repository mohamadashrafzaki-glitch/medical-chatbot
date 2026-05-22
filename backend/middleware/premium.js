const { pool } = require('../config/database');

async function requirePremium(req, res, next) {
  try {
    const { rows } = await pool.query(
      `SELECT tier FROM subscriptions WHERE user_id = $1 AND is_active = true LIMIT 1`,
      [req.user.id]
    );
    if (!rows[0] || rows[0].tier !== 'premium') {
      return res.status(403).json({ error: 'Pro subscription required', code: 'PREMIUM_REQUIRED' });
    }
    next();
  } catch (err) {
    next(err);
  }
}

module.exports = { requirePremium };

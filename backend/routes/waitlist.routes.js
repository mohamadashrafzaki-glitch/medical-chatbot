const router = require('express').Router();
const crypto = require('crypto');
const rateLimit = require('express-rate-limit');
const { query } = require('../config/database');
const { authenticate, authorize } = require('../middleware/auth');

const waitlistLimiter = rateLimit({
  windowMs: 60 * 60 * 1000, // 1 hour
  max: 5,
  keyGenerator: (req) => req.ip,
  message: { error: 'Too many signup attempts. Try again later.' },
  standardHeaders: true,
  legacyHeaders: false,
});

// POST /api/waitlist
router.post('/', waitlistLimiter, async (req, res, next) => {
  try {
    const email = (req.body.email || '').trim().toLowerCase();
    if (!email || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
      return res.status(400).json({ error: 'Valid email required.' });
    }
    if (email.length > 254) {
      return res.status(400).json({ error: 'Email too long.' });
    }

    const ipHash = crypto
      .createHash('sha256')
      .update(req.ip + (process.env.AES_ENCRYPTION_KEY || ''))
      .digest('hex');

    const result = await query(
      `INSERT INTO waitlist (email, ip_hash)
       VALUES ($1, $2)
       ON CONFLICT (LOWER(TRIM(email))) DO NOTHING`,
      [email, ipHash]
    );

    if (result.rowCount === 0) {
      return res.status(409).json({ error: 'Already on the list.' });
    }
    res.json({ ok: true });
  } catch (err) { next(err); }
});

// GET /api/waitlist — super-admin only export
router.get('/', authenticate, authorize('admin'), async (req, res, next) => {
  try {
    if (req.user.is_super_admin !== true) {
      return res.status(403).json({ error: 'Super admin access required.' });
    }
    const limit = Math.min(Math.max(parseInt(req.query.limit, 10) || 100, 1), 500);
    const offset = Math.max(parseInt(req.query.offset, 10) || 0, 0);
    const { rows } = await query(
      `SELECT email, subscribed_at, notified FROM waitlist ORDER BY subscribed_at DESC LIMIT $1 OFFSET $2`,
      [limit, offset]
    );
    res.json({ count: rows.length, entries: rows });
  } catch (err) { next(err); }
});

module.exports = router;

const router = require('express').Router();
const { query } = require('../config/database');
const { authenticate } = require('../middleware/auth');
const { validate, schemas } = require('../middleware/validation');
const { auditLog } = require('../middleware/audit');

router.use(authenticate);

// GET /api/users/profile
router.get('/profile', auditLog('view', 'profile'), async (req, res, next) => {
  try {
    const result = await query(
      `SELECT u.id, u.email, u.role, u.preferred_language, u.created_at,
              p.first_name, p.last_name, p.phone, p.date_of_birth, p.gender,
              p.blood_type, p.avatar_url, p.city, p.country
       FROM users u LEFT JOIN user_profiles p ON p.user_id = u.id WHERE u.id = $1`,
      [req.user.id]
    );
    if (result.rows.length === 0) return res.status(404).json({ error: 'Profile not found' });
    res.json(result.rows[0]);
  } catch (err) { next(err); }
});

// PUT /api/users/profile
router.put('/profile', validate(schemas.updateProfile), async (req, res, next) => {
  try {
    const { firstName, lastName, phone, dateOfBirth, gender, bloodType, city, country, language } = req.body;
    await query(
      `UPDATE user_profiles SET first_name = COALESCE($1, first_name), last_name = COALESCE($2, last_name),
       phone = COALESCE($3, phone), date_of_birth = COALESCE($4, date_of_birth), gender = COALESCE($5, gender),
       blood_type = COALESCE($6, blood_type), city = COALESCE($7, city), country = COALESCE($8, country)
       WHERE user_id = $9`,
      [firstName, lastName, phone, dateOfBirth, gender, bloodType, city, country, req.user.id]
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
router.post('/insurance', async (req, res, next) => {
  try {
    const { provider, memberId, coveragePercentage } = req.body;
    const result = await query(
      `INSERT INTO insurance_info (user_id, provider, member_id, coverage_percentage) VALUES ($1,$2,$3,$4) RETURNING *`,
      [req.user.id, provider, memberId, coveragePercentage || 0]
    );
    res.status(201).json(result.rows[0]);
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

// PUT /api/users/fcm-token
router.put('/fcm-token', async (req, res, next) => {
  try {
    const { fcmToken } = req.body;
    await query('UPDATE users SET fcm_token = $1 WHERE id = $2', [fcmToken, req.user.id]);
    res.json({ message: 'FCM token updated' });
  } catch (err) { next(err); }
});

module.exports = router;

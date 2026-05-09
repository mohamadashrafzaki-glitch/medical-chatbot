const router = require('express').Router();
const { query } = require('../config/database');
const { authenticate } = require('../middleware/auth');
const { validate, schemas } = require('../middleware/validation');
const { auditLog } = require('../middleware/audit');
const { hashPassword, comparePassword } = require('../utils/jwt');

router.use(authenticate);

// GET /api/users/profile
router.get('/profile', auditLog('view', 'profile'), async (req, res, next) => {
  try {
    const base = await query(
      `SELECT u.id, u.email, u.role, u.preferred_language, u.created_at,
              p.first_name, p.last_name, p.phone, p.date_of_birth, p.gender,
              p.blood_type, p.avatar_url, p.city, p.country,
              p.allergies_encrypted AS allergies, p.chronic_diseases
       FROM users u LEFT JOIN user_profiles p ON p.user_id = u.id WHERE u.id = $1`,
      [req.user.id]
    );
    if (base.rows.length === 0) return res.status(404).json({ error: 'Profile not found' });

    const profile = base.rows[0];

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
    }

    res.json(profile);
  } catch (err) { next(err); }
});

// PUT /api/users/profile
router.put('/profile', validate(schemas.updateProfile), async (req, res, next) => {
  try {
    const { firstName, lastName, phone, dateOfBirth, gender, bloodType, city, country, language, allergies, chronicDiseases } = req.body;
    await query(
      `UPDATE user_profiles SET
         first_name          = COALESCE($1,  first_name),
         last_name           = COALESCE($2,  last_name),
         phone               = COALESCE($3,  phone),
         date_of_birth       = COALESCE($4,  date_of_birth),
         gender              = COALESCE($5,  gender),
         blood_type          = COALESCE($6,  blood_type),
         city                = COALESCE($7,  city),
         country             = COALESCE($8,  country),
         allergies_encrypted = COALESCE($9,  allergies_encrypted),
         chronic_diseases    = COALESCE($10, chronic_diseases)
       WHERE user_id = $11`,
      [firstName, lastName, phone, dateOfBirth || null, gender, bloodType, city, country,
       allergies, chronicDiseases, req.user.id]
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

// PUT /api/users/change-password
router.put('/change-password', async (req, res, next) => {
  try {
    const { currentPassword, newPassword } = req.body;
    if (!currentPassword || !newPassword) return res.status(400).json({ error: 'Both currentPassword and newPassword are required' });
    if (newPassword.length < 8) return res.status(400).json({ error: 'New password must be at least 8 characters' });

    const result = await query('SELECT password_hash FROM users WHERE id = $1', [req.user.id]);
    if (!result.rows.length) return res.status(404).json({ error: 'User not found' });

    const valid = await comparePassword(currentPassword, result.rows[0].password_hash);
    if (!valid) return res.status(400).json({ error: 'Current password is incorrect' });

    const hash = await hashPassword(newPassword);
    await query('UPDATE users SET password_hash = $1 WHERE id = $2', [hash, req.user.id]);
    res.json({ message: 'Password updated successfully' });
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

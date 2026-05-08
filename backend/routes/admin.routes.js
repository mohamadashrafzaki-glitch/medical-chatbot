const router = require('express').Router();
const { query } = require('../config/database');
const { authenticate, authorize } = require('../middleware/auth');

router.use(authenticate);
router.use(authorize('admin'));

// GET /api/admin/users - List all users with pagination
router.get('/users', async (req, res, next) => {
  try {
    const { role, page = 1, limit = 20, search } = req.query;
    const offset = (page - 1) * limit;
    let sql = `SELECT u.id, u.email, u.role, u.is_active, u.created_at, p.first_name, p.last_name
               FROM users u LEFT JOIN user_profiles p ON p.user_id = u.id WHERE 1=1`;
    const params = [];
    let idx = 1;
    if (role) { sql += ` AND u.role = $${idx++}`; params.push(role); }
    if (search) { sql += ` AND (LOWER(u.email) LIKE $${idx} OR LOWER(p.first_name || ' ' || p.last_name) LIKE $${idx++})`; params.push(`%${search.toLowerCase()}%`); }
    sql += ` ORDER BY u.created_at DESC LIMIT $${idx++} OFFSET $${idx++}`;
    params.push(parseInt(limit), parseInt(offset));
    const result = await query(sql, params);
    const count = await query('SELECT COUNT(*) FROM users');
    res.json({ users: result.rows, total: parseInt(count.rows[0].count), page: parseInt(page), limit: parseInt(limit) });
  } catch (err) { next(err); }
});

// PUT /api/admin/users/:id/toggle-active
router.put('/users/:id/toggle-active', async (req, res, next) => {
  try {
    await query('UPDATE users SET is_active = NOT is_active WHERE id = $1', [req.params.id]);
    res.json({ message: 'User status toggled' });
  } catch (err) { next(err); }
});

// PUT /api/admin/verify-license/:id
router.put('/verify-license/:id', async (req, res, next) => {
  try {
    const { status, entityType } = req.body; // entityType: doctor, hospital, pharmacy
    const table = entityType === 'doctor' ? 'doctors' : entityType === 'hospital' ? 'hospitals' : 'pharmacies';
    await query(`UPDATE ${table} SET license_verified = $1 WHERE id = $2`, [status, req.params.id]);
    res.json({ message: `License ${status}` });
  } catch (err) { next(err); }
});

// GET /api/admin/subscriptions
router.get('/subscriptions', async (req, res, next) => {
  try {
    const result = await query(
      `SELECT s.*, u.email, p.first_name, p.last_name, u.role
       FROM subscriptions s JOIN users u ON u.id = s.user_id
       LEFT JOIN user_profiles p ON p.user_id = u.id ORDER BY s.created_at DESC`
    );
    res.json(result.rows);
  } catch (err) { next(err); }
});

// PUT /api/admin/subscriptions/:id
router.put('/subscriptions/:id', async (req, res, next) => {
  try {
    const { tier, features, monthlyPrice } = req.body;
    await query(
      'UPDATE subscriptions SET tier = $1, features = $2, monthly_price = $3 WHERE id = $4',
      [tier, JSON.stringify(features), monthlyPrice, req.params.id]
    );
    res.json({ message: 'Subscription updated' });
  } catch (err) { next(err); }
});

// GET /api/admin/analytics
router.get('/analytics', async (req, res, next) => {
  try {
    const users = await query('SELECT role, COUNT(*) as count FROM users GROUP BY role');
    const appointments = await query('SELECT status, COUNT(*) as count FROM appointments GROUP BY status');
    const orders = await query('SELECT status, COUNT(*) as count FROM refill_orders GROUP BY status');
    const revenue = await query('SELECT COALESCE(SUM(total_due), 0) as total FROM appointments WHERE status = $1', ['completed']);
    res.json({
      users: users.rows,
      appointments: appointments.rows,
      orders: orders.rows,
      totalRevenue: revenue.rows[0].total
    });
  } catch (err) { next(err); }
});

// GET /api/admin/audit-logs
router.get('/audit-logs', async (req, res, next) => {
  try {
    const { page = 1, limit = 50 } = req.query;
    const offset = (page - 1) * limit;
    const result = await query(
      `SELECT al.*, u.email FROM audit_logs al LEFT JOIN users u ON u.id = al.user_id
       ORDER BY al.created_at DESC LIMIT $1 OFFSET $2`,
      [parseInt(limit), parseInt(offset)]
    );
    res.json(result.rows);
  } catch (err) { next(err); }
});

module.exports = router;

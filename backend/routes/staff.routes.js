const router = require('express').Router();
const crypto = require('crypto');
const { pool, query } = require('../config/database');
const { hardDeleteUser } = require('../utils/deleteUser');
const { authenticate, authorize } = require('../middleware/auth');
const { validate, schemas } = require('../middleware/validation');
const { hashPassword } = require('../utils/jwt');
const { sendMail } = require('../utils/mailer');

router.use(authenticate);

const PROVIDER_ROLES = ['doctor', 'pharmacy', 'hospital', 'lab'];

// ─── STAFF-FACING ROUTES ─────────────────────────────────────────────────────

// GET /api/staff/me — staff member gets their entity + permissions
router.get('/me', authorize('staff'), async (req, res, next) => {
  try {
    const result = await query(
      `SELECT es.id, es.entity_user_id, es.role_name, es.permissions, es.is_active,
              u.role AS entity_role, u.email AS entity_email,
              COALESCE(
                CASE u.role
                  WHEN 'doctor'   THEN p.first_name || ' ' || p.last_name
                  WHEN 'hospital' THEN h.name
                  WHEN 'pharmacy' THEN ph.name
                  WHEN 'lab'      THEN l.name
                END,
                p.first_name || ' ' || p.last_name
              ) AS entity_name,
              sp.first_name, sp.last_name, sp.phone
       FROM entity_staff es
       JOIN users u ON u.id = es.entity_user_id
       LEFT JOIN user_profiles p  ON p.user_id  = es.entity_user_id
       LEFT JOIN user_profiles sp ON sp.user_id = es.staff_user_id
       LEFT JOIN hospitals  h  ON h.user_id  = es.entity_user_id
       LEFT JOIN pharmacies ph ON ph.user_id = es.entity_user_id
       LEFT JOIN labs       l  ON l.user_id  = es.entity_user_id
       WHERE es.staff_user_id = $1 AND es.is_active = true
       LIMIT 1`,
      [req.user.id]
    );
    if (!result.rows.length) return res.status(404).json({ error: 'Staff record not found' });
    const row = result.rows[0];
    const permissions = Array.isArray(row.permissions) ? row.permissions : JSON.parse(row.permissions || '[]');
    res.json({
      staffId: row.id,
      name: [row.first_name, row.last_name].filter(Boolean).join(' ') || req.user.email,
      roleTitle: row.role_name,
      permissions,
      entity: { userId: row.entity_user_id, type: row.entity_role, name: row.entity_name || row.entity_email, email: row.entity_email }
    });
  } catch (err) { next(err); }
});

// PUT /api/staff/me/password — staff changes their own password
router.put('/me/password', authorize('staff'), validate(schemas.staffPassword), async (req, res, next) => {
  try {
    const { newPassword } = req.body;
    const hash = await hashPassword(newPassword);
    await query('UPDATE users SET password_hash = $1 WHERE id = $2', [hash, req.user.id]);
    res.json({ message: 'Password updated' });
  } catch (err) { next(err); }
});

// ─── PROVIDER-FACING TEAM MANAGEMENT ROUTES ──────────────────────────────────

// GET /api/staff/team — provider gets their own staff list
router.get('/team', authorize(...PROVIDER_ROLES), async (req, res, next) => {
  try {
    const result = await query(
      `SELECT es.*, su.email AS user_email, su.is_active AS account_active
       FROM entity_staff es
       LEFT JOIN users su ON su.id = es.staff_user_id
       WHERE es.entity_user_id = $1
       ORDER BY es.created_at DESC`,
      [req.user.id]
    );
    res.json(result.rows);
  } catch (err) { next(err); }
});

// POST /api/staff/team — provider adds a new staff member (creates user account)
router.post('/team', authorize(...PROVIDER_ROLES), validate(schemas.staffCreate), async (req, res, next) => {
  try {
    const { staffName, staffEmail, roleName, permissions, notes } = req.body;
    if (!staffName || !roleName) return res.status(400).json({ error: 'staffName and roleName required' });
    if (!staffEmail) return res.status(400).json({ error: 'Email is required to create a staff account' });

    const emailCheck = await query('SELECT id FROM users WHERE email = $1', [staffEmail]);
    if (emailCheck.rows.length > 0) return res.status(409).json({ error: 'Email already registered' });

    const tempPassword = crypto.randomBytes(10).toString('base64url').slice(0, 12);
    const passwordHash = await hashPassword(tempPassword);

    const userResult = await query(
      `INSERT INTO users (email, password_hash, role) VALUES ($1, $2, 'staff') RETURNING id`,
      [staffEmail, passwordHash]
    );
    const staffUserId = userResult.rows[0].id;

    const parts = staffName.trim().split(/\s+/);
    await query(
      `INSERT INTO user_profiles (user_id, first_name, last_name) VALUES ($1, $2, $3)`,
      [staffUserId, parts[0], parts.slice(1).join(' ') || '']
    );

    const result = await query(
      `INSERT INTO entity_staff (entity_user_id, staff_user_id, staff_name, staff_email, role_name, permissions, notes, created_by)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8) RETURNING *`,
      [req.user.id, staffUserId, staffName, staffEmail, roleName, JSON.stringify(permissions || []), notes || null, req.user.id]
    );

    await sendMail({
      to: staffEmail,
      subject: 'Your MediMe Staff Account',
      html: `<p>You have been added as a staff member on MediMe.</p>
             <p><strong>Login:</strong> ${staffEmail}</p>
             <p><strong>Temporary Password:</strong> ${tempPassword}</p>
             <p>Please log in at <a href="https://provider.medime.dev/staff/dashboard">provider.medime.dev</a> and change your password immediately.</p>`,
      text: `You have been added as a staff member on MediMe.\nLogin: ${staffEmail}\nTemporary Password: ${tempPassword}\nPlease log in and change your password immediately.`
    }).catch(() => {}); // non-blocking

    res.status(201).json(result.rows[0]);
  } catch (err) { next(err); }
});

// PUT /api/staff/team/:staffId — provider updates a staff member
router.put('/team/:staffId', authorize(...PROVIDER_ROLES), validate(schemas.staffUpdate), async (req, res, next) => {
  try {
    const { staffName, roleName, permissions, notes, isActive } = req.body;
    const check = await query('SELECT id FROM entity_staff WHERE id = $1 AND entity_user_id = $2', [req.params.staffId, req.user.id]);
    if (!check.rows.length) return res.status(404).json({ error: 'Staff member not found' });

    await query(
      `UPDATE entity_staff SET staff_name=$1, role_name=$2, permissions=$3, notes=$4, is_active=$5, updated_at=NOW() WHERE id=$6`,
      [staffName, roleName, JSON.stringify(permissions || []), notes || null, isActive !== false, req.params.staffId]
    );
    res.json({ message: 'Staff updated' });
  } catch (err) { next(err); }
});

// DELETE /api/staff/team/:staffId — provider removes a staff member
router.delete('/team/:staffId', authorize(...PROVIDER_ROLES), async (req, res, next) => {
  const client = await pool.connect();
  try {
    const check = await client.query(
      'SELECT id, staff_user_id FROM entity_staff WHERE id = $1 AND entity_user_id = $2',
      [req.params.staffId, req.user.id]
    );
    if (!check.rows.length) return res.status(404).json({ error: 'Staff member not found' });

    await client.query('BEGIN');
    // entity_staff row first (staff_user_id becomes NULL via ON DELETE SET NULL when user deleted)
    await client.query('DELETE FROM entity_staff WHERE id = $1', [req.params.staffId]);
    if (check.rows[0].staff_user_id) {
      await hardDeleteUser(client, check.rows[0].staff_user_id);
    }
    await client.query('COMMIT');
    res.json({ message: 'Staff member deleted' });
  } catch (err) {
    await client.query('ROLLBACK');
    next(err);
  } finally {
    client.release();
  }
});

// GET /api/staff/me/tasks — entity's CRM tasks visible to this staff member
router.get('/me/tasks', authorize('staff'), async (req, res, next) => {
  try {
    const entityResult = await query(
      `SELECT entity_user_id FROM entity_staff WHERE staff_user_id = $1 AND is_active = true LIMIT 1`,
      [req.user.id]
    );
    if (!entityResult.rows.length) return res.status(404).json({ error: 'Staff record not found' });
    const entityUserId = entityResult.rows[0].entity_user_id;
    const { rows } = await query(
      `SELECT t.id, t.title, t.priority, t.done, t.due_at, t.auto_created, t.created_at,
              c.full_name AS contact_name
       FROM crm_tasks t
       JOIN crm_contacts c ON c.id = t.contact_id
       WHERE t.owner_id = $1
       ORDER BY t.done ASC, t.due_at NULLS LAST, t.created_at DESC`,
      [entityUserId]
    );
    res.json({ tasks: rows });
  } catch (err) { next(err); }
});

// GET /api/staff/me/patients — distinct patients from entity's appointments
router.get('/me/patients', authorize('staff'), async (req, res, next) => {
  try {
    const entityResult = await query(
      `SELECT entity_user_id FROM entity_staff WHERE staff_user_id = $1 AND is_active = true LIMIT 1`,
      [req.user.id]
    );
    if (!entityResult.rows.length) return res.status(404).json({ error: 'Staff record not found' });
    const entityUserId = entityResult.rows[0].entity_user_id;
    const docResult = await query(
      `SELECT id FROM doctors WHERE user_id = $1`,
      [entityUserId]
    );
    if (!docResult.rows.length) return res.json({ patients: [] });
    const doctorId = docResult.rows[0].id;
    const { rows } = await query(
      `SELECT DISTINCT ON (a.patient_id)
              a.patient_id, pp.first_name, pp.last_name, u.email,
              a.appointment_date AS last_visit
       FROM appointments a
       JOIN user_profiles pp ON pp.user_id = a.patient_id
       JOIN users u ON u.id = a.patient_id
       WHERE a.doctor_id = $1
       ORDER BY a.patient_id, a.appointment_date DESC`,
      [doctorId]
    );
    res.json({ patients: rows });
  } catch (err) { next(err); }
});

module.exports = router;

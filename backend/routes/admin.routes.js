const router = require('express').Router();
const crypto = require('crypto');
const logger = require('../utils/logger');
const { pool, query } = require('../config/database');
const { encrypt, decrypt } = require('../utils/crypto');
const { encryptField, decryptField } = require('../utils/fieldEncryption');
const { authenticate, authorize } = require('../middleware/auth');
const { validate, schemas } = require('../middleware/validation');
const { sendPushToUser } = require('../utils/fcm');
const { hashPassword } = require('../utils/jwt');
const { sendMail } = require('../utils/mailer');
const PROVIDER_ROLES = ['doctor', 'hospital', 'pharmacy', 'lab'];

// Canonical admin dashboard tab modules (mirrors ACM_TABS in website/js/admin-dashboard.js).
const ADMIN_PERMISSION_TABS = ['overview', 'users', 'subscriptions', 'licenses', 'appointments', 'lab-orders', 'audit', 'analytics', 'settings'];

// HIPAA-style audit of sensitive admin mutations. Metadata only — never PHI.
// Best-effort: an audit write failure must never fail the admin action itself.
async function auditAdminAction(req, action, resourceType, resourceId, details = {}) {
  try {
    await query(
      `INSERT INTO audit_logs (user_id, action, resource_type, resource_id, details, ip_address)
       VALUES ($1, $2, $3, $4, $5, $6)`,
      [
        req.user?.id || null,
        action,
        resourceType,
        resourceId || null,
        JSON.stringify({ method: req.method, path: req.path, ...details }),
        req.ip,
      ]
    );
  } catch (auditErr) {
    logger.error({ err: { message: auditErr.message }, action, userId: req.user?.id || null }, 'Audit log write failed');
  }
}

router.use(authenticate);

// ─── GET /api/admin/users ─────────────────────────────────────────────────────
// For provider roles (doctor/pharmacy/hospital/lab) joins the entity table to
// return license_number, verification_status, entity_id, and subscription_tier.
router.get('/users', authorize('admin'), async (req, res, next) => {
  try {
    const { role, page = 1, limit = 20, search } = req.query;
    const offset = (page - 1) * limit;
    const params = [];
    let idx = 1;
    let sql;

    const entityJoins = {
      doctor:   { join: 'LEFT JOIN doctors d ON d.user_id = u.id',   extra: `d.id AS entity_id, d.license_number, d.license_verified AS verification_status, d.license_expires_at, d.specialization, d.consultation_price, d.subscription_tier` },
      pharmacy: { join: 'LEFT JOIN pharmacies d ON d.user_id = u.id', extra: `d.id AS entity_id, d.name AS entity_name, d.license_number, d.license_verified AS verification_status, d.license_expires_at, d.subscription_tier` },
      hospital: { join: 'LEFT JOIN hospitals d ON d.user_id = u.id',  extra: `d.id AS entity_id, d.name AS entity_name, d.license_number, d.license_verified AS verification_status, d.license_expires_at, d.subscription_tier` },
      lab:      { join: 'LEFT JOIN labs d ON d.user_id = u.id',       extra: `d.id AS entity_id, d.name AS entity_name, d.license_number, d.license_verified AS verification_status, d.license_expires_at, d.subscription_tier` },
    };

    const PROVIDER_ROLES_LIST = ['doctor', 'hospital', 'pharmacy', 'lab', 'staff'];
    const isProvider = role === 'provider';

    if (!isProvider && role && entityJoins[role]) {
      const { join, extra } = entityJoins[role];
      sql = `SELECT u.id, u.email, u.role, u.is_active, u.mfa_enabled, u.created_at,
                    p.first_name, p.last_name, ${extra}
             FROM users u
             LEFT JOIN user_profiles p ON p.user_id = u.id
             ${join}
             WHERE u.role = $${idx++}`;
      params.push(role);
    } else {
      sql = `SELECT u.id, u.email, u.role, u.is_active, u.mfa_enabled, u.created_at, p.first_name, p.last_name
             FROM users u LEFT JOIN user_profiles p ON p.user_id = u.id WHERE 1=1`;
      if (isProvider) { sql += ` AND u.role = ANY($${idx++})`; params.push(PROVIDER_ROLES_LIST); }
      else if (role)  { sql += ` AND u.role = $${idx++}`;      params.push(role); }
    }

    if (search) {
      params.push(`%${search.toLowerCase()}%`);
      sql += ` AND (LOWER(u.email) LIKE $${idx} OR LOWER(COALESCE(p.first_name,'') || ' ' || COALESCE(p.last_name,'')) LIKE $${idx})`;
      idx++;
    }

    sql += ` ORDER BY u.created_at DESC LIMIT $${idx++} OFFSET $${idx++}`;
    params.push(parseInt(limit), parseInt(offset));

    const result = await query(sql, params);
    let countSql, countParams;
    if (isProvider) {
      countSql = 'SELECT COUNT(*) FROM users WHERE role = ANY($1)';
      countParams = [PROVIDER_ROLES_LIST];
    } else if (role) {
      countSql = 'SELECT COUNT(*) FROM users WHERE role = $1';
      countParams = [role];
    } else {
      countSql = 'SELECT COUNT(*) FROM users';
      countParams = [];
    }
    const count = await query(countSql, countParams);
    res.json({ users: result.rows, total: parseInt(count.rows[0].count), page: parseInt(page), limit: parseInt(limit) });
  } catch (err) { next(err); }
});

// ─── POST /api/admin/create-user ─────────────────────────────────────────────
// Admins: any role. Providers: patient only.
router.post('/create-user', authorize('admin', ...PROVIDER_ROLES), validate(schemas.adminCreateUser), async (req, res, next) => {
  try {
    const {
      email, role, firstName, lastName, phone,
      // doctor
      specialization, bio, experienceYears, consultationPrice, licenseNumber, licenseExpiresAt,
      // hospital / pharmacy / lab
      entityName, address, city, country, entityPhone,
      // pharmacy-specific
      deliveryAvailable, deliveryFee, deliveryTime,
      // lab-specific
      description,
      // patient-specific
      dateOfBirth, gender, bloodType,
      // subscription
      subscriptionTier,
    } = req.body;

    if (!email || !role || !firstName || !lastName) {
      return res.status(400).json({ error: 'email, role, firstName, lastName are required' });
    }

    // Generate a secure temporary password server-side — never exposed to the admin
    const password = crypto.randomBytes(16).toString('hex');

    const isAdmin = req.user.role === 'admin';
    const isProvider = PROVIDER_ROLES.includes(req.user.role);

    // Providers may only create patient accounts
    if (isProvider && role !== 'patient') {
      return res.status(403).json({ error: 'Providers can only create patient accounts.' });
    }

    const validRoles = ['doctor', 'hospital', 'pharmacy', 'lab', 'admin', 'patient'];
    if (!validRoles.includes(role)) return res.status(400).json({ error: 'Invalid role.' });

    if (role === 'admin') {
      if (req.user.is_super_admin !== true) {
        return res.status(403).json({ error: 'Only the super admin can create admin accounts.' });
      }
    }

    const existing = await query('SELECT id, role FROM users WHERE LOWER(email) = LOWER($1)', [email]);
    if (existing.rows.length > 0) {
      return res.status(409).json({ error: `Email already registered as ${existing.rows[0].role}. Use a different email.` });
    }

    const passwordHash = await hashPassword(password);
    const userResult = await query(
      `INSERT INTO users (email, password_hash, role) VALUES ($1, $2, $3) RETURNING id, email, role`,
      [email, passwordHash, role]
    );
    const user = userResult.rows[0];

    await query(
      `INSERT INTO user_profiles (user_id, first_name, last_name, phone, date_of_birth, gender, blood_type, city, country)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)`,
      [user.id, firstName, lastName, phone || null,
       dateOfBirth || null, gender || null, bloodType || null,
       city || null, country || null]
    );

    const tier = subscriptionTier || 'basic';
    const expires = licenseExpiresAt || null;

    if (role === 'doctor') {
      await query(
        `INSERT INTO doctors (user_id, specialization, license_number, license_expires_at, bio, experience_years, consultation_price)
         VALUES ($1, $2, $3, $4, $5, $6, $7)`,
        [user.id, specialization || '', licenseNumber || '', expires,
         bio || null, parseInt(experienceYears) || 0, parseFloat(consultationPrice) || 0]
      );
    } else if (role === 'hospital') {
      await query(
        `INSERT INTO hospitals (user_id, name, license_number, license_expires_at, address, city, country, phone)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8)`,
        [user.id, entityName || '', licenseNumber || '', expires,
         address || null, city || null, country || null, entityPhone || null]
      );
    } else if (role === 'pharmacy') {
      await query(
        `INSERT INTO pharmacies (user_id, name, license_number, license_expires_at, address, city, country, phone,
                                 delivery_available, delivery_fee, delivery_time)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11)`,
        [user.id, entityName || '', licenseNumber || '', expires,
         address || null, city || null, country || null, entityPhone || null,
         deliveryAvailable !== false, parseFloat(deliveryFee) || 0, deliveryTime || null]
      );
    } else if (role === 'lab') {
      await query(
        `INSERT INTO labs (user_id, name, license_number, license_expires_at, address, city, country, phone, description, available_services)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)`,
        [user.id, entityName || '', licenseNumber || '', expires,
         address || null, city || null, country || null, entityPhone || null, description || null,
         Array.isArray(req.body.availableServices) ? req.body.availableServices : []]
      );
    }

    if (['doctor', 'hospital', 'pharmacy', 'lab'].includes(role)) {
      await query(
        `INSERT INTO subscriptions (user_id, tier, is_active, features) VALUES ($1, $2, true, $3)`,
        [user.id, tier, JSON.stringify({ receive_requests: true })]
      );
    }

    const portalUrl = role === 'admin' ? 'https://admin.medime.dev' : 'https://medime.dev';
    sendMail({
      to: email,
      subject: 'Welcome to MediMe — Your Account is Ready',
      html: `
        <div style="font-family:Inter,Arial,sans-serif;max-width:520px;margin:0 auto;padding:32px;background:#fff;border-radius:12px;border:1px solid #e2e8f0">
          <div style="margin-bottom:24px"><span style="font-size:24px;font-weight:800;color:#2563eb">MediMe</span></div>
          <h2 style="color:#1e293b;font-size:20px;margin-bottom:8px">Your Account is Ready</h2>
          <p style="color:#475569;line-height:1.6;margin-bottom:16px">
            Hi <strong>${firstName}</strong>, your MediMe account has been created by the admin team.
          </p>
          <p style="color:#475569;line-height:1.6;margin-bottom:8px"><strong>Email:</strong> ${email}</p>
          <p style="color:#475569;line-height:1.6;margin-bottom:24px"><strong>Temporary Password:</strong> ${password}</p>
          <a href="${portalUrl}/login.html" style="display:inline-block;padding:14px 28px;background:#2563eb;color:#fff;text-decoration:none;border-radius:8px;font-weight:600;font-size:15px">
            Sign In Now
          </a>
          <p style="color:#94a3b8;font-size:13px;margin-top:24px">Please change your password after your first login.</p>
          <hr style="border:none;border-top:1px solid #e2e8f0;margin:24px 0">
          <p style="color:#94a3b8;font-size:12px">MediMe Healthcare Platform · This is an automated message, please do not reply.</p>
        </div>`,
      text: `Welcome to MediMe!\n\nYour account has been created.\nEmail: ${email}\nTemporary Password: ${password}\n\nSign in at ${portalUrl}/login.html\n\nPlease change your password after your first login.`,
    }).catch(() => {});

    res.status(201).json({ message: 'Account created successfully', userId: user.id, email, role });
  } catch (err) { next(err); }
});

// All routes below require admin role. POST /create-user and GET /users above
// have their own per-route authorize to support provider access where needed.
router.use(authorize('admin'));

// ─── PUT /api/admin/users/:id/password ───────────────────────────────────────
// Admin can force-reset any user's password (no current-password required).
router.put('/users/:id/password', validate(schemas.adminResetPassword), async (req, res, next) => {
  try {
    const { newPassword } = req.body;
    const exists = await query('SELECT id FROM users WHERE id = $1', [req.params.id]);
    if (!exists.rows.length) return res.status(404).json({ error: 'User not found' });
    const hash = await hashPassword(newPassword);
    await query('UPDATE users SET password_hash = $1, failed_login_attempts = 0, locked_until = NULL WHERE id = $2',
                [hash, req.params.id]);
    res.json({ message: 'Password updated' });
  } catch (err) { next(err); }
});

// ─── PUT /api/admin/users/:id/profile ────────────────────────────────────────
// Allows admin to edit any patient's medical profile fields.
router.put('/users/:id/profile', validate(schemas.adminUpdateProfile), async (req, res, next) => {
  try {
    const { firstName, lastName, phone, dateOfBirth, gender, bloodType, city, country,
            allergies, chronicDiseases, previousOperations, transplants } = req.body;

    // Unified null-coercion for clinical PII: an explicit '' clears BOTH the
    // plaintext and the encrypted column; `undefined` leaves both untouched via COALESCE.
    const chronicV = chronicDiseases    !== undefined ? (chronicDiseases    || null) : null;
    const prevOpsV = previousOperations !== undefined ? (previousOperations || null) : null;
    const transV   = transplants        !== undefined ? (transplants        || null) : null;

    await query(
      `UPDATE user_profiles SET
         first_name        = COALESCE($1,  first_name),
         last_name         = COALESCE($2,  last_name),
         phone             = COALESCE($3,  phone),
         date_of_birth     = COALESCE($4,  date_of_birth),
         gender            = COALESCE($5,  gender),
         blood_type        = COALESCE($6,  blood_type),
         city              = COALESCE($7,  city),
         country           = COALESCE($8,  country),
         allergies_encrypted           = COALESCE($9,  allergies_encrypted),
         chronic_diseases              = COALESCE($10, chronic_diseases),
         chronic_diseases_encrypted    = COALESCE($12, chronic_diseases_encrypted),
         previous_operations           = COALESCE($13, previous_operations),
         previous_operations_encrypted = COALESCE($14, previous_operations_encrypted),
         transplants                   = COALESCE($15, transplants),
         transplants_encrypted         = COALESCE($16, transplants_encrypted)
       WHERE user_id = $11`,
      [firstName, lastName, phone, dateOfBirth || null, gender, bloodType, city, country,
       allergies !== undefined ? encrypt(allergies) : null, chronicV, req.params.id,
       chronicV ? encryptField(chronicV) : null,
       prevOpsV, prevOpsV ? encryptField(prevOpsV) : null,
       transV, transV ? encryptField(transV) : null]
    );
    res.json({ message: 'Profile updated' });
  } catch (err) { next(err); }
});

// ─── PUT /api/admin/users/:id/toggle-active ───────────────────────────────────
router.put('/users/:id/toggle-active', async (req, res, next) => {
  try {
    const result = await query('UPDATE users SET is_active = NOT is_active WHERE id = $1 RETURNING is_active', [req.params.id]);
    if (!result.rows.length) return res.status(404).json({ error: 'User not found' });
    await auditAdminAction(req, 'toggle_user_active', 'users', req.params.id, { is_active: result.rows[0].is_active });
    res.json({ message: 'User status toggled' });
  } catch (err) { next(err); }
});

// ─── PUT /api/admin/users/:id/disable-mfa ────────────────────────────────────
router.put('/users/:id/disable-mfa', async (req, res, next) => {
  try {
    if (req.user.id === req.params.id) return res.status(400).json({ error: 'Cannot disable your own MFA.' });
    const exists = await query('SELECT id FROM users WHERE id = $1', [req.params.id]);
    if (!exists.rows.length) return res.status(404).json({ error: 'User not found' });
    await query(
      `UPDATE users SET mfa_enabled = false, mfa_secret_encrypted = NULL, mfa_preference = 'none' WHERE id = $1`,
      [req.params.id]
    );
    await auditAdminAction(req, 'disable_user_mfa', 'users', req.params.id);
    res.json({ message: 'MFA disabled' });
  } catch (err) { next(err); }
});

// ─── POST /api/admin/users/:id/send-password-reset ───────────────────────────
router.post('/users/:id/send-password-reset', async (req, res, next) => {
  try {
    const userResult = await query('SELECT id, email FROM users WHERE id = $1', [req.params.id]);
    if (!userResult.rows.length) return res.status(404).json({ error: 'User not found' });
    const recipientEmail = userResult.rows[0].email;
    const tempPassword = crypto.randomBytes(16).toString('hex');
    const hash = await hashPassword(tempPassword);
    await query(
      'UPDATE users SET password_hash = $1, failed_login_attempts = 0, locked_until = NULL WHERE id = $2',
      [hash, req.params.id]
    );
    sendMail({
      to: recipientEmail,
      subject: 'Your MediMe Password Has Been Reset',
      html: `<div style="font-family:Inter,Arial,sans-serif;max-width:520px;margin:0 auto;padding:32px;background:#fff;border-radius:12px;border:1px solid #e2e8f0">
        <div style="margin-bottom:24px"><span style="font-size:24px;font-weight:800;color:#2563eb">MediMe</span></div>
        <h2 style="color:#1e293b;font-size:20px;margin-bottom:8px">Password Reset by Admin</h2>
        <p style="color:#475569;line-height:1.6;margin-bottom:16px">An administrator has reset the password for account <strong>${recipientEmail}</strong>.</p>
        <p style="color:#475569;line-height:1.6;margin-bottom:8px"><strong>Temporary Password:</strong> ${tempPassword}</p>
        <p style="color:#475569;line-height:1.6;margin-bottom:24px">You must change your password after your first login.</p>
        <a href="https://provider.medime.dev/login.html" style="display:inline-block;padding:14px 28px;background:#2563eb;color:#fff;text-decoration:none;border-radius:8px;font-weight:600">Sign In Now</a>
        <hr style="border:none;border-top:1px solid #e2e8f0;margin:24px 0">
        <p style="color:#94a3b8;font-size:12px">MediMe Healthcare Platform</p>
      </div>`,
      text: `MediMe Password Reset\n\nAdmin reset password for ${recipientEmail}.\nTemporary Password: ${tempPassword}\n\nSign in at https://provider.medime.dev/login.html\n\nYou must change your password after your first login.`,
    }).catch(() => {});
    await auditAdminAction(req, 'send_password_reset', 'users', req.params.id);
    res.json({ message: 'Password reset and email sent' });
  } catch (err) { next(err); }
});

// ─── DELETE /api/admin/users/:id ──────────────────────────────────────────────
router.delete('/users/:id', async (req, res, next) => {
  const targetId = req.params.id;
  if (req.user.id === targetId) return res.status(400).json({ error: 'You cannot delete your own account.' });
  const client = await pool.connect();
  try {
    const targetUser = await client.query('SELECT role FROM users WHERE id = $1', [targetId]);
    if (!targetUser.rows.length) return res.status(404).json({ error: 'User not found.' });
    if (targetUser.rows[0].role === 'admin') return res.status(403).json({ error: 'Admin accounts cannot be deleted.' });

    await client.query('BEGIN');

    // Patient-side cleanups (every role)
    await client.query('UPDATE audit_logs SET user_id = NULL WHERE user_id = $1', [targetId]);
    await client.query('UPDATE report_attachments SET uploaded_by = NULL WHERE uploaded_by = $1', [targetId]);
    await client.query('UPDATE family_members SET member_user_id = NULL WHERE member_user_id = $1', [targetId]);
    await client.query('DELETE FROM data_deletion_requests WHERE user_id = $1', [targetId]);
    await client.query('DELETE FROM chat_summaries WHERE patient_id = $1', [targetId]);
    await client.query('DELETE FROM medication_logs WHERE patient_id = $1', [targetId]);
    await client.query('DELETE FROM lab_results WHERE patient_id = $1', [targetId]);
    await client.query('DELETE FROM referrals WHERE patient_id = $1', [targetId]);
    // appointment_reminders.patient_id + doctor_reviews.patient_id are bare REFERENCES users(id)
    // (NO ACTION, NOT NULL) — not cascaded, so they block DELETE FROM users with 23503.
    await client.query('DELETE FROM appointment_reminders WHERE patient_id = $1', [targetId]);
    await client.query('DELETE FROM doctor_reviews        WHERE patient_id = $1', [targetId]);

    // Doctor-side: every table that references doctors.id without CASCADE.
    // The doctors row itself cascades via users → doctors FK.
    await client.query('DELETE FROM prescriptions WHERE doctor_id IN (SELECT id FROM doctors WHERE user_id = $1)', [targetId]);
    await client.query('DELETE FROM referrals    WHERE from_doctor_id IN (SELECT id FROM doctors WHERE user_id = $1)', [targetId]);
    await client.query('UPDATE referrals SET to_doctor_id = NULL WHERE to_doctor_id IN (SELECT id FROM doctors WHERE user_id = $1)', [targetId]);
    await client.query('UPDATE lab_orders SET referring_doctor_id = NULL WHERE referring_doctor_id IN (SELECT id FROM doctors WHERE user_id = $1)', [targetId]);
    await client.query('UPDATE hospital_departments SET head_doctor_id = NULL WHERE head_doctor_id IN (SELECT id FROM doctors WHERE user_id = $1)', [targetId]);
    // doctor_reviews.doctor_id (NO ACTION, NOT NULL) + reports.doctor_id (NO ACTION, nullable)
    // reference doctors.id — they block the users→doctors cascade until cleared.
    await client.query('DELETE FROM doctor_reviews WHERE doctor_id IN (SELECT id FROM doctors WHERE user_id = $1)', [targetId]);
    await client.query('UPDATE reports SET doctor_id = NULL WHERE doctor_id IN (SELECT id FROM doctors WHERE user_id = $1)', [targetId]);

    // Pharmacy-side
    await client.query('DELETE FROM refill_orders WHERE pharmacy_id IN (SELECT id FROM pharmacies WHERE user_id = $1)', [targetId]);

    // Lab-side
    await client.query('DELETE FROM lab_results WHERE lab_id IN (SELECT id FROM labs WHERE user_id = $1)', [targetId]);
    await client.query('DELETE FROM lab_orders  WHERE lab_id IN (SELECT id FROM labs WHERE user_id = $1)', [targetId]);
    await client.query('UPDATE referrals SET to_lab_id = NULL WHERE to_lab_id IN (SELECT id FROM labs WHERE user_id = $1)', [targetId]);

    // Staff assignment rows — ON DELETE SET NULL keeps orphaned rows alive; delete explicitly
    await client.query('DELETE FROM entity_staff WHERE staff_user_id = $1', [targetId]);

    // Finally remove the user (entity rows cascade via users FK)
    await client.query('DELETE FROM users WHERE id = $1', [targetId]);
    await client.query('COMMIT');
    res.json({ message: 'User permanently deleted.' });
  } catch (err) {
    await client.query('ROLLBACK');
    next(err);
  } finally {
    client.release();
  }
});

// ─── PUT /api/admin/verify-license/:userId ────────────────────────────────────
// IMPORTANT: :userId is the users.id (NOT the entity table id).
router.put('/verify-license/:userId', validate(schemas.verifyLicense), async (req, res, next) => {
  try {
    const { status, entityType, licenseExpiresAt } = req.body;
    const tableMap = { doctor: 'doctors', hospital: 'hospitals', pharmacy: 'pharmacies', lab: 'labs' };
    if (!tableMap[entityType]) return res.status(400).json({ error: 'Invalid entity type' });

    // Build dynamic SET clause so license_expires_at is optional
    const setClauses = ['license_verified = $1'];
    const params = [status];
    let idx = 2;
    if (licenseExpiresAt !== undefined) {
      setClauses.push(`license_expires_at = $${idx++}`);
      params.push(licenseExpiresAt || null);
    }
    params.push(req.params.userId);

    const updated = await query(
      `UPDATE ${tableMap[entityType]} SET ${setClauses.join(', ')} WHERE user_id = $${idx} RETURNING id`,
      params
    );
    if (updated.rows.length === 0) return res.status(404).json({ error: 'Entity record not found for this user' });

    const statusLabel = { verified: 'approved', rejected: 'rejected', pending: 'reset to pending' }[status];
    await query(
      `INSERT INTO notifications (user_id, type, title, message) VALUES ($1, 'system', 'License Verification', $2)`,
      [req.params.userId, `Your license has been ${statusLabel} by MediMe admin`]
    );
    sendPushToUser(req.params.userId, 'License Verification Update', `Your license has been ${statusLabel}`).catch(() => {});
    await auditAdminAction(req, 'verify_license', tableMap[entityType], req.params.userId, { status, entityType });
    res.json({ message: `License ${status}` });
  } catch (err) { next(err); }
});

// ─── GET /api/admin/appointments ─────────────────────────────────────────────
router.get('/appointments', async (req, res, next) => {
  try {
    const { page = 1, limit = 20, status, from, to } = req.query;
    const offset = (page - 1) * limit;
    const params = [], countParams = [];
    let idx = 1, cIdx = 1;
    let where = 'WHERE 1=1', cWhere = 'WHERE 1=1';

    if (status)  { where += ` AND a.status = $${idx++}`;               params.push(status);  cWhere += ` AND status = $${cIdx++}`;  countParams.push(status); }
    if (from)    { where += ` AND a.appointment_date >= $${idx++}`;     params.push(from);    cWhere += ` AND appointment_date >= $${cIdx++}`; countParams.push(from); }
    if (to)      { where += ` AND a.appointment_date <= $${idx++}`;     params.push(to);      cWhere += ` AND appointment_date <= $${cIdx++}`; countParams.push(to); }

    const sql = `
      SELECT a.id, a.appointment_date, a.start_time, a.status, a.appointment_type,
             a.consultation_fee, a.total_due, a.confirmation_id, a.created_at,
             pp.first_name AS patient_first, pp.last_name AS patient_last, upat.email AS patient_email,
             dp.first_name AS doctor_first, dp.last_name AS doctor_last, doc.specialization
      FROM appointments a
      JOIN users upat ON upat.id = a.patient_id
      LEFT JOIN user_profiles pp ON pp.user_id = a.patient_id
      JOIN doctors doc ON doc.id = a.doctor_id
      JOIN users udoc ON udoc.id = doc.user_id
      LEFT JOIN user_profiles dp ON dp.user_id = doc.user_id
      ${where}
      ORDER BY a.appointment_date DESC, a.start_time DESC
      LIMIT $${idx++} OFFSET $${idx++}`;
    params.push(parseInt(limit), parseInt(offset));

    const [result, countResult] = await Promise.all([
      query(sql, params),
      query(`SELECT COUNT(*) FROM appointments ${cWhere}`, countParams)
    ]);
    res.json({ appointments: result.rows, total: parseInt(countResult.rows[0].count), page: parseInt(page), limit: parseInt(limit) });
  } catch (err) { next(err); }
});

// ─── PUT /api/admin/appointments/:id ─────────────────────────────────────────
router.put('/appointments/:id', validate(schemas.adminUpdateAppointment), async (req, res, next) => {
  try {
    const { status, appointmentDate, startTime, appointmentType, notes } = req.body;
    const allowed = ['confirmed', 'completed', 'cancelled', 'no_show', 'pending'];
    if (status && !allowed.includes(status)) return res.status(400).json({ error: 'Invalid status' });
    const fields = [], params = [];
    let idx = 1;
    if (status)          { fields.push(`status = $${idx++}`);           params.push(status); }
    if (appointmentDate) { fields.push(`appointment_date = $${idx++}`); params.push(appointmentDate); }
    if (startTime)       { fields.push(`start_time = $${idx++}`);       params.push(startTime); }
    if (appointmentType) { fields.push(`appointment_type = $${idx++}`); params.push(appointmentType); }
    if (notes !== undefined) { fields.push(`notes = $${idx++}`);        params.push(notes); }
    if (!fields.length) return res.status(400).json({ error: 'No fields to update' });
    params.push(req.params.id);
    const result = await query(`UPDATE appointments SET ${fields.join(', ')} WHERE id = $${idx} RETURNING id`, params);
    if (result.rows.length === 0) return res.status(404).json({ error: 'Appointment not found' });
    res.json({ message: 'Appointment updated' });
  } catch (err) { next(err); }
});

// ─── GET /api/admin/entity-profile/:userId ───────────────────────────────────
router.get('/entity-profile/:userId', async (req, res, next) => {
  try {
    const { userId } = req.params;
    const userResult = await query(
      `SELECT u.id, u.email, u.role, u.is_active, u.mfa_enabled, u.created_at, u.last_login_at,
              p.first_name, p.last_name, p.phone, p.city, p.country, p.gender, p.date_of_birth, p.blood_type,
              p.allergies_encrypted AS allergies, p.chronic_diseases,
              p.previous_operations, p.transplants,
              p.chronic_diseases_encrypted, p.previous_operations_encrypted, p.transplants_encrypted,
              p.national_id_last4, p.id_type
       FROM users u LEFT JOIN user_profiles p ON p.user_id = u.id WHERE u.id = $1`,
      [userId]
    );
    if (!userResult.rows.length) return res.status(404).json({ error: 'User not found' });
    const user = userResult.rows[0];
    user.allergies = decrypt(user.allergies);
    // Dual-read: prefer decrypted encrypted col, fall back to legacy plaintext.
    user.chronic_diseases =
      decryptField(user.chronic_diseases_encrypted) ?? user.chronic_diseases;
    user.previous_operations =
      decryptField(user.previous_operations_encrypted) ?? user.previous_operations;
    user.transplants =
      decryptField(user.transplants_encrypted) ?? user.transplants;
    delete user.chronic_diseases_encrypted;
    delete user.previous_operations_encrypted;
    delete user.transplants_encrypted;

    let entity = null;
    const entityQueries = {
      doctor:   'SELECT d.*, d.license_verified AS verification_status FROM doctors d WHERE d.user_id = $1',
      pharmacy: 'SELECT p.*, p.license_verified AS verification_status FROM pharmacies p WHERE p.user_id = $1',
      hospital: 'SELECT h.*, h.license_verified AS verification_status FROM hospitals h WHERE h.user_id = $1',
      lab:      'SELECT l.*, l.license_verified AS verification_status FROM labs l WHERE l.user_id = $1',
    };
    if (entityQueries[user.role]) {
      const r = await query(entityQueries[user.role], [userId]);
      entity = r.rows[0] || null;
    }

    const subResult = await query(
      'SELECT * FROM subscriptions WHERE user_id = $1 AND is_active = true ORDER BY created_at DESC LIMIT 1',
      [userId]
    );

    let appointments = [];
    if (user.role === 'doctor' && entity) {
      const ar = await query(
        `SELECT a.id, a.appointment_date, a.start_time, a.status, a.total_due,
                pp.first_name AS patient_first, pp.last_name AS patient_last
         FROM appointments a LEFT JOIN user_profiles pp ON pp.user_id = a.patient_id
         WHERE a.doctor_id = $1 ORDER BY a.appointment_date DESC LIMIT 10`,
        [entity.id]
      );
      appointments = ar.rows;
    } else if (user.role === 'patient') {
      const ar = await query(
        `SELECT a.id, a.appointment_date, a.start_time, a.status,
                dp.first_name AS doctor_first, dp.last_name AS doctor_last, doc.specialization
         FROM appointments a JOIN doctors doc ON doc.id = a.doctor_id
         LEFT JOIN user_profiles dp ON dp.user_id = doc.user_id
         WHERE a.patient_id = $1 ORDER BY a.appointment_date DESC LIMIT 10`,
        [userId]
      );
      appointments = ar.rows;
    }

    let staff = [];
    try {
      const sr = await query('SELECT * FROM entity_staff WHERE entity_user_id = $1 ORDER BY created_at DESC', [userId]);
      staff = sr.rows;
    } catch (_) {}

    res.json({ user, entity, subscription: subResult.rows[0] || null, appointments, staff });
  } catch (err) { next(err); }
});

// ─── GET /api/admin/entity-staff/:userId ─────────────────────────────────────
router.get('/entity-staff/:userId', async (req, res, next) => {
  try {
    const result = await query(
      'SELECT * FROM entity_staff WHERE entity_user_id = $1 ORDER BY created_at DESC',
      [req.params.userId]
    );
    res.json(result.rows);
  } catch (err) {
    if (err.code === '42P01') return res.json([]);
    next(err);
  }
});

// ─── POST /api/admin/entity-staff ────────────────────────────────────────────
router.post('/entity-staff', async (req, res, next) => {
  try {
    const { entityUserId, staffName, staffEmail, roleName, permissions, notes } = req.body;
    if (!entityUserId || !staffName || !roleName) return res.status(400).json({ error: 'entityUserId, staffName, roleName required' });
    if (!staffEmail) return res.status(400).json({ error: 'Email is required to create a staff account' });

    // Only the super admin or the entity owner itself may add staff to an entity.
    if (req.user.is_super_admin !== true && req.user.id !== entityUserId) {
      return res.status(403).json({ error: 'Not authorized to add staff for this entity' });
    }

    // Check email not already taken
    const emailCheck = await query('SELECT id FROM users WHERE email = $1', [staffEmail]);
    if (emailCheck.rows.length > 0) return res.status(409).json({ error: 'Email already registered' });

    // Generate a secure temporary password
    const tempPassword = crypto.randomBytes(10).toString('base64url').slice(0, 12);
    const passwordHash = await hashPassword(tempPassword);

    // Create user account with role=staff
    const userResult = await query(
      `INSERT INTO users (email, password_hash, role) VALUES ($1, $2, 'staff') RETURNING id`,
      [staffEmail, passwordHash]
    );
    const staffUserId = userResult.rows[0].id;

    // Create profile from staffName
    const parts = staffName.trim().split(/\s+/);
    const firstName = parts[0];
    const lastName = parts.slice(1).join(' ') || '';
    await query(
      `INSERT INTO user_profiles (user_id, first_name, last_name) VALUES ($1, $2, $3)`,
      [staffUserId, firstName, lastName]
    );

    // Create entity_staff record linked to the new user
    const result = await query(
      `INSERT INTO entity_staff (entity_user_id, staff_user_id, staff_name, staff_email, role_name, permissions, notes, created_by)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8) RETURNING *`,
      [entityUserId, staffUserId, staffName, staffEmail, roleName, JSON.stringify(permissions || []), notes || null, req.user.id]
    );

    // Notify entity owner
    sendPushToUser(entityUserId, 'New Staff Member', `${staffName} (${roleName}) has been added to your team`).catch(() => {});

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
  } catch (err) {
    if (err.code === '42P01') return res.status(503).json({ error: 'Run db:init to enable staff management' });
    next(err);
  }
});

// ─── PUT /api/admin/entity-staff/:staffId ────────────────────────────────────
router.put('/entity-staff/:staffId', async (req, res, next) => {
  try {
    const { staffName, staffEmail, roleName, permissions, notes, isActive } = req.body;
    await query(
      `UPDATE entity_staff SET staff_name=$1, staff_email=$2, role_name=$3, permissions=$4,
       notes=$5, is_active=$6, updated_at=NOW() WHERE id=$7`,
      [staffName, staffEmail || null, roleName, JSON.stringify(permissions || []), notes || null, isActive !== false, req.params.staffId]
    );
    res.json({ message: 'Staff updated' });
  } catch (err) { next(err); }
});

// ─── DELETE /api/admin/entity-staff/:staffId ─────────────────────────────────
router.delete('/entity-staff/:staffId', async (req, res, next) => {
  try {
    await query('DELETE FROM entity_staff WHERE id = $1', [req.params.staffId]);
    res.json({ message: 'Staff removed' });
  } catch (err) { next(err); }
});

// ─── GET /api/admin/subscriptions ────────────────────────────────────────────
router.get('/subscriptions', async (req, res, next) => {
  try {
    const result = await query(
      `SELECT s.*, u.email, p.first_name, p.last_name, u.role
       FROM subscriptions s JOIN users u ON u.id = s.user_id
       LEFT JOIN user_profiles p ON p.user_id = u.id
       ORDER BY s.created_at DESC`
    );
    res.json(result.rows);
  } catch (err) { next(err); }
});

// ─── POST /api/admin/subscriptions/activate ──────────────────────────────────
router.post('/subscriptions/activate', validate(schemas.subscriptionActivate), async (req, res, next) => {
  try {
    const { userId, tier, features, monthlyPrice, price, expiresAt } = req.body;
    const resolvedPrice = monthlyPrice ?? price ?? 0;

    const existing = await query('SELECT id FROM subscriptions WHERE user_id = $1 AND is_active = true', [userId]);
    if (existing.rows.length > 0) {
      await query(
        'UPDATE subscriptions SET tier=$1, features=$2, monthly_price=$3, expires_at=$4 WHERE user_id=$5 AND is_active=true',
        [tier, JSON.stringify(features || []), resolvedPrice, expiresAt || null, userId]
      );
    } else {
      await query(
        'INSERT INTO subscriptions (user_id, tier, features, monthly_price, expires_at, is_active) VALUES ($1,$2,$3,$4,$5,true)',
        [userId, tier, JSON.stringify(features || []), resolvedPrice, expiresAt || null]
      );
    }

    const userResult = await query('SELECT role FROM users WHERE id = $1', [userId]);
    if (userResult.rows.length > 0) {
      const role = userResult.rows[0].role;
      const tierTableMap = { doctor: 'doctors', hospital: 'hospitals', pharmacy: 'pharmacies', lab: 'labs' };
      if (tierTableMap[role]) {
        await query(`UPDATE ${tierTableMap[role]} SET subscription_tier = $1 WHERE user_id = $2`, [tier, userId]);
      }
    }

    await query(
      `INSERT INTO notifications (user_id, type, title, message) VALUES ($1, 'system', 'Subscription Activated', $2)`,
      [userId, `Your ${tier} subscription has been activated by MediMe admin`]
    );
    sendPushToUser(userId, 'Subscription Activated', `Your ${tier} plan is now active`).catch(() => {});
    res.json({ message: `Subscription activated: ${tier}` });
  } catch (err) { next(err); }
});

// ─── PUT /api/admin/subscriptions/:id ────────────────────────────────────────
router.put('/subscriptions/:id', validate(schemas.subscriptionUpdate), async (req, res, next) => {
  try {
    const { tier, features, monthlyPrice } = req.body;
    await query(
      'UPDATE subscriptions SET tier=$1, features=$2, monthly_price=$3 WHERE id=$4',
      [tier, JSON.stringify(features || {}), monthlyPrice, req.params.id]
    );
    res.json({ message: 'Subscription updated' });
  } catch (err) { next(err); }
});

// ─── GET /api/admin/analytics ────────────────────────────────────────────────
router.get('/analytics', async (req, res, next) => {
  try {
    const users = await query('SELECT role, COUNT(*) as count FROM users GROUP BY role');
    const appointments = await query('SELECT status, COUNT(*) as count FROM appointments GROUP BY status');
    const orders = await query('SELECT status, COUNT(*) as count FROM refill_orders GROUP BY status');
    const labOrders = await query('SELECT status, COUNT(*) as count FROM lab_orders GROUP BY status');
    const revenue = await query("SELECT COALESCE(SUM(total_due), 0) as total FROM appointments WHERE status = 'completed'");
    res.json({
      users: users.rows,
      appointments: appointments.rows,
      orders: orders.rows,
      labOrders: labOrders.rows,
      totalRevenue: revenue.rows[0].total
    });
  } catch (err) { next(err); }
});

// ─── GET /api/admin/audit-logs ───────────────────────────────────────────────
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

// ─── GET /api/admin/labs ──────────────────────────────────────────────────────
router.get('/labs', async (req, res, next) => {
  try {
    const limit = Math.min(Math.max(parseInt(req.query.limit, 10) || 100, 1), 500);
    const offset = Math.max(parseInt(req.query.offset, 10) || 0, 0);
    const result = await query(
      `SELECT l.*, l.license_verified AS verification_status,
              p.first_name, p.last_name, u.email, u.is_active, u.id AS user_id
       FROM labs l
       JOIN users u ON u.id = l.user_id
       LEFT JOIN user_profiles p ON p.user_id = u.id
       ORDER BY l.created_at DESC LIMIT $1 OFFSET $2`,
      [limit, offset]
    );
    res.json(result.rows);
  } catch (err) { next(err); }
});

// ─── GET /api/admin/deletion-requests ────────────────────────────────────────
router.get('/deletion-requests', async (req, res, next) => {
  try {
    const limit = Math.min(Math.max(parseInt(req.query.limit, 10) || 100, 1), 500);
    const offset = Math.max(parseInt(req.query.offset, 10) || 0, 0);
    const result = await query(
      `SELECT dr.*, u.email FROM data_deletion_requests dr
       JOIN users u ON u.id = dr.user_id ORDER BY dr.requested_at DESC LIMIT $1 OFFSET $2`,
      [limit, offset]
    );
    res.json(result.rows);
  } catch (err) { next(err); }
});

// ─── POST /api/admin/deletion-requests/:id/execute ───────────────────────────
router.post('/deletion-requests/:id/execute', async (req, res, next) => {
  try {
    const reqResult = await query('SELECT user_id FROM data_deletion_requests WHERE id = $1', [req.params.id]);
    if (!reqResult.rows.length) return res.status(404).json({ error: 'Request not found' });
    const userId = reqResult.rows[0].user_id;
    await query(
      `UPDATE users SET email=$1, password_hash='deleted', fcm_token=NULL, refresh_token_hash=NULL WHERE id=$2`,
      [`deleted_${userId}@deleted.invalid`, userId]
    );
    await query(
      `UPDATE user_profiles SET first_name='Deleted', last_name='User', phone=NULL, date_of_birth=NULL,
       emergency_contact_encrypted=NULL, allergies_encrypted=NULL, avatar_url=NULL WHERE user_id=$1`,
      [userId]
    );
    await query(`UPDATE data_deletion_requests SET status='completed', completed_at=NOW() WHERE id=$1`, [req.params.id]);
    res.json({ message: 'User data anonymized. GDPR deletion complete.' });
  } catch (err) { next(err); }
});

// ─── GET /api/admin/lab-orders ───────────────────────────────────────────────
router.get('/lab-orders', async (req, res, next) => {
  try {
    const { status } = req.query;
    const params = [];
    let statusClause = '';
    if (status) { params.push(status); statusClause = `WHERE lo.status = $1`; }
    const result = await query(
      `SELECT lo.id, lo.order_number, lo.status, lo.created_at, lo.notes,
              l.name AS lab_name,
              p.first_name AS patient_first, p.last_name AS patient_last,
              dp.first_name AS doctor_first, dp.last_name AS doctor_last,
              COALESCE(json_agg(
                json_build_object('test_name', loi.test_name, 'test_code', loi.test_code)
              ) FILTER (WHERE loi.id IS NOT NULL), '[]') AS items
       FROM lab_orders lo
       JOIN labs l ON l.id = lo.lab_id
       JOIN user_profiles p ON p.user_id = lo.patient_id
       LEFT JOIN doctors d ON d.id = lo.referring_doctor_id
       LEFT JOIN user_profiles dp ON dp.user_id = d.user_id
       LEFT JOIN lab_order_items loi ON loi.order_id = lo.id
       ${statusClause}
       GROUP BY lo.id, l.name, p.first_name, p.last_name, dp.first_name, dp.last_name
       ORDER BY lo.created_at DESC`,
      params
    );
    res.json(result.rows);
  } catch (err) { next(err); }
});

// ─── PUT /api/admin/lab-orders/:id/status ────────────────────────────────────
router.put('/lab-orders/:id/status', validate(schemas.labOrderStatus), async (req, res, next) => {
  try {
    const { status } = req.body;
    const result = await query(
      'UPDATE lab_orders SET status = $1, updated_at = NOW() WHERE id = $2 RETURNING id',
      [status, req.params.id]
    );
    if (!result.rows.length) return res.status(404).json({ error: 'Order not found' });
    res.json({ message: 'Status updated', status });
  } catch (err) { next(err); }
});


// ─── DELETE /api/admin/reviews/:id ───────────────────────────────────────────
router.delete('/reviews/:id', async (req, res, next) => {
  try {
    const review = await query(
      `UPDATE doctor_reviews SET is_visible = false WHERE id = $1 RETURNING doctor_id`,
      [req.params.id]
    );
    if (review.rows.length === 0) return res.status(404).json({ error: 'Review not found' });

    const doctorId = review.rows[0].doctor_id;
    await query(
      `UPDATE doctors
       SET rating = COALESCE((SELECT ROUND(AVG(rating)::numeric, 2) FROM doctor_reviews WHERE doctor_id = $1 AND is_visible = true), 0),
           review_count = (SELECT COUNT(*) FROM doctor_reviews WHERE doctor_id = $1 AND is_visible = true)
       WHERE id = $1`,
      [doctorId]
    );

    res.json({ message: 'Review hidden and doctor rating recalculated' });
  } catch (err) { next(err); }
});

// ─── PUT /api/admin/users/:id/permissions ─────────────────────────────────
// Super admin only: toggle a sub-admin permission for a given tab module
router.put('/users/:id/permissions', validate(schemas.adminPermission), async (req, res, next) => {
  try {
    if (req.user.is_super_admin !== true) return res.status(403).json({ error: 'Super admin required' });
    const { tab, enabled } = req.body;
    if (!ADMIN_PERMISSION_TABS.includes(tab)) return res.status(400).json({ error: 'Unknown permission tab' });
    // Fetch current permissions
    const existing = await query('SELECT admin_permissions FROM users WHERE id = $1', [req.params.id]);
    if (existing.rows.length === 0) return res.status(404).json({ error: 'User not found' });
    let perms = {};
    try { perms = JSON.parse(existing.rows[0].admin_permissions || '{}'); } catch (parseErr) {
      logger.error({ err: { message: parseErr.message }, userId: req.params.id }, '[admin] Failed to parse admin_permissions');
    }
    perms[tab] = enabled;
    await query('UPDATE users SET admin_permissions = $1 WHERE id = $2', [JSON.stringify(perms), req.params.id]);
    res.json({ message: 'Permission updated', permissions: perms });
  } catch (err) { next(err); }
});
module.exports = router;

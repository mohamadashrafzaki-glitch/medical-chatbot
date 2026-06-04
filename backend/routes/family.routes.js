const router = require('express').Router();
const logger = require('../utils/logger');
const { query } = require('../config/database');
const { authenticate, authorize } = require('../middleware/auth');
const { validate, schemas } = require('../middleware/validation');
const { sendMail } = require('../utils/mailer');
const crypto = require('crypto');

router.use(authenticate);

// GET /api/family/members
router.get('/members', authorize('patient'), async (req, res, next) => {
  try {
    const result = await query(
      `SELECT fm.*,
              COALESCE(p.first_name || ' ' || p.last_name, fm.name) AS display_name,
              u.email AS member_email,
              p.avatar_url, p.phone AS member_phone,
              p.date_of_birth AS member_dob, p.blood_type AS member_blood_type
       FROM family_members fm
       LEFT JOIN users u ON u.id = fm.member_user_id
       LEFT JOIN user_profiles p ON p.user_id = fm.member_user_id
       WHERE fm.primary_user_id = $1
       ORDER BY fm.created_at`,
      [req.user.id]
    );
    res.json(result.rows);
  } catch (err) { next(err); }
});

// POST /api/family/members
router.post('/members', authorize('patient'), validate(schemas.familyMemberCreate), async (req, res, next) => {
  try {
    const { name, relationship, dateOfBirth, bloodType, primaryDoctor } = req.body;
    const result = await query(
      `INSERT INTO family_members (primary_user_id, name, relationship, date_of_birth, blood_type, primary_doctor)
       VALUES ($1,$2,$3,$4,$5,$6) RETURNING *`,
      [req.user.id, name, relationship, dateOfBirth, bloodType, primaryDoctor]
    );
    res.status(201).json(result.rows[0]);
  } catch (err) { next(err); }
});

// POST /api/family/invite
router.post('/invite', authorize('patient'), validate(schemas.familyInvite), async (req, res, next) => {
  try {
    const { contact, relationship } = req.body;
    const email = contact.trim().toLowerCase();

    // Get inviter name
    const inviterResult = await query(
      'SELECT p.first_name, p.last_name FROM user_profiles p WHERE p.user_id = $1',
      [req.user.id]
    );
    const inviterName = inviterResult.rows.length > 0
      ? `${inviterResult.rows[0].first_name || ''} ${inviterResult.rows[0].last_name || ''}`.trim()
      : 'Someone';

    // Check if a MediMe patient account exists with this email
    const existing = await query(
      `SELECT u.id FROM users u WHERE LOWER(u.email) = $1 AND u.is_active = true AND u.role = 'patient'`,
      [email]
    );

    // Prevent inviting yourself
    if (existing.rows.length > 0 && existing.rows[0].id === req.user.id) {
      return res.status(400).json({ error: 'You cannot invite yourself.' });
    }

    // Check for duplicate pending invitation
    const dupInv = await query(
      `SELECT id FROM family_invitations WHERE inviter_id = $1 AND invitee_contact = $2 AND status = 'pending'`,
      [req.user.id, email]
    );
    if (dupInv.rows.length > 0) {
      return res.status(409).json({ error: 'A pending invitation already exists for this email.' });
    }

    // If already a family member
    if (existing.rows.length > 0) {
      const dup = await query(
        'SELECT id FROM family_members WHERE primary_user_id = $1 AND member_user_id = $2',
        [req.user.id, existing.rows[0].id]
      );
      if (dup.rows.length > 0) return res.status(409).json({ error: 'This person is already in your family group.' });
    }

    // Always create a pending invitation
    const token = crypto.randomBytes(32).toString('hex');
    const expiresAt = new Date(Date.now() + 7 * 24 * 60 * 60 * 1000); // 7 days

    const invResult = await query(
      `INSERT INTO family_invitations (inviter_id, invitee_contact, relationship, token, expires_at)
       VALUES ($1,$2,$3,$4,$5) RETURNING id`,
      [req.user.id, email, relationship, token, expiresAt]
    );
    const invitationId = invResult.rows[0].id;

    // If invitee has an account — send in-app notification with the invitation token
    if (existing.rows.length > 0) {
      await query(
        `INSERT INTO notifications (user_id, type, title, message, icon_name, color_class, bg_class)
         VALUES ($1, 'invitation', 'Family Care Invitation', $2, 'Users', 'text-blue-600', 'bg-blue-50')`,
        // F-059: do not include raw token in notification body
        [existing.rows[0].id, `${inviterName} invited you to join their family care group as ${relationship}. Open the MediMe app to respond.`]
      );
    }

    // Notify inviter
    await query(
      `INSERT INTO notifications (user_id, type, title, message, icon_name, color_class, bg_class)
       VALUES ($1, 'invitation', 'Invitation Sent', $2, 'UserPlus', 'text-green-600', 'bg-green-50')`,
      [req.user.id, `Family invitation sent to ${email}`]
    );

    // Send email
    sendMail({
      to: email,
      subject: `${inviterName} invited you to their MediMe family care group`,
      html: `
        <div style="font-family:Inter,Arial,sans-serif;max-width:520px;margin:0 auto;padding:32px;background:#fff;border-radius:12px;border:1px solid #e2e8f0">
          <div style="margin-bottom:24px"><span style="font-size:24px;font-weight:800;color:#2563eb">MediMe</span></div>
          <h2 style="color:#1e293b;font-size:20px;margin-bottom:8px">Family Care Invitation</h2>
          <p style="color:#475569;line-height:1.6;margin-bottom:24px">
            <strong>${inviterName}</strong> has invited you to join their MediMe family care group as <strong>${relationship}</strong>.
            Open the MediMe app, go to Family Care, and accept the invitation to connect.
          </p>
          <p style="color:#94a3b8;font-size:13px">This invitation expires in 7 days.</p>
          <hr style="border:none;border-top:1px solid #e2e8f0;margin:24px 0">
          <p style="color:#94a3b8;font-size:12px">MediMe Healthcare Platform · This is an automated message, please do not reply.</p>
        </div>`,
      text: `${inviterName} invited you to join their MediMe family care group as ${relationship}.\n\nOpen the MediMe app and go to Family Care to accept.`,
    }).catch(e => logger.error({ err: e }, '[MAILER] family-invite failed'));

    res.status(201).json({ message: 'Invitation sent. They will appear in your family group once they accept.' });
  } catch (err) { next(err); }
});

// GET /api/family/invitations/sent — pending invitations sent BY the current user
router.get('/invitations/sent', authorize('patient'), async (req, res, next) => {
  try {
    const result = await query(
      `SELECT id, invitee_contact AS email, relationship, status, created_at, expires_at
       FROM family_invitations
       WHERE inviter_id = $1 AND status = 'pending' AND expires_at > NOW()
       ORDER BY created_at DESC`,
      [req.user.id]
    );
    res.json(result.rows);
  } catch (err) { next(err); }
});

// DELETE /api/family/invitations/:id/cancel — cancel a pending sent invitation
router.delete('/invitations/:id/cancel', authorize('patient'), async (req, res, next) => {
  try {
    const result = await query(
      `UPDATE family_invitations SET status = 'cancelled'
       WHERE id = $1 AND inviter_id = $2 AND status = 'pending'
       RETURNING id`,
      [req.params.id, req.user.id]
    );
    if (result.rows.length === 0) return res.status(404).json({ error: 'Invitation not found or already resolved' });
    res.json({ message: 'Invitation cancelled.' });
  } catch (err) { next(err); }
});

// GET /api/family/invitations/received — invitations sent TO the current user
router.get('/invitations/received', authorize('patient'), async (req, res, next) => {
  try {
    const result = await query(
      `SELECT fi.id, fi.token, fi.relationship, fi.created_at, fi.expires_at,
              p.first_name, p.last_name, u.email as inviter_email
       FROM family_invitations fi
       JOIN users u ON u.id = fi.inviter_id
       LEFT JOIN user_profiles p ON p.user_id = fi.inviter_id
       WHERE LOWER(fi.invitee_contact) = LOWER((SELECT email FROM users WHERE id = $1))
         AND fi.status = 'pending' AND fi.expires_at > NOW()
       ORDER BY fi.created_at DESC`,
      [req.user.id]
    );
    res.json(result.rows);
  } catch (err) { next(err); }
});

// POST /api/family/accept-invitation
router.post('/accept-invitation', authorize('patient'), validate(schemas.familyInvitationToken), async (req, res, next) => {
  try {
    const { token } = req.body;

    const invitation = await query(
      `SELECT * FROM family_invitations WHERE token = $1 AND status = 'pending' AND expires_at > NOW()`,
      [token]
    );
    if (invitation.rows.length === 0) return res.status(404).json({ error: 'Invitation not found or already expired.' });

    const inv = invitation.rows[0];
    await query(`UPDATE family_invitations SET status = 'accepted' WHERE id = $1`, [inv.id]);

    const profile = await query('SELECT first_name, last_name FROM user_profiles WHERE user_id = $1', [req.user.id]);
    const memberName = profile.rows.length > 0
      ? `${profile.rows[0].first_name || ''} ${profile.rows[0].last_name || ''}`.trim()
      : 'Family Member';

    // Add to inviter's family group
    await query(
      `INSERT INTO family_members (primary_user_id, member_user_id, name, relationship)
       VALUES ($1, $2, $3, $4) ON CONFLICT DO NOTHING`,
      [inv.inviter_id, req.user.id, memberName, inv.relationship]
    );

    // Also add inviter to this user's family group (bidirectional)
    const inviterProfile = await query('SELECT first_name, last_name FROM user_profiles WHERE user_id = $1', [inv.inviter_id]);
    if (inviterProfile.rows.length > 0) {
      const inviterName = `${inviterProfile.rows[0].first_name || ''} ${inviterProfile.rows[0].last_name || ''}`.trim();
      await query(
        `INSERT INTO family_members (primary_user_id, member_user_id, name, relationship)
         VALUES ($1, $2, $3, $4) ON CONFLICT DO NOTHING`,
        [req.user.id, inv.inviter_id, inviterName, inv.relationship]
      );
    }

    // Notify inviter that it was accepted
    await query(
      `INSERT INTO notifications (user_id, type, title, message, icon_name, color_class, bg_class)
       VALUES ($1, 'invitation', 'Invitation Accepted', $2, 'UserCheck', 'text-green-600', 'bg-green-50')`,
      [inv.inviter_id, `${memberName} accepted your family care invitation`]
    );

    res.json({ message: 'Invitation accepted. You are now connected.' });
  } catch (err) { next(err); }
});

// POST /api/family/decline-invitation
router.post('/decline-invitation', authorize('patient'), validate(schemas.familyInvitationToken), async (req, res, next) => {
  try {
    const { token } = req.body;

    // F-058: verify the invitee_contact matches the authenticated user's email
    const result = await query(
      `UPDATE family_invitations SET status = 'declined'
       WHERE token = $1 AND status = 'pending'
         AND LOWER(invitee_contact) = LOWER((SELECT email FROM users WHERE id = $2))`,
      [token, req.user.id]
    );
    if (result.rowCount === 0) return res.status(404).json({ error: 'Invitation not found or not addressed to you.' });
    res.json({ message: 'Invitation declined.' });
  } catch (err) { next(err); }
});

// GET /api/family/members/:id
router.get('/members/:id', authorize('patient'), async (req, res, next) => {
  try {
    const result = await query('SELECT * FROM family_members WHERE id = $1 AND primary_user_id = $2', [req.params.id, req.user.id]);
    if (result.rows.length === 0) return res.status(404).json({ error: 'Member not found' });
    res.json(result.rows[0]);
  } catch (err) { next(err); }
});

module.exports = router;

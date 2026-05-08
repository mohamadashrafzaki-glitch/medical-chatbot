const router = require('express').Router();
const { query } = require('../config/database');
const { authenticate, authorize } = require('../middleware/auth');
const crypto = require('crypto');

router.use(authenticate);

// GET /api/family/members
router.get('/members', authorize('patient'), async (req, res, next) => {
  try {
    const result = await query('SELECT * FROM family_members WHERE primary_user_id = $1 ORDER BY created_at', [req.user.id]);
    res.json(result.rows);
  } catch (err) { next(err); }
});

// POST /api/family/members
router.post('/members', authorize('patient'), async (req, res, next) => {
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
router.post('/invite', authorize('patient'), async (req, res, next) => {
  try {
    const { contact, relationship } = req.body;
    const token = crypto.randomBytes(32).toString('hex');
    const expiresAt = new Date(Date.now() + 7 * 24 * 60 * 60 * 1000); // 7 days

    await query(
      `INSERT INTO family_invitations (inviter_id, invitee_contact, relationship, token, expires_at)
       VALUES ($1,$2,$3,$4,$5)`,
      [req.user.id, contact, relationship, token, expiresAt]
    );

    // Create notification
    await query(
      `INSERT INTO notifications (user_id, type, title, message, icon_name, color_class, bg_class)
       VALUES ($1, 'invitation', 'Invitation Sent', $2, 'UserPlus', 'text-green-600', 'bg-green-50')`,
      [req.user.id, `Family invitation sent to ${contact}`]
    );

    res.status(201).json({ message: 'Invitation sent', token });
  } catch (err) { next(err); }
});

// POST /api/family/accept-invitation
router.post('/accept-invitation', authorize('patient'), async (req, res, next) => {
  try {
    const { token } = req.body;
    const invitation = await query(
      `SELECT * FROM family_invitations WHERE token = $1 AND status = 'pending' AND expires_at > NOW()`,
      [token]
    );
    if (invitation.rows.length === 0) return res.status(404).json({ error: 'Invalid or expired invitation' });

    const inv = invitation.rows[0];
    await query(`UPDATE family_invitations SET status = 'accepted' WHERE id = $1`, [inv.id]);

    // Link family member
    const profile = await query('SELECT first_name, last_name FROM user_profiles WHERE user_id = $1', [req.user.id]);
    await query(
      `INSERT INTO family_members (primary_user_id, member_user_id, name, relationship)
       VALUES ($1, $2, $3, $4)`,
      [inv.inviter_id, req.user.id, `${profile.rows[0].first_name} ${profile.rows[0].last_name}`, inv.relationship]
    );

    res.json({ message: 'Invitation accepted' });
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

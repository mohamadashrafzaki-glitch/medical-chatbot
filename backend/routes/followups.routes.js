const router = require('express').Router();
const { query } = require('../config/database');
const { authenticate, authorize } = require('../middleware/auth');

router.use(authenticate);

// GET /api/followups
//   default (scope omitted)  → patient scope: the authenticated patient's own
//                              upcoming (not-yet-fired) follow-ups.
//   ?scope=doctor            → doctor scope: follow-ups booked for the
//                              authenticated doctor's patients.
router.get('/', async (req, res, next) => {
  try {
    if (req.query.scope === 'doctor') {
      return authorize('doctor')(req, res, async () => {
        try {
          const doc = await query('SELECT id FROM doctors WHERE user_id = $1', [req.user.id]);
          if (doc.rows.length === 0) return res.status(403).json({ error: 'Not a doctor' });
          const doctorId = doc.rows[0].id;

          const result = await query(
            `SELECT fr.fire_at, fr.appointment_id, u.first_name, u.last_name
             FROM followup_reminders fr
             JOIN appointments a ON a.id = fr.appointment_id
             JOIN user_profiles u ON u.user_id = fr.patient_id
             WHERE a.doctor_id = $1 AND fr.fired = false
             ORDER BY fr.fire_at`,
            [doctorId]
          );
          return res.json(result.rows);
        } catch (err) { return next(err); }
      });
    }

    // Patient scope (default)
    return authorize('patient')(req, res, async () => {
      try {
        const result = await query(
          `SELECT fr.fire_at, fr.appointment_id, u.first_name, u.last_name
           FROM followup_reminders fr
           JOIN appointments a ON a.id = fr.appointment_id
           JOIN doctors d ON d.id = a.doctor_id
           JOIN user_profiles u ON u.user_id = d.user_id
           WHERE fr.patient_id = $1 AND fr.fired = false
           ORDER BY fr.fire_at`,
          [req.user.id]
        );
        return res.json(result.rows);
      } catch (err) { return next(err); }
    });
  } catch (err) { next(err); }
});

module.exports = router;

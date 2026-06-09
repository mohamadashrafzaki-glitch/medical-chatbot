const express = require('express');
const router = express.Router();
const logger = require('../utils/logger');
const { query } = require('../config/database');
const { authenticate } = require('../middleware/auth');

// GET /api/medical-history
// Returns the authenticated patient's medical history sorted by event_date DESC
router.get('/', authenticate, async (req, res, next) => {
  try {
    // F-066: replace hardcoded LIMIT 100 with pagination
    const limit  = Math.min(Math.max(parseInt(req.query.limit)  || 20, 1), 100);
    const page   = Math.max(parseInt(req.query.page) || 1, 1);
    const offset = (page - 1) * limit;

    const [dataResult, countResult] = await Promise.all([
      query(
        `SELECT
           id,
           event_type,
           TO_CHAR(event_date, 'DD Mon YYYY') AS event_date,
           doctor_name,
           diagnosis,
           notes,
           document_url,
           created_at
         FROM medical_histories
         WHERE patient_id = $1
         ORDER BY event_date DESC, created_at DESC
         LIMIT $2 OFFSET $3`,
        [req.user.id, limit, offset]
      ),
      query(
        `SELECT COUNT(*) FROM medical_histories WHERE patient_id = $1`,
        [req.user.id]
      ),
    ]);

    res.json({
      data: dataResult.rows,
      total: parseInt(countResult.rows[0].count),
      page,
      limit,
    });
  } catch (err) {
    logger.error({ err }, 'medical-history GET error');
    next(err);
  }
});

// GET /api/medical-history/grouped
// Returns the patient's records split into three selectable categories:
//   prescriptions      — issued prescriptions (with doctor name)
//   labResults         — uploaded lab/radiology results
//   pendingReferrals   — lab referrals still awaiting results
router.get('/grouped', authenticate, async (req, res, next) => {
  try {
    const pid = req.user.id;

    const [prescriptions, labResults, pendingReferrals] = await Promise.all([
      query(
        `SELECT p.id,
                p.diagnosis,
                p.symptoms,
                p.notes,
                TO_CHAR(p.prescribed_at, 'DD Mon YYYY') AS date,
                p.prescribed_at,
                NULLIF(TRIM(CONCAT('Dr. ', dp.first_name, ' ', dp.last_name)), 'Dr.') AS doctor_name
           FROM prescriptions p
           LEFT JOIN doctors d        ON d.id = p.doctor_id
           LEFT JOIN user_profiles dp ON dp.user_id = d.user_id
          WHERE p.patient_id = $1
          ORDER BY p.prescribed_at DESC
          LIMIT 100`,
        [pid]
      ),
      query(
        `SELECT id,
                COALESCE(NULLIF(diagnosis, ''), NULLIF(notes, ''), 'Lab Result') AS title,
                notes,
                document_url,
                doctor_name,
                TO_CHAR(event_date, 'DD Mon YYYY') AS date,
                created_at
           FROM medical_histories
          WHERE patient_id = $1 AND event_type = 'lab_result'
          ORDER BY event_date DESC, created_at DESC
          LIMIT 100`,
        [pid]
      ),
      query(
        `SELECT r.id,
                r.reason,
                r.urgency,
                r.type,
                r.status,
                TO_CHAR(r.created_at, 'DD Mon YYYY') AS date,
                r.created_at,
                NULLIF(TRIM(CONCAT('Dr. ', dp.first_name, ' ', dp.last_name)), 'Dr.') AS doctor_name,
                l.name AS lab_name
           FROM referrals r
           LEFT JOIN doctors d        ON d.id = r.from_doctor_id
           LEFT JOIN user_profiles dp ON dp.user_id = d.user_id
           LEFT JOIN labs l           ON l.id = r.to_lab_id
          WHERE r.patient_id = $1 AND r.status = 'pending'
          ORDER BY r.created_at DESC
          LIMIT 100`,
        [pid]
      ),
    ]);

    res.json({
      prescriptions: prescriptions.rows,
      labResults: labResults.rows,
      pendingReferrals: pendingReferrals.rows,
    });
  } catch (err) {
    logger.error({ err }, 'medical-history grouped GET error');
    next(err);
  }
});

module.exports = router;

const express = require('express');
const router = express.Router();
const logger = require('../utils/logger');
const { pool, query } = require('../config/database');
const { authenticate, authorize } = require('../middleware/auth');
const { validate, schemas } = require('../middleware/validation');
const { resultDocumentUrl } = require('../utils/fileToken');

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
                NULLIF(TRIM(CONCAT('Dr. ', dp.first_name, ' ', dp.last_name)), 'Dr.') AS doctor_name,
                json_agg(
                  json_build_object(
                    'name', pi.medication_name,
                    'dosage', pi.dosage,
                    'frequency', pi.frequency,
                    'duration', pi.duration,
                    'instructions', pi.instructions
                  ) ORDER BY pi.medication_name
                ) FILTER (WHERE pi.id IS NOT NULL) AS items
           FROM prescriptions p
           LEFT JOIN doctors d            ON d.id = p.doctor_id
           LEFT JOIN user_profiles dp     ON dp.user_id = d.user_id
           LEFT JOIN prescription_items pi ON pi.prescription_id = p.id
          WHERE p.patient_id = $1
          GROUP BY p.id, dp.first_name, dp.last_name
          ORDER BY p.prescribed_at DESC
          LIMIT 100`,
        [pid]
      ),
      query(
        `SELECT mh.id,
                COALESCE(NULLIF(mh.diagnosis, ''), NULLIF(mh.notes, ''), 'Lab Result') AS title,
                mh.notes,
                mh.document_url,
                COALESCE(mh.doctor_name,
                         NULLIF(TRIM(CONCAT('Dr. ', dp.first_name, ' ', dp.last_name)), 'Dr.')) AS doctor_name,
                d.id AS doctor_id,
                l.name AS lab_name,
                (array_agg(lrs.id ORDER BY lrs.id) FILTER (WHERE lrs.id IS NOT NULL))[1] AS result_id,
                TO_CHAR(mh.event_date, 'DD Mon YYYY') AS date,
                mh.created_at,
                COALESCE(
                  json_agg(
                    json_build_object(
                      'testName',        lri.test_name,
                      'value',           lri.value,
                      'unit',            lri.unit,
                      'referenceRange',  lri.reference_range,
                      'flag',            COALESCE(lri.flag, 'normal')
                    ) ORDER BY lri.test_name
                  ) FILTER (WHERE lri.id IS NOT NULL),
                  '[]'
                ) AS items
           FROM medical_histories mh
           LEFT JOIN referrals r          ON r.id = mh.referral_id
           LEFT JOIN doctors d            ON d.id = r.from_doctor_id
           LEFT JOIN user_profiles dp     ON dp.user_id = d.user_id
           LEFT JOIN lab_orders lo        ON lo.referral_id = mh.referral_id
           LEFT JOIN lab_results lrs      ON lrs.order_id = lo.id AND lrs.is_released = true
           LEFT JOIN labs l               ON l.id = lrs.lab_id
           LEFT JOIN lab_result_items lri ON lri.result_id = lrs.id
          WHERE mh.patient_id = $1 AND mh.event_type = 'lab_result'
          GROUP BY mh.id, dp.first_name, dp.last_name, d.id, l.name
          ORDER BY mh.event_date DESC, mh.created_at DESC
          LIMIT 100`,
        [pid]
      ),
      query(
        `SELECT r.id,
                r.reason,
                r.urgency,
                r.type,
                r.status,
                r.to_lab_id,
                TO_CHAR(r.created_at, 'DD Mon YYYY') AS date,
                r.created_at,
                NULLIF(TRIM(CONCAT('Dr. ', dp.first_name, ' ', dp.last_name)), 'Dr.') AS doctor_name,
                l.name AS lab_name,
                l.city AS lab_city,
                json_agg(loi.test_name ORDER BY loi.test_name)
                  FILTER (WHERE loi.id IS NOT NULL) AS tests
           FROM referrals r
           LEFT JOIN doctors d          ON d.id = r.from_doctor_id
           LEFT JOIN user_profiles dp   ON dp.user_id = d.user_id
           LEFT JOIN labs l             ON l.id = r.to_lab_id
           LEFT JOIN lab_orders lo      ON lo.referral_id = r.id
           LEFT JOIN lab_order_items loi ON loi.order_id = lo.id
          WHERE r.patient_id = $1 AND r.status = 'pending'
          GROUP BY r.id, dp.first_name, dp.last_name, l.name, l.city
          ORDER BY r.created_at DESC
          LIMIT 100`,
        [pid]
      ),
    ]);

    res.json({
      prescriptions: prescriptions.rows,
      labResults: labResults.rows.map(r => ({
        ...r,
        documentUrl: resultDocumentUrl(req, { storedFileUrl: r.document_url, userId: pid, resultId: r.result_id }),
      })),
      pendingReferrals: pendingReferrals.rows,
    });
  } catch (err) {
    logger.error({ err }, 'medical-history grouped GET error');
    next(err);
  }
});

// PUT /api/medical-history/referrals/:id/destination
// Patient re-assigns a pending referral to a different (or initial) lab.
// Updates referrals.to_lab_id and any pending lab_orders linked to the
// referral; creates a lab order if the referral never had one (legacy rows).
router.put(
  '/referrals/:id/destination',
  authenticate,
  authorize('patient'),
  validate(schemas.referralDestination),
  async (req, res, next) => {
    const client = await pool.connect();
    try {
      const { labId } = req.body;

      // Ownership + existence in one check — 404 either way (don't leak existence)
      const ref = await client.query(
        `SELECT id, status, type, from_doctor_id, reason, notes
           FROM referrals
          WHERE id = $1 AND patient_id = $2`,
        [req.params.id, req.user.id]
      );
      if (ref.rows.length === 0) return res.status(404).json({ error: 'Referral not found' });
      const referral = ref.rows[0];

      if (referral.status !== 'pending') {
        return res.status(409).json({ error: 'Referral can no longer be modified' });
      }

      const lab = await client.query('SELECT id, name FROM labs WHERE id = $1', [labId]);
      if (lab.rows.length === 0) return res.status(400).json({ error: 'Invalid lab' });

      await client.query('BEGIN');

      await client.query(
        `UPDATE referrals SET to_lab_id = $1 WHERE id = $2`,
        [labId, req.params.id]
      );

      const orders = await client.query(
        `UPDATE lab_orders SET lab_id = $1
          WHERE referral_id = $2 AND status = 'pending'
          RETURNING id`,
        [labId, req.params.id]
      );

      if (orders.rows.length === 0) {
        // Legacy/unassigned referral — create the lab order now
        const orderNum = (referral.type === 'xray' ? 'XRAY-' : 'LAB-')
          + Date.now().toString(36).toUpperCase();
        await client.query(
          `INSERT INTO lab_orders (patient_id, lab_id, referring_doctor_id, order_number, source, notes, referral_id)
           VALUES ($1, $2, $3, $4, 'doctor_referral', $5, $6)`,
          [req.user.id, labId, referral.from_doctor_id, orderNum,
           referral.notes || referral.reason || null, req.params.id]
        );
      }

      await client.query('COMMIT');

      // HIPAA-style audit of a PHI modification. Metadata only — never PHI.
      try {
        await query(
          `INSERT INTO audit_logs (user_id, action, resource_type, resource_id, details, ip_address)
           VALUES ($1, $2, $3, $4, $5, $6)`,
          [
            req.user.id,
            'update_referral_destination',
            'referrals',
            req.params.id,
            JSON.stringify({ method: req.method, path: req.path }),
            req.ip,
          ]
        );
      } catch (auditErr) {
        logger.error({ err: { message: auditErr.message }, userId: req.user.id }, 'Audit log write failed');
      }

      res.json({
        message: 'Referral destination updated',
        labId,
        labName: lab.rows[0].name,
      });
    } catch (err) {
      await client.query('ROLLBACK').catch(() => {});
      logger.error({ err }, 'referral destination PUT error');
      next(err);
    } finally {
      client.release();
    }
  }
);

module.exports = router;

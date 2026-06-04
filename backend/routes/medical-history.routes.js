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

module.exports = router;

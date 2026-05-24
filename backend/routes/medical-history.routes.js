const express = require('express');
const router = express.Router();
const logger = require('../utils/logger');
const { query } = require('../config/database');
const { authenticate } = require('../middleware/auth');

// GET /api/medical-history
// Returns the authenticated patient's medical history sorted by event_date DESC
router.get('/', authenticate, async (req, res) => {
  try {
    const result = await query(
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
       LIMIT 100`,
      [req.user.id]
    );
    res.json(result.rows);
  } catch (err) {
    logger.error({ err }, 'medical-history GET error');
    res.status(500).json({ error: 'Failed to load medical history.' });
  }
});

module.exports = router;

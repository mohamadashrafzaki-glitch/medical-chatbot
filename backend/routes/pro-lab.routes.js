'use strict';

const express = require('express');
const router = express.Router();
const Joi = require('joi');
const { pool } = require('../config/database');
const { authenticate, authorize } = require('../middleware/auth');
const { requirePremium } = require('../middleware/premium');

router.use(authenticate, authorize('lab'), requirePremium);

// Helper: resolve labs.id from user_id. All pro-lab tables FK lab_id → labs(id)
// (migration 037), so every write/read must scope by the resolved labs.id, not
// the lab user's id.
const getLabId = async (userId) => {
  const { rows } = await pool.query('SELECT id FROM labs WHERE user_id = $1', [userId]);
  return rows[0] ? rows[0].id : null;
};

// ─── REPORT TEMPLATES ─────────────────────────────────────────────────────────
// Real columns: id, lab_id, test_name, description, fields_schema (JSONB),
// header_notes, created_at, updated_at.

const reportTemplateSchema = Joi.object({
  test_name:     Joi.string().min(1).max(255).required(),
  description:   Joi.string().max(20000).allow(null, ''),
  fields_schema: Joi.string().min(1).max(20000).required(),
  header_notes:  Joi.string().max(2000).allow(null, ''),
});

router.get('/report-templates', async (req, res, next) => {
  try {
    const labId = await getLabId(req.user.id);
    if (!labId) return res.status(404).json({ error: 'Lab not found' });

    const { rows } = await pool.query(
      `SELECT * FROM lab_report_templates WHERE lab_id = $1 ORDER BY created_at DESC`,
      [labId]
    );
    res.json({ templates: rows });
  } catch (err) { next(err); }
});

router.post('/report-templates', async (req, res, next) => {
  try {
    const labId = await getLabId(req.user.id);
    if (!labId) return res.status(404).json({ error: 'Lab not found' });

    const { error, value } = reportTemplateSchema.validate(req.body, { abortEarly: false, stripUnknown: true });
    if (error) return res.status(400).json({ error: 'Validation failed', details: error.details.map(d => d.message) });
    const { rows: [template] } = await pool.query(
      `INSERT INTO lab_report_templates (lab_id, test_name, description, fields_schema, header_notes)
       VALUES ($1, $2, $3, to_jsonb($4::text), $5) RETURNING *`,
      [labId, value.test_name, value.description || null, value.fields_schema, value.header_notes || null]
    );
    res.status(201).json({ template });
  } catch (err) { next(err); }
});

router.put('/report-templates/:id', async (req, res, next) => {
  try {
    const labId = await getLabId(req.user.id);
    if (!labId) return res.status(404).json({ error: 'Lab not found' });

    const { test_name, description, fields_schema, header_notes } = req.body;
    const { rows: [template] } = await pool.query(
      `UPDATE lab_report_templates
       SET test_name     = COALESCE($3, test_name),
           description    = COALESCE($4, description),
           fields_schema  = COALESCE(to_jsonb($5::text), fields_schema),
           header_notes   = COALESCE($6, header_notes)
       WHERE id = $1 AND lab_id = $2 RETURNING *`,
      [req.params.id, labId, test_name || null, description || null,
       fields_schema || null, header_notes || null]
    );
    if (!template) return res.status(404).json({ error: 'Template not found' });
    res.json({ template });
  } catch (err) { next(err); }
});

router.delete('/report-templates/:id', async (req, res, next) => {
  try {
    const labId = await getLabId(req.user.id);
    if (!labId) return res.status(404).json({ error: 'Lab not found' });

    const { rows: [t] } = await pool.query(
      `DELETE FROM lab_report_templates WHERE id = $1 AND lab_id = $2 RETURNING id`,
      [req.params.id, labId]
    );
    if (!t) return res.status(404).json({ error: 'Template not found' });
    res.json({ deleted: true });
  } catch (err) { next(err); }
});

// ─── EQUIPMENT ────────────────────────────────────────────────────────────────
// Real columns: id, lab_id, name, serial_number, category, last_calibrated_at,
// next_calibration_at, status, notes, created_at, updated_at.

const labEquipmentSchema = Joi.object({
  name:                Joi.string().min(1).max(255).required(),
  serial_number:       Joi.string().max(100).allow(null, ''),
  category:            Joi.string().max(100).allow(null, ''),
  next_calibration_at: Joi.date().iso().allow(null, ''),
  notes:               Joi.string().max(2000).allow(null, ''),
});

router.get('/equipment', async (req, res, next) => {
  try {
    const labId = await getLabId(req.user.id);
    if (!labId) return res.status(404).json({ error: 'Lab not found' });

    const { rows } = await pool.query(
      `SELECT * FROM lab_equipment WHERE lab_id = $1 ORDER BY name`,
      [labId]
    );
    res.json({ equipment: rows });
  } catch (err) { next(err); }
});

router.post('/equipment', async (req, res, next) => {
  try {
    const labId = await getLabId(req.user.id);
    if (!labId) return res.status(404).json({ error: 'Lab not found' });

    const { error, value } = labEquipmentSchema.validate(req.body, { abortEarly: false, stripUnknown: true });
    if (error) return res.status(400).json({ error: 'Validation failed', details: error.details.map(d => d.message) });
    const { rows: [eq] } = await pool.query(
      `INSERT INTO lab_equipment (lab_id, name, serial_number, category, next_calibration_at, notes)
       VALUES ($1, $2, $3, $4, $5, $6) RETURNING *`,
      [labId, value.name, value.serial_number || null, value.category || null,
       value.next_calibration_at || null, value.notes || null]
    );
    res.status(201).json({ equipment: eq });
  } catch (err) { next(err); }
});

router.put('/equipment/:id', async (req, res, next) => {
  try {
    const labId = await getLabId(req.user.id);
    if (!labId) return res.status(404).json({ error: 'Lab not found' });

    const { name, serial_number, category, next_calibration_at, notes } = req.body;
    const { rows: [eq] } = await pool.query(
      `UPDATE lab_equipment
       SET name                = COALESCE($3, name),
           serial_number       = COALESCE($4, serial_number),
           category            = COALESCE($5, category),
           next_calibration_at = COALESCE($6::timestamptz, next_calibration_at),
           notes               = COALESCE($7, notes)
       WHERE id = $1 AND lab_id = $2 RETURNING *`,
      [req.params.id, labId, name || null, serial_number || null, category || null,
       next_calibration_at || null, notes || null]
    );
    if (!eq) return res.status(404).json({ error: 'Equipment not found' });
    res.json({ equipment: eq });
  } catch (err) { next(err); }
});

router.delete('/equipment/:id', async (req, res, next) => {
  try {
    const labId = await getLabId(req.user.id);
    if (!labId) return res.status(404).json({ error: 'Lab not found' });

    const { rows: [eq] } = await pool.query(
      `DELETE FROM lab_equipment WHERE id = $1 AND lab_id = $2 RETURNING id`,
      [req.params.id, labId]
    );
    if (!eq) return res.status(404).json({ error: 'Equipment not found' });
    res.json({ deleted: true });
  } catch (err) { next(err); }
});

// calibration_logs real columns: id, equipment_id, performed_by, performed_at,
// result, pass, notes, created_at.
const calibrationSchema = Joi.object({
  performed_by:        Joi.string().uuid().allow(null, ''),
  performed_at:        Joi.date().iso().required(),
  result:              Joi.string().max(100).allow(null, ''),
  pass:                Joi.boolean().required(),
  notes:               Joi.string().max(2000).allow(null, ''),
  next_calibration_at: Joi.date().iso().allow(null, ''),
});

router.post('/equipment/:id/calibration-log', async (req, res, next) => {
  const client = await pool.connect();
  try {
    const labId = await getLabId(req.user.id);
    if (!labId) { client.release(); return res.status(404).json({ error: 'Lab not found' }); }

    const { error, value } = calibrationSchema.validate(req.body, { abortEarly: false, stripUnknown: true });
    if (error) { client.release(); return res.status(400).json({ error: 'Validation failed', details: error.details.map(d => d.message) }); }

    await client.query('BEGIN');

    const { rows: [eq] } = await client.query(
      `SELECT id FROM lab_equipment WHERE id = $1 AND lab_id = $2`,
      [req.params.id, labId]
    );
    if (!eq) { await client.query('ROLLBACK'); return res.status(404).json({ error: 'Equipment not found' }); }

    const { rows: [log] } = await client.query(
      `INSERT INTO calibration_logs (equipment_id, performed_by, performed_at, result, pass, notes)
       VALUES ($1, $2, $3, $4, $5, $6) RETURNING *`,
      [req.params.id, value.performed_by || null, value.performed_at,
       value.result || null, value.pass, value.notes || null]
    );

    await client.query(
      `UPDATE lab_equipment
       SET last_calibrated_at = $1,
           next_calibration_at = COALESCE($2::timestamptz, next_calibration_at)
       WHERE id = $3`,
      [value.performed_at, value.next_calibration_at || null, req.params.id]
    );

    await client.query('COMMIT');
    res.status(201).json({ log });
  } catch (err) {
    await client.query('ROLLBACK');
    next(err);
  } finally {
    client.release();
  }
});

// ─── QC RECORDS ───────────────────────────────────────────────────────────────

const qcSchema = Joi.object({
  test_name:       Joi.string().min(1).max(255).required(),
  control_lot:     Joi.string().max(100).allow(null, ''),
  target_value:    Joi.number().required(),
  actual_value:    Joi.number().required(),
  acceptable_min:  Joi.number().required(),
  acceptable_max:  Joi.number().required(),
  performed_at:    Joi.date().iso().required(),
  notes:           Joi.string().max(2000).allow(null, ''),
});

router.get('/qc-records', async (req, res, next) => {
  try {
    const labId = await getLabId(req.user.id);
    if (!labId) return res.status(404).json({ error: 'Lab not found' });

    const { page = 1, limit = 50 } = req.query;
    const offset = (parseInt(page) - 1) * parseInt(limit);

    const { rows } = await pool.query(
      `SELECT * FROM qc_records WHERE lab_id = $1 ORDER BY performed_at DESC LIMIT $2 OFFSET $3`,
      [labId, parseInt(limit), offset]
    );
    res.json({ qc_records: rows });
  } catch (err) { next(err); }
});

router.post('/qc-records', async (req, res, next) => {
  try {
    const labId = await getLabId(req.user.id);
    if (!labId) return res.status(404).json({ error: 'Lab not found' });

    const { error, value } = qcSchema.validate(req.body, { abortEarly: false, stripUnknown: true });
    if (error) return res.status(400).json({ error: 'Validation failed', details: error.details.map(d => d.message) });
    const pass = value.actual_value >= value.acceptable_min && value.actual_value <= value.acceptable_max;
    const { rows: [record] } = await pool.query(
      `INSERT INTO qc_records
         (lab_id, test_name, control_lot, target_value, actual_value, acceptable_min, acceptable_max, pass, performed_at, notes)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10) RETURNING *`,
      [labId, value.test_name, value.control_lot || null, value.target_value,
       value.actual_value, value.acceptable_min, value.acceptable_max, pass, value.performed_at, value.notes || null]
    );
    res.status(201).json({ qc_record: record });
  } catch (err) { next(err); }
});

// ─── SAMPLE BATCHES ───────────────────────────────────────────────────────────

router.get('/sample-batches', async (req, res, next) => {
  try {
    const labId = await getLabId(req.user.id);
    if (!labId) return res.status(404).json({ error: 'Lab not found' });

    const { page = 1, limit = 50 } = req.query;
    const offset = (parseInt(page) - 1) * parseInt(limit);

    const { rows } = await pool.query(
      `SELECT sb.*,
              (SELECT COUNT(*) FROM batch_samples bs WHERE bs.batch_id = sb.id) AS sample_count
       FROM sample_batches sb
       WHERE sb.lab_id = $1
       ORDER BY sb.created_at DESC
       LIMIT $2 OFFSET $3`,
      [labId, parseInt(limit), offset]
    );
    res.json({ sample_batches: rows });
  } catch (err) { next(err); }
});

router.post('/sample-batches', async (req, res, next) => {
  try {
    const labId = await getLabId(req.user.id);
    if (!labId) return res.status(404).json({ error: 'Lab not found' });

    const { batch_code } = req.body;
    if (!batch_code) return res.status(400).json({ error: 'batch_code required' });
    const { rows: [batch] } = await pool.query(
      `INSERT INTO sample_batches (lab_id, batch_code, status) VALUES ($1, $2, 'open') RETURNING *`,
      [labId, batch_code]
    );
    res.status(201).json({ sample_batch: batch });
  } catch (err) { next(err); }
});

router.put('/sample-batches/:id', async (req, res, next) => {
  try {
    const labId = await getLabId(req.user.id);
    if (!labId) return res.status(404).json({ error: 'Lab not found' });

    const { status } = req.body;
    const VALID = ['open', 'processing', 'complete'];
    if (!status || !VALID.includes(status)) {
      return res.status(400).json({ error: `status must be one of: ${VALID.join(', ')}` });
    }
    const { rows: [batch] } = await pool.query(
      `UPDATE sample_batches
       SET status       = $3,
           completed_at = CASE WHEN $4 THEN NOW() ELSE completed_at END
       WHERE id = $1 AND lab_id = $2 RETURNING *`,
      [req.params.id, labId, status, status === 'complete']
    );
    if (!batch) return res.status(404).json({ error: 'Batch not found' });
    res.json({ sample_batch: batch });
  } catch (err) { next(err); }
});

router.post('/sample-batches/:id/add-sample', async (req, res, next) => {
  try {
    const labId = await getLabId(req.user.id);
    if (!labId) return res.status(404).json({ error: 'Lab not found' });

    const { referral_id, sample_code, collected_at, notes } = req.body;
    if (!sample_code) return res.status(400).json({ error: 'sample_code required' });

    const { rows: [batch] } = await pool.query(
      `SELECT id FROM sample_batches WHERE id = $1 AND lab_id = $2`,
      [req.params.id, labId]
    );
    if (!batch) return res.status(404).json({ error: 'Batch not found' });

    const { rows: [sample] } = await pool.query(
      `INSERT INTO batch_samples (batch_id, referral_id, sample_code, collected_at, notes)
       VALUES ($1, $2, $3, $4, $5) RETURNING *`,
      [req.params.id, referral_id || null, sample_code, collected_at || null, notes || null]
    );
    res.status(201).json({ sample });
  } catch (err) { next(err); }
});

// ─── ANALYTICS: TAT ───────────────────────────────────────────────────────────
// referrals real columns: type (not referral_type), results_uploaded_at (no
// updated_at). to_lab_id stores labs.id, so scope by the resolved lab id.

router.get('/analytics/tat', async (req, res, next) => {
  try {
    const labId = await getLabId(req.user.id);
    if (!labId) return res.status(404).json({ error: 'Lab not found' });

    const { rows } = await pool.query(
      `SELECT
         type AS test_type,
         ROUND(AVG(EXTRACT(EPOCH FROM (results_uploaded_at - created_at)) / 3600)::numeric, 2) AS avg_hours,
         COUNT(*) AS count
       FROM referrals
       WHERE to_lab_id = $1 AND status = 'uploaded' AND results_uploaded_at IS NOT NULL
       GROUP BY type
       ORDER BY avg_hours DESC`,
      [labId]
    );
    res.json({ tat: rows });
  } catch (err) { next(err); }
});

module.exports = router;

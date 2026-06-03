'use strict';

const express = require('express');
const router = express.Router();
const Joi = require('joi');
const { pool } = require('../config/database');
const { authenticate, authorize } = require('../middleware/auth');
const { requirePremium } = require('../middleware/premium');

router.use(authenticate, authorize('staff'), requirePremium);

// ─── TASKS ────────────────────────────────────────────────────────────────────

const taskSchema = Joi.object({
  assigned_to: Joi.string().uuid().allow(null, ''),
  title:       Joi.string().min(1).max(255).required(),
  description: Joi.string().max(2000).allow(null, ''),
  priority:    Joi.string().valid('low', 'medium', 'high', 'urgent').default('medium'),
  due_date:    Joi.date().iso().allow(null, ''),
});

router.get('/tasks', async (req, res, next) => {
  try {
    const { rows } = await pool.query(
      `SELECT pt.*,
              ab.full_name AS assigned_by_name,
              at2.full_name AS assigned_to_name
       FROM pro_tasks pt
       LEFT JOIN users ab ON ab.id = pt.assigned_by
       LEFT JOIN users at2 ON at2.id = pt.assigned_to
       WHERE pt.assigned_by = $1 OR pt.assigned_to = $1
       ORDER BY pt.due_date NULLS LAST, pt.created_at`,
      [req.user.id]
    );
    res.json({ tasks: rows });
  } catch (err) { next(err); }
});

router.post('/tasks', async (req, res, next) => {
  try {
    const { error, value } = taskSchema.validate(req.body, { abortEarly: false, stripUnknown: true });
    if (error) return res.status(400).json({ error: 'Validation failed', details: error.details.map(d => d.message) });
    const { rows: [task] } = await pool.query(
      `INSERT INTO pro_tasks (assigned_by, assigned_to, title, description, priority, due_date)
       VALUES ($1, $2, $3, $4, $5, $6) RETURNING *`,
      [req.user.id, value.assigned_to || null, value.title,
       value.description || null, value.priority, value.due_date || null]
    );
    res.status(201).json({ task });
  } catch (err) { next(err); }
});

router.put('/tasks/:id', async (req, res, next) => {
  try {
    const { title, description, priority, due_date, assigned_to } = req.body;
    const { rows: [task] } = await pool.query(
      `UPDATE pro_tasks
       SET title       = COALESCE($3, title),
           description = COALESCE($4, description),
           priority    = COALESCE($5, priority),
           due_date    = COALESCE($6::date, due_date),
           assigned_to = COALESCE($7::uuid, assigned_to)
       WHERE id = $1 AND assigned_by = $2 RETURNING *`,
      [req.params.id, req.user.id, title || null, description || null,
       priority || null, due_date || null, assigned_to || null]
    );
    if (!task) return res.status(404).json({ error: 'Task not found' });
    res.json({ task });
  } catch (err) { next(err); }
});

router.put('/tasks/:id/status', async (req, res, next) => {
  try {
    const { status } = req.body;
    const VALID = ['open', 'in_progress', 'done'];
    if (!status || !VALID.includes(status)) {
      return res.status(400).json({ error: `status must be one of: ${VALID.join(', ')}` });
    }
    const { rows: [task] } = await pool.query(
      `UPDATE pro_tasks SET status = $3
       WHERE id = $1 AND (assigned_by = $2 OR assigned_to = $2)
       RETURNING *`,
      [req.params.id, req.user.id, status]
    );
    if (!task) return res.status(404).json({ error: 'Task not found' });
    res.json({ task });
  } catch (err) { next(err); }
});

router.delete('/tasks/:id', async (req, res, next) => {
  try {
    const { rows: [task] } = await pool.query(
      `DELETE FROM pro_tasks WHERE id = $1 AND assigned_by = $2 RETURNING id`,
      [req.params.id, req.user.id]
    );
    if (!task) return res.status(404).json({ error: 'Task not found' });
    res.json({ deleted: true });
  } catch (err) { next(err); }
});

// ─── MY SHIFTS ────────────────────────────────────────────────────────────────

router.get('/my-shifts', async (req, res, next) => {
  try {
    const { rows } = await pool.query(
      `SELECT ss.*, hd.name AS department_name
       FROM shift_schedules ss
       LEFT JOIN hospital_departments hd ON hd.id = ss.department_id
       WHERE ss.staff_id = $1
       ORDER BY ss.shift_date DESC
       LIMIT 50`,
      [req.user.id]
    );
    res.json({ shifts: rows });
  } catch (err) { next(err); }
});

// ─── ANALYTICS: PERFORMANCE ───────────────────────────────────────────────────

router.get('/analytics/performance', async (req, res, next) => {
  try {
    const { rows: statusRows } = await pool.query(
      `SELECT status, COUNT(*) AS count
       FROM pro_tasks
       WHERE assigned_to = $1
       GROUP BY status`,
      [req.user.id]
    );

    const total = statusRows.reduce((sum, r) => sum + parseInt(r.count), 0);
    const doneRow = statusRows.find(r => r.status === 'done');
    const done = doneRow ? parseInt(doneRow.count) : 0;
    const completion_rate = total > 0 ? Math.round((done / total) * 100) : 0;

    res.json({ by_status: statusRows, total, done, completion_rate });
  } catch (err) { next(err); }
});

module.exports = router;

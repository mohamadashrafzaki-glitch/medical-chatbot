// backend/routes/crm.routes.js
const express = require('express');
const router = express.Router();
const multer = require('multer');
const { parse } = require('csv-parse/sync');
const { pool } = require('../config/database');
const { authenticate, authorize } = require('../middleware/auth');
const { validate, schemas } = require('../middleware/validation');
const { requirePremium } = require('../middleware/premium');
const { logAudit } = require('../middleware/audit');

const CRM_ROLES = ['doctor', 'lab', 'pharmacy', 'hospital'];
const AUTO_TASKS = {
  needs_followup:  'Schedule follow-up appointment',
  lapsed:          'Re-engage patient',
  refill_due:      'Call patient re: refill',
  awaiting_sample: 'Chase sample collection',
};

const upload = multer({
  storage: multer.memoryStorage(),
  limits: { fileSize: 5 * 1024 * 1024 },
  fileFilter: (req, file, cb) => {
    if (file.mimetype === 'text/csv' || file.originalname.endsWith('.csv')) cb(null, true);
    else cb(new Error('CSV files only'));
  },
});

router.use(authenticate);
router.use(authorize(...CRM_ROLES));
router.use(requirePremium);

// ─── CONTACTS ────────────────────────────────────────────────────────────────

router.get('/contacts', async (req, res, next) => {
  try {
    const { stage, tags, search, source, limit = 50, offset = 0 } = req.query;
    const params = [req.user.id];
    let where = `WHERE owner_id = $1 AND deleted_at IS NULL`;
    if (stage)  { params.push(stage);  where += ` AND pipeline_stage = $${params.length}`; }
    if (source) { params.push(source); where += ` AND source = $${params.length}`; }
    if (tags) {
      const tagArr = tags.split(',').map(t => t.trim()).filter(Boolean);
      params.push(tagArr);
      where += ` AND tags @> $${params.length}`;
    }
    if (search) {
      params.push(`%${search}%`);
      where += ` AND (full_name ILIKE $${params.length} OR phone ILIKE $${params.length} OR email ILIKE $${params.length})`;
    }
    const countParams = [...params];
    params.push(parseInt(limit), parseInt(offset));
    const { rows } = await pool.query(
      `SELECT id, full_name, phone, email, pipeline_stage, tags, source, app_user_id,
              stage_updated_at, created_at,
              (SELECT MAX(logged_at) FROM crm_interactions WHERE contact_id = crm_contacts.id) AS last_activity
       FROM crm_contacts ${where}
       ORDER BY created_at DESC
       LIMIT $${params.length - 1} OFFSET $${params.length}`,
      params
    );
    const { rows: [{ count }] } = await pool.query(
      `SELECT COUNT(*) FROM crm_contacts ${where}`,
      countParams
    );
    res.json({ contacts: rows, total: parseInt(count) });
  } catch (err) { next(err); }
});

router.post('/contacts', validate(schemas.crmContact), async (req, res, next) => {
  try {
    const { full_name, phone, email, pipeline_stage, tags = [], notes, app_user_id } = req.body;
    if (!full_name) return res.status(400).json({ error: 'full_name required' });

    let stage = pipeline_stage;
    if (!stage) {
      const { rows: [first] } = await pool.query(
        `SELECT stage_key FROM crm_pipeline_stages WHERE role = $1 ORDER BY position LIMIT 1`,
        [req.user.role]
      );
      stage = first?.stage_key;
      if (!stage) return res.status(500).json({ error: 'No pipeline stages configured' });
    }

    const { rows: [stageRow] } = await pool.query(
      `SELECT stage_key FROM crm_pipeline_stages WHERE role = $1 AND stage_key = $2`,
      [req.user.role, stage]
    );
    if (!stageRow) return res.status(400).json({ error: 'Invalid pipeline_stage for your role' });

    if (phone || email) {
      const dupCheck = await pool.query(
        `SELECT id FROM crm_contacts WHERE owner_id = $1 AND deleted_at IS NULL
         AND (($2::text IS NOT NULL AND phone = $2) OR ($3::text IS NOT NULL AND email = $3)) LIMIT 1`,
        [req.user.id, phone || null, email || null]
      );
      if (dupCheck.rows.length > 0) {
        return res.status(409).json({ error: 'Duplicate contact', existing_id: dupCheck.rows[0].id });
      }
    }

    const { rows: [contact] } = await pool.query(
      `INSERT INTO crm_contacts (owner_id, owner_role, pipeline_stage, full_name, phone, email,
                                  app_user_id, tags, notes, source)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, 'manual')
       RETURNING *`,
      [req.user.id, req.user.role, stage, full_name, phone || null, email || null,
       app_user_id || null, tags, notes || null]
    );
    await logAudit(req, 'crm_contact_create', { contact_id: contact.id });
    res.status(201).json({ contact });
  } catch (err) { next(err); }
});

router.get('/contacts/link-search', async (req, res, next) => {
  try {
    const { q } = req.query;
    if (!q || q.length < 2) return res.json({ users: [] });
    // F-063: users table has no full_name column; derive it from user_profiles via JOIN
    const { rows } = await pool.query(
      `SELECT u.id,
              CONCAT(p.first_name, ' ', p.last_name) AS full_name,
              u.email,
              p.phone
       FROM users u
       LEFT JOIN user_profiles p ON p.user_id = u.id
       WHERE u.role = 'patient'
         AND (CONCAT(p.first_name, ' ', p.last_name) ILIKE $1
              OR p.phone ILIKE $1
              OR u.email ILIKE $1)
       LIMIT 20`,
      [`%${q}%`]
    );
    res.json({ users: rows });
  } catch (err) { next(err); }
});

router.get('/contacts/:id', async (req, res, next) => {
  try {
    const { rows: [contact] } = await pool.query(
      `SELECT * FROM crm_contacts WHERE id = $1 AND owner_id = $2 AND deleted_at IS NULL`,
      [req.params.id, req.user.id]
    );
    if (!contact) return res.status(404).json({ error: 'Not found' });

    const [{ rows: interactions }, { rows: tasks }] = await Promise.all([
      pool.query(
        `SELECT * FROM crm_interactions WHERE contact_id = $1 ORDER BY logged_at DESC LIMIT 50`,
        [req.params.id]
      ),
      pool.query(
        `SELECT * FROM crm_tasks WHERE contact_id = $1 AND done = false ORDER BY due_at NULLS LAST`,
        [req.params.id]
      ),
    ]);
    res.json({ contact, interactions, tasks });
  } catch (err) { next(err); }
});

router.put('/contacts/:id', async (req, res, next) => {
  try {
    const { rows: [existing] } = await pool.query(
      `SELECT id FROM crm_contacts WHERE id = $1 AND owner_id = $2 AND deleted_at IS NULL`,
      [req.params.id, req.user.id]
    );
    if (!existing) return res.status(404).json({ error: 'Not found' });

    const { full_name, phone, email, tags, notes, app_user_id } = req.body;
    const { rows: [contact] } = await pool.query(
      `UPDATE crm_contacts
       SET full_name   = COALESCE($3, full_name),
           phone       = COALESCE($4, phone),
           email       = COALESCE($5, email),
           tags        = COALESCE($6, tags),
           notes       = COALESCE($7, notes),
           app_user_id = COALESCE($8, app_user_id)
       WHERE id = $1 AND owner_id = $2
       RETURNING *`,
      [req.params.id, req.user.id, full_name, phone, email, tags, notes, app_user_id]
    );
    await logAudit(req, 'crm_contact_update', { contact_id: contact.id });
    res.json({ contact });
  } catch (err) { next(err); }
});

router.delete('/contacts/:id', async (req, res, next) => {
  try {
    const { rows: [contact] } = await pool.query(
      `UPDATE crm_contacts SET deleted_at = NOW()
       WHERE id = $1 AND owner_id = $2 AND deleted_at IS NULL
       RETURNING id`,
      [req.params.id, req.user.id]
    );
    if (!contact) return res.status(404).json({ error: 'Not found' });
    await logAudit(req, 'crm_contact_delete', { contact_id: contact.id });
    res.json({ deleted: true });
  } catch (err) { next(err); }
});

// ─── STAGE MOVE ──────────────────────────────────────────────────────────────

router.put('/contacts/:id/stage', async (req, res, next) => {
  const client = await pool.connect();
  try {
    const { stage_key } = req.body;
    if (!stage_key) return res.status(400).json({ error: 'stage_key required' });

    await client.query('BEGIN');

    const { rows: [contact] } = await client.query(
      `SELECT id, owner_role FROM crm_contacts
       WHERE id = $1 AND owner_id = $2 AND deleted_at IS NULL FOR UPDATE`,
      [req.params.id, req.user.id]
    );
    if (!contact) {
      await client.query('ROLLBACK');
      return res.status(404).json({ error: 'Not found' });
    }

    const { rows: [stageRow] } = await client.query(
      `SELECT stage_key FROM crm_pipeline_stages WHERE role = $1 AND stage_key = $2`,
      [contact.owner_role, stage_key]
    );
    if (!stageRow) {
      await client.query('ROLLBACK');
      return res.status(400).json({ error: 'Invalid stage_key for role' });
    }

    const { rows: [updated] } = await client.query(
      `UPDATE crm_contacts SET pipeline_stage = $1, stage_updated_at = NOW()
       WHERE id = $2 RETURNING *`,
      [stage_key, req.params.id]
    );

    let auto_task = null;
    const autoTitle = AUTO_TASKS[stage_key];
    if (autoTitle) {
      const { rows: [task] } = await client.query(
        `INSERT INTO crm_tasks (contact_id, owner_id, title, due_at, priority, auto_created)
         VALUES ($1, $2, $3, NOW() + INTERVAL '3 days', 'high', true)
         RETURNING *`,
        [req.params.id, req.user.id, autoTitle]
      );
      auto_task = task;
    }

    await client.query('COMMIT');
    await logAudit(req, 'crm_stage_move', { contact_id: updated.id, stage_key });
    res.json({ contact: updated, auto_task });
  } catch (err) {
    await client.query('ROLLBACK');
    next(err);
  } finally {
    client.release();
  }
});

// ─── CSV IMPORT ───────────────────────────────────────────────────────────────

router.post('/contacts/import', upload.single('file'), async (req, res, next) => {
  try {
    if (!req.file) return res.status(400).json({ error: 'CSV file required' });

    const sanitize = (v) => {
      if (!v) return null;
      const s = String(v).trim();
      return s.replace(/^[=+\-@]+/, '');
    };

    const { rows: [firstStage] } = await pool.query(
      `SELECT stage_key FROM crm_pipeline_stages WHERE role = $1 ORDER BY position LIMIT 1`,
      [req.user.role]
    );
    const defaultStage = firstStage?.stage_key;

    let records;
    try {
      records = parse(req.file.buffer.toString('utf8'), {
        columns: true,
        trim: true,
        skip_empty_lines: true,
      });
    } catch (parseErr) {
      return res.status(400).json({ error: 'Invalid CSV format', detail: parseErr.message });
    }

    if (records.length > 500) {
      return res.status(400).json({ error: 'File exceeds 500 row limit' });
    }

    const errors = [];
    let imported = 0;
    let skipped = 0;

    for (let i = 0; i < records.length; i++) {
      const r = records[i];
      const name = sanitize(r.full_name || r.name);
      const phone = sanitize(r.phone);
      const email = sanitize(r.email);

      if (!name && !phone) {
        errors.push({ row: i + 1, reason: 'missing full_name and phone' });
        if (errors.length > 10) break;
        continue;
      }

      try {
        const result = await pool.query(
          `INSERT INTO crm_contacts (owner_id, owner_role, pipeline_stage, full_name, phone, email, source)
           VALUES ($1, $2, $3, $4, $5, $6, 'csv_import')
           ON CONFLICT DO NOTHING`,
          [req.user.id, req.user.role, defaultStage, name || 'Unknown', phone, email]
        );
        if (result.rowCount > 0) imported++;
        else skipped++;
      } catch (e) {
        errors.push({ row: i + 1, reason: e.message });
      }
    }

    res.json({ imported, skipped, errors });
  } catch (err) { next(err); }
});

// ─── INTERACTIONS ─────────────────────────────────────────────────────────────

router.get('/contacts/:id/interactions', async (req, res, next) => {
  try {
    const { rows: [c] } = await pool.query(
      `SELECT id FROM crm_contacts WHERE id = $1 AND owner_id = $2 AND deleted_at IS NULL`,
      [req.params.id, req.user.id]
    );
    if (!c) return res.status(404).json({ error: 'Not found' });
    // F-062: paginate interactions to avoid unbounded result sets
    const limit  = Math.min(Math.max(parseInt(req.query.limit)  || 50, 1), 200);
    const offset = Math.max(parseInt(req.query.offset) || 0, 0);
    const { rows } = await pool.query(
      `SELECT i.*, u.full_name AS logged_by_name
       FROM crm_interactions i
       LEFT JOIN users u ON u.id = i.logged_by
       WHERE i.contact_id = $1 ORDER BY i.logged_at DESC
       LIMIT $2 OFFSET $3`,
      [req.params.id, limit, offset]
    );
    const { rows: [{ count }] } = await pool.query(
      `SELECT COUNT(*) FROM crm_interactions WHERE contact_id = $1`,
      [req.params.id]
    );
    res.json({ interactions: rows, total: parseInt(count), limit, offset });
  } catch (err) { next(err); }
});

router.post('/contacts/:id/interactions', validate(schemas.crmInteraction), async (req, res, next) => {
  try {
    const { rows: [c] } = await pool.query(
      `SELECT id FROM crm_contacts WHERE id = $1 AND owner_id = $2 AND deleted_at IS NULL`,
      [req.params.id, req.user.id]
    );
    if (!c) return res.status(404).json({ error: 'Not found' });

    const { type, notes, metadata = {} } = req.body;
    const VALID_TYPES = ['call', 'message', 'visit', 'note', 'revenue'];
    if (!type || !VALID_TYPES.includes(type)) {
      return res.status(400).json({ error: `type must be one of: ${VALID_TYPES.join(', ')}` });
    }
    const { rows: [interaction] } = await pool.query(
      `INSERT INTO crm_interactions (contact_id, type, metadata, notes, logged_by)
       VALUES ($1, $2, $3, $4, $5) RETURNING *`,
      [req.params.id, type, metadata, notes || null, req.user.id]
    );
    res.status(201).json({ interaction });
  } catch (err) { next(err); }
});

// ─── TASKS ────────────────────────────────────────────────────────────────────

router.get('/tasks', async (req, res, next) => {
  try {
    const { done, priority, due_from, due_to } = req.query;
    const params = [req.user.id];
    let where = `WHERE t.owner_id = $1`;
    if (done !== undefined) { params.push(done === 'true'); where += ` AND t.done = $${params.length}`; }
    if (priority) { params.push(priority); where += ` AND t.priority = $${params.length}`; }
    if (due_from) { params.push(due_from); where += ` AND t.due_at >= $${params.length}`; }
    if (due_to)   { params.push(due_to);   where += ` AND t.due_at <= $${params.length}`; }
    const { rows } = await pool.query(
      `SELECT t.*, c.full_name AS contact_name
       FROM crm_tasks t
       JOIN crm_contacts c ON c.id = t.contact_id
       ${where}
       ORDER BY t.due_at NULLS LAST, t.created_at DESC`,
      params
    );
    res.json({ tasks: rows });
  } catch (err) { next(err); }
});

router.post('/tasks', validate(schemas.crmTask), async (req, res, next) => {
  try {
    const { contact_id, title, due_at, priority = 'medium' } = req.body;
    if (!contact_id || !title) return res.status(400).json({ error: 'contact_id and title required' });
    const { rows: [c] } = await pool.query(
      `SELECT id FROM crm_contacts WHERE id = $1 AND owner_id = $2 AND deleted_at IS NULL`,
      [contact_id, req.user.id]
    );
    if (!c) return res.status(404).json({ error: 'Contact not found' });
    const { rows: [task] } = await pool.query(
      `INSERT INTO crm_tasks (contact_id, owner_id, title, due_at, priority)
       VALUES ($1, $2, $3, $4, $5) RETURNING *`,
      [contact_id, req.user.id, title, due_at || null, priority]
    );
    res.status(201).json({ task });
  } catch (err) { next(err); }
});

router.put('/tasks/:id', validate(schemas.crmTaskUpdate), async (req, res, next) => {
  try {
    const { title, due_at, priority, done } = req.body;
    const { rows: [task] } = await pool.query(
      `UPDATE crm_tasks
       SET title    = COALESCE($3, title),
           due_at   = COALESCE($4::timestamptz, due_at),
           priority = COALESCE($5, priority),
           done     = COALESCE($6, done)
       WHERE id = $1 AND owner_id = $2
       RETURNING *`,
      [req.params.id, req.user.id, title || null, due_at || null, priority || null, done !== undefined ? done : null]
    );
    if (!task) return res.status(404).json({ error: 'Not found' });
    res.json({ task });
  } catch (err) { next(err); }
});

router.delete('/tasks/:id', async (req, res, next) => {
  try {
    const { rows: [task] } = await pool.query(
      `DELETE FROM crm_tasks WHERE id = $1 AND owner_id = $2 RETURNING id`,
      [req.params.id, req.user.id]
    );
    if (!task) return res.status(404).json({ error: 'Not found' });
    res.json({ deleted: true });
  } catch (err) { next(err); }
});

// ─── PIPELINE STAGES CONFIG ───────────────────────────────────────────────────

router.get('/stages', async (req, res, next) => {
  try {
    const { rows } = await pool.query(
      `SELECT * FROM crm_pipeline_stages WHERE role = $1 ORDER BY position`,
      [req.user.role]
    );
    res.json({ stages: rows });
  } catch (err) { next(err); }
});

router.put('/stages/:id', async (req, res, next) => {
  try {
    const { label, position, color } = req.body;
    const { rows: [stage] } = await pool.query(
      `UPDATE crm_pipeline_stages
       SET label    = COALESCE($3, label),
           position = COALESCE($4, position),
           color    = COALESCE($5, color)
       WHERE id = $1 AND role = $2
       RETURNING *`,
      [req.params.id, req.user.role, label || null, position || null, color || null]
    );
    if (!stage) return res.status(404).json({ error: 'Not found' });
    res.json({ stage });
  } catch (err) { next(err); }
});

// ─── ANALYTICS ────────────────────────────────────────────────────────────────

router.get('/analytics', async (req, res, next) => {
  try {
    const days = Math.min(Math.max(parseInt(req.query.days) || 30, 1), 365);
    const uid = req.user.id;

    const [stageDist, taskStats, interactionStats, revenue, avgDays] = await Promise.all([
      pool.query(
        `SELECT pipeline_stage, COUNT(*) AS count
         FROM crm_contacts WHERE owner_id = $1 AND deleted_at IS NULL
         GROUP BY pipeline_stage`,
        [uid]
      ),
      pool.query(
        `SELECT
           COUNT(*) FILTER (WHERE done = true) AS done_count,
           COUNT(*) AS total_count
         FROM crm_tasks WHERE owner_id = $1`,
        [uid]
      ),
      pool.query(
        `SELECT type, COUNT(*) AS count
         FROM crm_interactions i
         JOIN crm_contacts c ON c.id = i.contact_id
         WHERE c.owner_id = $1 AND i.logged_at >= NOW() - ($2 || ' days')::INTERVAL
         GROUP BY type`,
        [uid, days]
      ),
      pool.query(
        `SELECT COALESCE(SUM((i.metadata->>'amount')::numeric), 0) AS total
         FROM crm_interactions i
         JOIN crm_contacts c ON c.id = i.contact_id
         WHERE c.owner_id = $1 AND i.type = 'revenue'
           AND i.logged_at >= NOW() - ($2 || ' days')::INTERVAL`,
        [uid, days]
      ),
      pool.query(
        `SELECT pipeline_stage,
                ROUND(AVG(EXTRACT(EPOCH FROM (COALESCE(deleted_at, NOW()) - stage_updated_at)) / 86400), 1) AS avg_days
         FROM crm_contacts WHERE owner_id = $1 AND deleted_at IS NULL
         GROUP BY pipeline_stage`,
        [uid]
      ),
    ]);

    res.json({
      stage_distribution: stageDist.rows,
      avg_days_per_stage: avgDays.rows,
      task_completion: {
        done: parseInt(taskStats.rows[0].done_count),
        total: parseInt(taskStats.rows[0].total_count),
        rate: parseInt(taskStats.rows[0].total_count) > 0
          ? Math.round((parseInt(taskStats.rows[0].done_count) / parseInt(taskStats.rows[0].total_count)) * 100)
          : 0,
      },
      interactions_by_type: interactionStats.rows,
      revenue_total: parseFloat(revenue.rows[0].total),
      period_days: days,
    });
  } catch (err) { next(err); }
});

module.exports = router;

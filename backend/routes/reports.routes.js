const router = require('express').Router();
const { query } = require('../config/database');
const { authenticate, authorize } = require('../middleware/auth');
const { validate, schemas } = require('../middleware/validation');
const { sendPushToUser } = require('../utils/fcm');
const axios = require('axios');

router.use(authenticate);

// GET /api/reports
router.get('/', async (req, res, next) => {
  try {
    const limit = Math.min(parseInt(req.query.limit) || 50, 200);
    const offset = parseInt(req.query.offset) || 0;
    let result;
    if (req.user.role === 'patient') {
      result = await query(
        `SELECT r.*, json_agg(DISTINCT rm.medication_info) FILTER (WHERE rm.id IS NOT NULL) as medications,
                json_agg(DISTINCT jsonb_build_object('id', ra.id, 'name', ra.file_name, 'type', ra.file_type, 'url', ra.file_url)) FILTER (WHERE ra.id IS NOT NULL) as attachments
         FROM reports r LEFT JOIN report_medications rm ON rm.report_id = r.id
         LEFT JOIN report_attachments ra ON ra.report_id = r.id
         WHERE r.patient_id = $1 GROUP BY r.id ORDER BY r.report_date DESC LIMIT $2 OFFSET $3`,
        [req.user.id, limit, offset]
      );
    } else {
      const doc = await query('SELECT id FROM doctors WHERE user_id = $1', [req.user.id]);
      if (doc.rows.length === 0) return res.status(403).json({ error: 'Not a doctor' });
      result = await query(
        `SELECT r.*, pp.first_name, pp.last_name FROM reports r
         JOIN user_profiles pp ON pp.user_id = r.patient_id WHERE r.doctor_id = $1 ORDER BY r.report_date DESC LIMIT $2 OFFSET $3`,
        [doc.rows[0].id, limit, offset]
      );
    }
    res.json(result.rows);
  } catch (err) { next(err); }
});

// POST /api/reports/upload
router.post('/upload', authorize('patient', 'doctor'), async (req, res, next) => {
  try {
    const { title, reportDate, symptoms, diagnosis, doctorName, location } = req.body;
    let patientId;
    if (req.user.role === 'patient') {
      patientId = req.user.id;
    } else {
      patientId = req.body.patientId;
      if (!patientId) return res.status(400).json({ error: 'patientId is required' });
      const pt = await query('SELECT id FROM users WHERE id = $1 AND role = $2', [patientId, 'patient']);
      if (pt.rows.length === 0) return res.status(404).json({ error: 'Patient not found' });
    }

    const result = await query(
      `INSERT INTO reports (patient_id, title, report_date, doctor_name, location, symptoms, diagnosis)
       VALUES ($1,$2,$3,$4,$5,$6,$7) RETURNING *`,
      [patientId, title, reportDate, doctorName, location, symptoms, diagnosis]
    );
    res.status(201).json(result.rows[0]);
  } catch (err) { next(err); }
});

// ─── Prescriptions — must be before /:id to avoid route shadowing ─────────────

// POST /api/reports/prescriptions (doctor creates prescription)
router.post('/prescriptions', authorize('doctor'), validate(schemas.prescription), async (req, res, next) => {
  try {
    const { patientId, diagnosis, symptoms, medications } = req.body;
    const doc = await query(
      `SELECT d.id, p.first_name, p.last_name
       FROM doctors d JOIN user_profiles p ON p.user_id = d.user_id
       WHERE d.user_id = $1`,
      [req.user.id]
    );
    if (doc.rows.length === 0) return res.status(403).json({ error: 'Not a doctor' });

    const patient = await query('SELECT id FROM users WHERE id = $1 AND role = $2', [patientId, 'patient']);
    if (patient.rows.length === 0) return res.status(404).json({ error: 'Patient not found' });

    const rx = await query(
      `INSERT INTO prescriptions (patient_id, doctor_id, diagnosis, symptoms)
       VALUES ($1, $2, $3, $4) RETURNING *`,
      [patientId, doc.rows[0].id, diagnosis, symptoms || null]
    );

    const doctorName = `Dr. ${doc.rows[0].first_name || ''} ${doc.rows[0].last_name || ''}`.trim();

    // TODO batch insert — left as per-row: each iteration does a conditional
    // dedup SELECT/INSERT into medications, so a flat multi-row insert would
    // change semantics. Bounded by Joi .max() on medications.
    for (const med of medications) {
      await query(
        `INSERT INTO prescription_items (prescription_id, medication_name, dosage, frequency, duration, instructions)
         VALUES ($1, $2, $3, $4, $5, $6)`,
        [rx.rows[0].id, med.name, med.dosage || null, med.frequency || null, med.duration || null, med.instructions || null]
      );

      // Auto-add to the patient's medication tracker if not already present.
      // stock_doses = 0, total_doses = 0 flags it as "prescribed, not yet filled".
      const existing = await query(
        `SELECT id FROM medications WHERE patient_id = $1 AND LOWER(name) = LOWER($2)`,
        [patientId, med.name]
      );
      if (existing.rows.length === 0) {
        await query(
          `INSERT INTO medications (patient_id, name, dosage, frequency, prescribing_doctor, stock_doses, total_doses)
           VALUES ($1, $2, $3, $4, $5, 0, 0)`,
          [patientId, med.name, med.dosage || null, med.frequency || null, doctorName]
        );
      }
    }

    // Patient timeline event — same style as complete-visit dispatcher
    // (appointments.routes.js). Without this row the prescription never
    // appears in the medical_histories-backed timeline.
    const medSummary = medications.map(m => m.name).join(', ');
    await query(
      `INSERT INTO medical_histories (patient_id, event_type, event_date, doctor_name, diagnosis, notes)
       VALUES ($1, 'prescription', CURRENT_DATE, $2, $3, $4)`,
      [patientId, doctorName, diagnosis || null, medSummary || null]
    );

    await query(
      `INSERT INTO notifications (user_id, type, title, message, icon_name, bg_class, color_class)
       VALUES ($1, 'medication', 'New Prescription', 'Your doctor has issued a new prescription. Check your medications.', 'Pill', 'bg-green-100', 'text-green-800')`,
      [patientId]
    );
    sendPushToUser(patientId, 'New Prescription', 'Your doctor has issued a new prescription.').catch(() => {});

    res.status(201).json(rx.rows[0]);
  } catch (err) { next(err); }
});

// GET /api/reports/prescriptions
router.get('/prescriptions', async (req, res, next) => {
  try {
    const limit = Math.min(parseInt(req.query.limit) || 50, 200);
    const offset = parseInt(req.query.offset) || 0;
    let result;
    if (req.user.role === 'patient') {
      result = await query(
        `SELECT pr.*, dp.first_name AS doctor_first, dp.last_name AS doctor_last, d.specialization,
                json_agg(pi.*) FILTER (WHERE pi.id IS NOT NULL) AS items
         FROM prescriptions pr
         JOIN doctors d ON d.id = pr.doctor_id
         JOIN user_profiles dp ON dp.user_id = d.user_id
         LEFT JOIN prescription_items pi ON pi.prescription_id = pr.id
         WHERE pr.patient_id = $1
         GROUP BY pr.id, dp.first_name, dp.last_name, d.specialization
         ORDER BY pr.prescribed_at DESC LIMIT $2 OFFSET $3`,
        [req.user.id, limit, offset]
      );
    } else if (req.user.role === 'doctor') {
      const doc = await query('SELECT id FROM doctors WHERE user_id = $1', [req.user.id]);
      if (doc.rows.length === 0) return res.status(403).json({ error: 'Not a doctor' });
      result = await query(
        `SELECT pr.*, pp.first_name AS patient_first, pp.last_name AS patient_last,
                json_agg(pi.*) FILTER (WHERE pi.id IS NOT NULL) AS items
         FROM prescriptions pr
         JOIN user_profiles pp ON pp.user_id = pr.patient_id
         LEFT JOIN prescription_items pi ON pi.prescription_id = pr.id
         WHERE pr.doctor_id = $1
         GROUP BY pr.id, pp.first_name, pp.last_name
         ORDER BY pr.prescribed_at DESC LIMIT $2 OFFSET $3`,
        [doc.rows[0].id, limit, offset]
      );
    } else {
      return res.status(403).json({ error: 'Access denied' });
    }
    res.json(result.rows);
  } catch (err) { next(err); }
});

// GET /api/reports/:id — must be after all named sub-routes (/prescriptions, /upload)
router.get('/:id', async (req, res, next) => {
  try {
    // Ownership check: patients see their own reports; doctors see reports they created.
    let ownerClause;
    let params;
    if (req.user.role === 'patient') {
      ownerClause = 'AND r.patient_id = $2';
      params = [req.params.id, req.user.id];
    } else if (req.user.role === 'doctor') {
      const doc = await query('SELECT id FROM doctors WHERE user_id = $1', [req.user.id]);
      if (doc.rows.length === 0) return res.status(403).json({ error: 'Not a doctor' });
      ownerClause = 'AND r.doctor_id = $2';
      params = [req.params.id, doc.rows[0].id];
    } else if (req.user.role === 'admin') {
      ownerClause = '';
      params = [req.params.id];
    } else {
      return res.status(403).json({ error: 'Access denied' });
    }
    const result = await query(
      `SELECT r.*, json_agg(DISTINCT rm.medication_info) FILTER (WHERE rm.id IS NOT NULL) as medications,
              json_agg(DISTINCT jsonb_build_object('id', ra.id, 'name', ra.file_name, 'type', ra.file_type, 'url', ra.file_url)) FILTER (WHERE ra.id IS NOT NULL) as attachments
       FROM reports r LEFT JOIN report_medications rm ON rm.report_id = r.id
       LEFT JOIN report_attachments ra ON ra.report_id = r.id
       WHERE r.id = $1 ${ownerClause} GROUP BY r.id`,
      params
    );
    if (result.rows.length === 0) return res.status(404).json({ error: 'Report not found' });
    res.json(result.rows[0]);
  } catch (err) { next(err); }
});

const _ALLOWED_EXTS = new Set(['.pdf', '.jpg', '.jpeg', '.png', '.gif', '.dcm', '.txt', '.csv']);

// POST /api/reports/:id/attachments - Upload file via Python file service
router.post('/:id/attachments', authorize('patient', 'doctor'), async (req, res, next) => {
  try {
    const { fileName, fileType, fileData } = req.body;

    const ext = require('path').extname(fileName || '').toLowerCase();
    if (!ext || !_ALLOWED_EXTS.has(ext)) {
      return res.status(400).json({ error: 'File type not allowed' });
    }

    // Ownership check (IDOR guard): the report must belong to the caller —
    // either the patient who owns it, or the doctor who created it.
    let ownerClause;
    let ownerParams;
    if (req.user.role === 'patient') {
      ownerClause = 'AND patient_id = $2';
      ownerParams = [req.params.id, req.user.id];
    } else {
      const doc = await query('SELECT id FROM doctors WHERE user_id = $1', [req.user.id]);
      if (doc.rows.length === 0) return res.status(403).json({ error: 'Not a doctor' });
      ownerClause = 'AND doctor_id = $2';
      ownerParams = [req.params.id, doc.rows[0].id];
    }
    const owns = await query(`SELECT id FROM reports WHERE id = $1 ${ownerClause}`, ownerParams);
    if (owns.rows.length === 0) return res.status(404).json({ error: 'Report not found' });

    const fileServiceUrl = process.env.FILE_SERVICE_URL || 'http://file-service:8000';
    const response = await axios.post(`${fileServiceUrl}/upload`, {
      file_name: fileName,
      file_data: fileData,
      user_id: req.user.id
    }, {
      headers: { 'X-Internal-Secret': process.env.INTERNAL_SECRET }
    });

    const { file_url, encryption_key_id } = response.data;

    await query(
      `INSERT INTO report_attachments (report_id, file_name, file_type, file_url, encryption_key_id, uploaded_by)
       VALUES ($1,$2,$3,$4,$5,$6)`,
      [req.params.id, fileName, fileType, file_url, encryption_key_id, req.user.id]
    );

    res.status(201).json({ message: 'Attachment uploaded', fileUrl: file_url });
  } catch (err) { next(err); }
});

module.exports = router;

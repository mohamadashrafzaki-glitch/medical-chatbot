const router = require('express').Router();
const { query } = require('../config/database');
const { authenticate, authorize } = require('../middleware/auth');
const { auditLog } = require('../middleware/audit');
const axios = require('axios');

router.use(authenticate);

// GET /api/reports
router.get('/', auditLog('view', 'reports'), async (req, res, next) => {
  try {
    let result;
    if (req.user.role === 'patient') {
      result = await query(
        `SELECT r.*, json_agg(DISTINCT rm.medication_info) FILTER (WHERE rm.id IS NOT NULL) as medications,
                json_agg(DISTINCT jsonb_build_object('id', ra.id, 'name', ra.file_name, 'type', ra.file_type, 'url', ra.file_url)) FILTER (WHERE ra.id IS NOT NULL) as attachments
         FROM reports r LEFT JOIN report_medications rm ON rm.report_id = r.id
         LEFT JOIN report_attachments ra ON ra.report_id = r.id
         WHERE r.patient_id = $1 GROUP BY r.id ORDER BY r.report_date DESC`,
        [req.user.id]
      );
    } else {
      const doc = await query('SELECT id FROM doctors WHERE user_id = $1', [req.user.id]);
      if (doc.rows.length === 0) return res.status(403).json({ error: 'Not a doctor' });
      result = await query(
        `SELECT r.*, pp.first_name, pp.last_name FROM reports r
         JOIN user_profiles pp ON pp.user_id = r.patient_id WHERE r.doctor_id = $1 ORDER BY r.report_date DESC`,
        [doc.rows[0].id]
      );
    }
    res.json(result.rows);
  } catch (err) { next(err); }
});

// GET /api/reports/:id
router.get('/:id', auditLog('view', 'report_detail'), async (req, res, next) => {
  try {
    const result = await query(
      `SELECT r.*, json_agg(DISTINCT rm.medication_info) FILTER (WHERE rm.id IS NOT NULL) as medications,
              json_agg(DISTINCT jsonb_build_object('id', ra.id, 'name', ra.file_name, 'type', ra.file_type, 'url', ra.file_url)) FILTER (WHERE ra.id IS NOT NULL) as attachments
       FROM reports r LEFT JOIN report_medications rm ON rm.report_id = r.id
       LEFT JOIN report_attachments ra ON ra.report_id = r.id
       WHERE r.id = $1 GROUP BY r.id`,
      [req.params.id]
    );
    if (result.rows.length === 0) return res.status(404).json({ error: 'Report not found' });
    res.json(result.rows[0]);
  } catch (err) { next(err); }
});

// POST /api/reports/upload
router.post('/upload', authorize('patient', 'doctor'), async (req, res, next) => {
  try {
    const { title, reportDate, symptoms, diagnosis, doctorName, location } = req.body;
    const patientId = req.user.role === 'patient' ? req.user.id : req.body.patientId;

    const result = await query(
      `INSERT INTO reports (patient_id, title, report_date, doctor_name, location, symptoms, diagnosis)
       VALUES ($1,$2,$3,$4,$5,$6,$7) RETURNING *`,
      [patientId, title, reportDate, doctorName, location, symptoms, diagnosis]
    );
    res.status(201).json(result.rows[0]);
  } catch (err) { next(err); }
});

// POST /api/reports/:id/attachments - Upload file via Python file service
router.post('/:id/attachments', authorize('patient', 'doctor'), async (req, res, next) => {
  try {
    const { fileName, fileType, fileData } = req.body; // fileData is base64

    // Call Python file service for encryption + R2 upload
    const fileServiceUrl = process.env.FILE_SERVICE_URL || 'http://localhost:8000';
    const response = await axios.post(`${fileServiceUrl}/upload`, {
      file_name: fileName,
      file_data: fileData,
      user_id: req.user.id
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

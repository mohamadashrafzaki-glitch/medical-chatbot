const router = require('express').Router();
const axios = require('axios');
const jwt = require('jsonwebtoken');
const { query } = require('../config/database');
const { generateLabResultPdf } = require('../utils/labResultPdf');

const MIME = {
  pdf: 'application/pdf', png: 'image/png', jpg: 'image/jpeg', jpeg: 'image/jpeg',
  gif: 'image/gif', txt: 'text/plain', csv: 'text/csv',
};

// GET /api/files/view?token=... — verify a short-lived view token, then fetch +
// decrypt the object via the file-service and stream it inline. No Authorization
// header is required (the signed token is the capability), so plain <a href> and
// launchUrl work directly. Stored file_url points at the encrypted R2 blob, so
// this proxy is the only way to view the plaintext.
router.get('/view', async (req, res, next) => {
  try {
    const { token } = req.query;
    if (!token) return res.status(401).json({ error: 'Missing token' });

    let payload;
    try {
      payload = jwt.verify(token, process.env.JWT_SECRET);
    } catch (_) {
      return res.status(401).json({ error: 'Link expired or invalid' });
    }
    if (payload.p !== 'file-view' || !payload.k) return res.status(403).json({ error: 'Forbidden' });

    const fileServiceUrl = process.env.FILE_SERVICE_URL || 'http://file-service:8000';
    const fsRes = await axios.post(`${fileServiceUrl}/download`, { file_key: payload.k }, {
      headers: { 'X-Internal-Secret': process.env.INTERNAL_SECRET },
      timeout: 30000,
    });

    const { file_data, original_name } = fsRes.data;
    const buf = Buffer.from(file_data, 'base64');
    const ext = (original_name || '').split('.').pop().toLowerCase();
    res.set('Content-Type', MIME[ext] || 'application/octet-stream');
    res.set('Content-Disposition', `inline; filename="${(original_name || 'file').replace(/"/g, '')}"`);
    res.set('Cache-Control', 'private, no-store');
    res.send(buf);
  } catch (err) {
    if (err.response) return res.status(502).json({ error: 'Could not retrieve file' });
    next(err);
  }
});

// GET /api/files/lab-result-pdf?token=... — render a structured (item-by-item)
// lab result as a PDF on the fly, so manually-entered results are viewable as a
// document by the patient and doctor (same surface as an uploaded PDF). Token is
// the capability (lab_results.id scoped), so plain <a href>/launchUrl work.
router.get('/lab-result-pdf', async (req, res, next) => {
  try {
    const { token } = req.query;
    if (!token) return res.status(401).json({ error: 'Missing token' });

    let payload;
    try {
      payload = jwt.verify(token, process.env.JWT_SECRET);
    } catch (_) {
      return res.status(401).json({ error: 'Link expired or invalid' });
    }
    if (payload.p !== 'lab-pdf' || !payload.rid) return res.status(403).json({ error: 'Forbidden' });

    const r = await query(
      `SELECT lr.result_date, lr.notes,
              l.name AS lab_name,
              NULLIF(TRIM(CONCAT(p.first_name, ' ', p.last_name)), '') AS patient_name,
              COALESCE(
                json_agg(json_build_object(
                  'testName', lri.test_name, 'value', lri.value, 'unit', lri.unit,
                  'referenceRange', lri.reference_range, 'flag', lri.flag
                ) ORDER BY lri.test_name) FILTER (WHERE lri.id IS NOT NULL),
                '[]'
              ) AS items
         FROM lab_results lr
         LEFT JOIN labs l ON l.id = lr.lab_id
         LEFT JOIN user_profiles p ON p.user_id = lr.patient_id
         LEFT JOIN lab_result_items lri ON lri.result_id = lr.id
        WHERE lr.id = $1
        GROUP BY lr.id, l.name, p.first_name, p.last_name`,
      [payload.rid]
    );
    if (r.rows.length === 0) return res.status(404).json({ error: 'Result not found' });

    const row = r.rows[0];
    const dateStr = row.result_date ? new Date(row.result_date).toISOString().slice(0, 10) : '';
    const buf = await generateLabResultPdf({
      labName: row.lab_name,
      patientName: row.patient_name,
      resultDate: dateStr,
      notes: row.notes,
      items: row.items,
    });

    res.set('Content-Type', 'application/pdf');
    res.set('Content-Disposition', 'inline; filename="lab-result.pdf"');
    res.set('Cache-Control', 'private, no-store');
    res.send(buf);
  } catch (err) {
    next(err);
  }
});

module.exports = router;

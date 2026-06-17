const router = require('express').Router();
const axios = require('axios');
const jwt = require('jsonwebtoken');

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

module.exports = router;

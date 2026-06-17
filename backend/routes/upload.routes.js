const router = require('express').Router();
const multer = require('multer');
const axios = require('axios');
const { authenticate } = require('../middleware/auth');

// 15 MB cap — lab result PDFs / scanned images.
const upload = multer({ storage: multer.memoryStorage(), limits: { fileSize: 15 * 1024 * 1024 } });

// POST /api/upload — authenticated multipart proxy to the encrypting file-service.
// Marshals the multipart file into the file-service JSON contract
// (file_name, base64 file_data, user_id) and forwards the internal secret.
// Returns { url, key } so existing callers (lab-dashboard reads url || key) keep working.
router.post('/', authenticate, upload.single('file'), async (req, res, next) => {
  try {
    if (!req.file) return res.status(400).json({ error: 'No file provided' });

    const fileServiceUrl = process.env.FILE_SERVICE_URL || 'http://file-service:8000';
    const response = await axios.post(`${fileServiceUrl}/upload`, {
      file_name: req.file.originalname,
      file_data: req.file.buffer.toString('base64'),
      user_id: req.user.id,
    }, {
      headers: { 'X-Internal-Secret': process.env.INTERNAL_SECRET },
      timeout: 30000,
    });

    const { file_url, file_key, encryption_key_id } = response.data;
    res.status(201).json({ url: file_url, key: file_key, encryption_key_id });
  } catch (err) {
    if (err.response) {
      return res.status(err.response.status).json({ error: err.response.data?.detail || 'Upload failed' });
    }
    next(err);
  }
});

module.exports = router;

const router = require('express').Router();

router.post('/', (req, res) => {
  res.status(501).json({ error: 'Upload proxy not yet configured' });
});

module.exports = router;

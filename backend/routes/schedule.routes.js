const router = require('express').Router();
const { query } = require('../config/database');
const { authenticate } = require('../middleware/auth');

router.use(authenticate);

// GET /api/schedule
router.get('/', async (req, res, next) => {
  try {
    const { date } = req.query;
    const targetDate = date || new Date().toISOString().split('T')[0];
    const result = await query(
      `SELECT * FROM schedule_items WHERE patient_id = $1 AND item_date = $2 ORDER BY item_time ASC`,
      [req.user.id, targetDate]
    );
    res.json(result.rows);
  } catch (err) { next(err); }
});

// GET /api/schedule/:id
router.get('/:id', async (req, res, next) => {
  try {
    const result = await query('SELECT * FROM schedule_items WHERE id = $1 AND patient_id = $2', [req.params.id, req.user.id]);
    if (result.rows.length === 0) return res.status(404).json({ error: 'Schedule item not found' });
    res.json(result.rows[0]);
  } catch (err) { next(err); }
});

// POST /api/schedule
router.post('/', async (req, res, next) => {
  try {
    const { itemDate, itemTime, itemType, title, detail, notes, instructions, location, doctorName, facility, department, iconName, colorClass, textColorClass } = req.body;
    const result = await query(
      `INSERT INTO schedule_items (patient_id, item_date, item_time, item_type, title, detail, notes, instructions, location, doctor_name, facility, department, icon_name, color_class, text_color_class)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15) RETURNING *`,
      [req.user.id, itemDate, itemTime, itemType, title, detail, notes, instructions, location, doctorName, facility, department, iconName || 'Calendar', colorClass || 'bg-gray-100', textColorClass || 'text-gray-800']
    );
    res.status(201).json(result.rows[0]);
  } catch (err) { next(err); }
});

// PUT /api/schedule/:id/toggle
router.put('/:id/toggle', async (req, res, next) => {
  try {
    const result = await query(
      'UPDATE schedule_items SET is_completed = NOT is_completed WHERE id = $1 AND patient_id = $2 RETURNING *',
      [req.params.id, req.user.id]
    );
    if (result.rows.length === 0) return res.status(404).json({ error: 'Item not found' });
    res.json(result.rows[0]);
  } catch (err) { next(err); }
});

module.exports = router;

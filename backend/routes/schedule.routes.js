const router = require('express').Router();
const { query } = require('../config/database');
const { authenticate } = require('../middleware/auth');
const { validate, schemas } = require('../middleware/validation');

router.use(authenticate);

// GET /api/schedule
router.get('/', async (req, res, next) => {
  try {
    const { date } = req.query;
    // F-061: validate date format before use
    if (date && !/^\d{4}-\d{2}-\d{2}$/.test(date)) {
      return res.status(400).json({ error: 'Invalid date format. Use YYYY-MM-DD.' });
    }
    const targetDate = date || new Date().toISOString().split('T')[0];

    // Regular schedule items for the day
    const itemsResult = await query(
      `SELECT *, false AS is_appointment_only
       FROM schedule_items
       WHERE patient_id = $1 AND item_date = $2`,
      [req.user.id, targetDate]
    );

    // Appointments for the day that have no matching schedule_item (booked externally/by admin)
    const apptResult = await query(
      `SELECT
         a.id,
         a.appointment_date   AS item_date,
         a.start_time         AS item_time,
         'appointment'        AS item_type,
         COALESCE(a.appointment_type, 'Appointment') AS title,
         CONCAT('Dr. ', p.first_name, ' ', p.last_name) AS detail,
         a.status,
         a.confirmation_id,
         false                AS is_completed,
         true                 AS is_appointment_only,
         'bg-purple-100'      AS color_class
       FROM appointments a
       JOIN doctors d ON d.id = a.doctor_id
       JOIN user_profiles p ON p.user_id = d.user_id
       WHERE a.patient_id = $1
         AND a.appointment_date = $2
         AND a.status NOT IN ('cancelled')
         AND NOT EXISTS (
           SELECT 1 FROM schedule_items si
           WHERE si.patient_id = $1
             AND si.item_date  = $2
             AND si.item_time  = a.start_time
             AND si.item_type  = 'appointment'
         )`,
      [req.user.id, targetDate]
    );

    const combined = [...itemsResult.rows, ...apptResult.rows]
      .sort((a, b) => (a.item_time || '').localeCompare(b.item_time || ''));

    res.json(combined);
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
router.post('/', validate(schemas.scheduleItem), async (req, res, next) => {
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

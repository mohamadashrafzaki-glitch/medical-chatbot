const router = require('express').Router();
const { query } = require('../config/database');
const { authenticate, authorize } = require('../middleware/auth');
const { validate, schemas } = require('../middleware/validation');

router.use(authenticate);

// Common medication name list — fallback when DB has few entries
const COMMON_MEDICATIONS = [
  'Paracetamol','Amoxicillin','Ibuprofen','Aspirin','Metformin','Atorvastatin',
  'Omeprazole','Amlodipine','Metoprolol','Lisinopril','Ciprofloxacin','Azithromycin',
  'Cetirizine','Loratadine','Pantoprazole','Losartan','Simvastatin','Doxycycline',
  'Prednisone','Salbutamol','Furosemide','Insulin Glargine','Insulin Regular',
  'Warfarin','Clopidogrel','Hydrochlorothiazide','Gabapentin','Amitriptyline',
  'Fluoxetine','Sertraline','Alprazolam','Diazepam','Tramadol','Codeine',
  'Morphine','Metronidazole','Fluconazole','Acyclovir','Levothyroxine','Vitamin D3',
];

// GET /api/medications/search?q=para&limit=10  — accessible to any authenticated role
router.get('/search', async (req, res, next) => {
  const q = (req.query.q || '').trim().toLowerCase();
  const limit = Math.min(parseInt(req.query.limit) || 10, 20);
  if (q.length < 2) return res.json({ results: [] });
  try {
    const result = await query(
      `SELECT DISTINCT name FROM medications WHERE LOWER(name) LIKE $1 ORDER BY name LIMIT $2`,
      [`${q}%`, limit],
    );
    const dbNames = result.rows.map(r => r.name);
    const common  = COMMON_MEDICATIONS.filter(m => m.toLowerCase().startsWith(q));
    const combined = [...new Set([...dbNames, ...common])].slice(0, limit);
    res.json({ results: combined });
  } catch (err) { next(err); }
});

// GET /api/medications
router.get('/', authorize('patient'), async (req, res, next) => {
  try {
    const result = await query(
      `SELECT m.*, ml.taken_at AS last_taken_at
       FROM medications m
       LEFT JOIN LATERAL (
         SELECT taken_at FROM medication_logs
         WHERE medication_id = m.id AND was_taken = true
         ORDER BY taken_at DESC LIMIT 1
       ) ml ON true
       WHERE m.patient_id = $1 ORDER BY m.name`,
      [req.user.id]);
    res.json(result.rows);
  } catch (err) { next(err); }
});

// POST /api/medications
router.post('/', authorize('patient'), validate(schemas.addMedication), async (req, res, next) => {
  try {
    const { name, dosage, frequency, prescribingDoctor, stockDoses, totalDoses, price, scheduleTimes } = req.body;
    const result = await query(
      `INSERT INTO medications (patient_id, name, dosage, frequency, prescribing_doctor, stock_doses, total_doses, price, schedule_times)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9) RETURNING *`,
      [req.user.id, name, dosage, frequency, prescribingDoctor, stockDoses || 0, totalDoses || 0, price || 0, scheduleTimes || []]
    );
    res.status(201).json(result.rows[0]);
  } catch (err) { next(err); }
});

// PUT /api/medications/:id — update dose counts after filling a prescription
router.put('/:id', authorize('patient'), validate(schemas.medicationUpdate), async (req, res, next) => {
  try {
    const { stockDoses, totalDoses } = req.body;
    const result = await query(
      `UPDATE medications SET
         stock_doses = COALESCE($1, stock_doses),
         total_doses = COALESCE($2, total_doses),
         updated_at  = NOW()
       WHERE id = $3 AND patient_id = $4 RETURNING *`,
      [stockDoses ?? null, totalDoses ?? null, req.params.id, req.user.id]
    );
    if (result.rows.length === 0) return res.status(404).json({ error: 'Medication not found' });
    res.json(result.rows[0]);
  } catch (err) { next(err); }
});

// PUT /api/medications/:id/toggle-taken
router.put('/:id/toggle-taken', authorize('patient'), async (req, res, next) => {
  try {
    const result = await query(
      `UPDATE medications SET is_taken = NOT is_taken WHERE id = $1 AND patient_id = $2 RETURNING *`,
      [req.params.id, req.user.id]
    );
    if (result.rows.length === 0) return res.status(404).json({ error: 'Medication not found' });

    // Log the action
    await query(
      'INSERT INTO medication_logs (medication_id, patient_id, was_taken) VALUES ($1, $2, $3)',
      [req.params.id, req.user.id, result.rows[0].is_taken]
    );

    res.json(result.rows[0]);
  } catch (err) { next(err); }
});

// DELETE /api/medications/:id
router.delete('/:id', authorize('patient'), async (req, res, next) => {
  try {
    await query('DELETE FROM medications WHERE id = $1 AND patient_id = $2', [req.params.id, req.user.id]);
    res.json({ message: 'Medication deleted' });
  } catch (err) { next(err); }
});

module.exports = router;

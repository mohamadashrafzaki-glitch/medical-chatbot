const router = require('express').Router();
const { query } = require('../config/database');
const { authenticate, authorize } = require('../middleware/auth');

router.use(authenticate);
router.use(authorize('hospital', 'admin'));

// Helper
const getHospitalId = async (userId) => {
  const r = await query('SELECT id, subscription_tier FROM hospitals WHERE user_id = $1', [userId]);
  return r.rows.length > 0 ? r.rows[0] : null;
};

// GET /api/hospital/info
router.get('/info', async (req, res, next) => {
  try {
    const result = await query(
      `SELECT h.*, json_agg(DISTINCT jsonb_build_object('id', hd.id, 'name', hd.name)) FILTER (WHERE hd.id IS NOT NULL) as departments
       FROM hospitals h LEFT JOIN hospital_departments hd ON hd.hospital_id = h.id
       WHERE h.user_id = $1 GROUP BY h.id`,
      [req.user.id]
    );
    if (result.rows.length === 0) return res.status(404).json({ error: 'Hospital not found' });
    res.json(result.rows[0]);
  } catch (err) { next(err); }
});

// PUT /api/hospital/info
router.put('/info', async (req, res, next) => {
  try {
    const { name, address, city, country, phone, description } = req.body;
    await query(
      `UPDATE hospitals SET name = COALESCE($1, name), address = COALESCE($2, address),
       city = COALESCE($3, city), country = COALESCE($4, country), phone = COALESCE($5, phone),
       description = COALESCE($6, description) WHERE user_id = $7`,
      [name, address, city, country, phone, description, req.user.id]
    );
    res.json({ message: 'Hospital info updated' });
  } catch (err) { next(err); }
});

// POST /api/hospital/departments
router.post('/departments', async (req, res, next) => {
  try {
    const hospital = await getHospitalId(req.user.id);
    if (!hospital) return res.status(403).json({ error: 'Not a hospital' });
    const { name, headDoctorId } = req.body;
    const result = await query(
      'INSERT INTO hospital_departments (hospital_id, name, head_doctor_id) VALUES ($1,$2,$3) RETURNING *',
      [hospital.id, name, headDoctorId || null]
    );
    res.status(201).json(result.rows[0]);
  } catch (err) { next(err); }
});

// GET /api/hospital/patients - View patients with appointments at this hospital
router.get('/patients', async (req, res, next) => {
  try {
    const hospital = await getHospitalId(req.user.id);
    if (!hospital) return res.status(403).json({ error: 'Not a hospital' });

    const result = await query(
      `SELECT DISTINCT ON (pp.user_id) pp.user_id, pp.first_name, pp.last_name, pp.phone,
              a.appointment_date, a.start_time, a.status, a.appointment_type
       FROM appointments a
       JOIN doctor_locations dl ON dl.id = a.location_id
       JOIN user_profiles pp ON pp.user_id = a.patient_id
       WHERE dl.facility_name = (SELECT name FROM hospitals WHERE id = $1)
       ORDER BY pp.user_id, a.appointment_date DESC`,
      [hospital.id]
    );
    res.json(result.rows);
  } catch (err) { next(err); }
});

// GET /api/hospital/appointments
router.get('/appointments', async (req, res, next) => {
  try {
    const hospital = await getHospitalId(req.user.id);
    if (!hospital) return res.status(403).json({ error: 'Not a hospital' });

    const result = await query(
      `SELECT a.*, pp.first_name as patient_first, pp.last_name as patient_last,
              dp.first_name as doctor_first, dp.last_name as doctor_last, d.specialization
       FROM appointments a
       JOIN doctor_locations dl ON dl.id = a.location_id
       JOIN user_profiles pp ON pp.user_id = a.patient_id
       JOIN doctors d ON d.id = a.doctor_id
       JOIN user_profiles dp ON dp.user_id = d.user_id
       WHERE dl.facility_name = (SELECT name FROM hospitals WHERE id = $1)
       ORDER BY a.appointment_date DESC`,
      [hospital.id]
    );
    res.json(result.rows);
  } catch (err) { next(err); }
});

module.exports = router;

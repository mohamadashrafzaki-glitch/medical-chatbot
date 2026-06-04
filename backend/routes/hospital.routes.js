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

    const { page = 1, limit = 50 } = req.query;
    const offset = (parseInt(page) - 1) * parseInt(limit);

    const result = await query(
      `SELECT DISTINCT ON (pp.user_id) pp.user_id, pp.first_name, pp.last_name, pp.phone,
              a.appointment_date, a.start_time, a.status, a.appointment_type
       FROM appointments a
       JOIN doctor_locations dl ON dl.id = a.location_id
       JOIN user_profiles pp ON pp.user_id = a.patient_id
       WHERE dl.facility_name = (SELECT name FROM hospitals WHERE id = $1)
       ORDER BY pp.user_id, a.appointment_date DESC
       LIMIT $2 OFFSET $3`,
      [hospital.id, parseInt(limit), offset]
    );
    res.json(result.rows);
  } catch (err) { next(err); }
});

// GET /api/hospital/appointments
router.get('/appointments', async (req, res, next) => {
  try {
    const hospital = await getHospitalId(req.user.id);
    if (!hospital) return res.status(403).json({ error: 'Not a hospital' });

    const { page = 1, limit = 50, from, to } = req.query;
    const offset = (parseInt(page) - 1) * parseInt(limit);

    const params = [hospital.id];
    let idx = 2;
    let dateClause = '';
    if (from) { dateClause += ` AND a.appointment_date >= $${idx++}`; params.push(from); }
    if (to)   { dateClause += ` AND a.appointment_date <= $${idx++}`; params.push(to); }
    params.push(parseInt(limit), offset);

    const result = await query(
      `SELECT a.*, pp.first_name as patient_first, pp.last_name as patient_last,
              dp.first_name as doctor_first, dp.last_name as doctor_last, d.specialization
       FROM appointments a
       JOIN doctor_locations dl ON dl.id = a.location_id
       JOIN user_profiles pp ON pp.user_id = a.patient_id
       JOIN doctors d ON d.id = a.doctor_id
       JOIN user_profiles dp ON dp.user_id = d.user_id
       WHERE dl.facility_name = (SELECT name FROM hospitals WHERE id = $1)
       ${dateClause}
       ORDER BY a.appointment_date DESC
       LIMIT $${idx++} OFFSET $${idx}`,
      params
    );
    res.json(result.rows);
  } catch (err) { next(err); }
});

// ─── Staff Management ────────────────────────────────────────────────────────

// GET /api/hospital/staff
router.get('/staff', async (req, res, next) => {
  try {
    const hospital = await getHospitalId(req.user.id);
    if (!hospital) return res.status(403).json({ error: 'Not a hospital' });

    const [doctors, pharmacies, labs] = await Promise.all([
      query(
        `SELECT hd.id AS assignment_id, hd.is_active, hd.assigned_at,
                d.id AS doctor_id, dp.first_name, dp.last_name,
                d.specialization, d.license_verified, d.consultation_price
         FROM hospital_doctors hd
         JOIN doctors d ON d.id = hd.doctor_id
         JOIN user_profiles dp ON dp.user_id = d.user_id
         WHERE hd.hospital_id = $1
         ORDER BY hd.assigned_at DESC`,
        [hospital.id]
      ),
      query(
        `SELECT hp.id AS assignment_id, hp.is_active, hp.assigned_at,
                ph.id AS pharmacy_id, ph.name, ph.city, ph.license_verified, ph.delivery_available
         FROM hospital_pharmacies hp
         JOIN pharmacies ph ON ph.id = hp.pharmacy_id
         WHERE hp.hospital_id = $1
         ORDER BY hp.assigned_at DESC`,
        [hospital.id]
      ),
      query(
        `SELECT hl.id AS assignment_id, hl.is_active, hl.assigned_at,
                l.id AS lab_id, l.name, l.city, l.license_verified
         FROM hospital_labs hl
         JOIN labs l ON l.id = hl.lab_id
         WHERE hl.hospital_id = $1
         ORDER BY hl.assigned_at DESC`,
        [hospital.id]
      )
    ]);

    res.json({
      doctors: doctors.rows,
      pharmacies: pharmacies.rows,
      labs: labs.rows
    });
  } catch (err) { next(err); }
});

// POST /api/hospital/assign/doctor
router.post('/assign/doctor', async (req, res, next) => {
  try {
    const hospital = await getHospitalId(req.user.id);
    if (!hospital) return res.status(403).json({ error: 'Not a hospital' });

    const { doctorEmail } = req.body;
    if (!doctorEmail) return res.status(400).json({ error: 'doctorEmail required' });

    const user = await query('SELECT id FROM users WHERE email = $1 AND role = $2', [doctorEmail, 'doctor']);
    if (user.rows.length === 0) return res.status(404).json({ error: 'Doctor not found' });

    const doc = await query('SELECT id FROM doctors WHERE user_id = $1', [user.rows[0].id]);
    if (doc.rows.length === 0) return res.status(404).json({ error: 'Doctor profile not found' });

    await query(
      `INSERT INTO hospital_doctors (hospital_id, doctor_id)
       VALUES ($1, $2) ON CONFLICT (hospital_id, doctor_id) DO UPDATE SET is_active = true`,
      [hospital.id, doc.rows[0].id]
    );
    res.json({ message: 'Doctor assigned to hospital' });
  } catch (err) { next(err); }
});

// POST /api/hospital/assign/pharmacy
router.post('/assign/pharmacy', async (req, res, next) => {
  try {
    const hospital = await getHospitalId(req.user.id);
    if (!hospital) return res.status(403).json({ error: 'Not a hospital' });

    const { pharmacyEmail } = req.body;
    if (!pharmacyEmail) return res.status(400).json({ error: 'pharmacyEmail required' });

    const user = await query('SELECT id FROM users WHERE email = $1 AND role = $2', [pharmacyEmail, 'pharmacy']);
    if (user.rows.length === 0) return res.status(404).json({ error: 'Pharmacy not found' });

    const ph = await query('SELECT id FROM pharmacies WHERE user_id = $1', [user.rows[0].id]);
    if (ph.rows.length === 0) return res.status(404).json({ error: 'Pharmacy profile not found' });

    await query(
      `INSERT INTO hospital_pharmacies (hospital_id, pharmacy_id)
       VALUES ($1, $2) ON CONFLICT (hospital_id, pharmacy_id) DO UPDATE SET is_active = true`,
      [hospital.id, ph.rows[0].id]
    );
    res.json({ message: 'Pharmacy assigned to hospital' });
  } catch (err) { next(err); }
});

// POST /api/hospital/assign/lab
router.post('/assign/lab', async (req, res, next) => {
  try {
    const hospital = await getHospitalId(req.user.id);
    if (!hospital) return res.status(403).json({ error: 'Not a hospital' });

    const { labEmail } = req.body;
    if (!labEmail) return res.status(400).json({ error: 'labEmail required' });

    const user = await query('SELECT id FROM users WHERE email = $1 AND role = $2', [labEmail, 'lab']);
    if (user.rows.length === 0) return res.status(404).json({ error: 'Lab not found' });

    const lab = await query('SELECT id FROM labs WHERE user_id = $1', [user.rows[0].id]);
    if (lab.rows.length === 0) return res.status(404).json({ error: 'Lab profile not found' });

    await query(
      `INSERT INTO hospital_labs (hospital_id, lab_id)
       VALUES ($1, $2) ON CONFLICT (hospital_id, lab_id) DO UPDATE SET is_active = true`,
      [hospital.id, lab.rows[0].id]
    );
    res.json({ message: 'Lab assigned to hospital' });
  } catch (err) { next(err); }
});

// PUT /api/hospital/staff/toggle/:assignmentType/:id
router.put('/staff/toggle/:assignmentType/:id', async (req, res, next) => {
  try {
    const hospital = await getHospitalId(req.user.id);
    if (!hospital) return res.status(403).json({ error: 'Not a hospital' });

    const { assignmentType, id } = req.params;
    const tableMap = { doctor: 'hospital_doctors', pharmacy: 'hospital_pharmacies', lab: 'hospital_labs' };
    const table = tableMap[assignmentType];
    if (!table) return res.status(400).json({ error: 'Invalid assignment type' });

    const r = await query(
      `UPDATE ${table} SET is_active = NOT is_active WHERE id = $1 AND hospital_id = $2`,
      [id, hospital.id]
    );
    if (r.rowCount === 0) return res.status(404).json({ error: 'Assignment not found' });
    res.json({ message: 'Staff assignment toggled' });
  } catch (err) { next(err); }
});

module.exports = router;

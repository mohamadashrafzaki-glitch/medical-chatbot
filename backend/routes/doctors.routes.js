const router = require('express').Router();
const { query } = require('../config/database');
const { authenticate, authorize } = require('../middleware/auth');
const { validate, schemas } = require('../middleware/validation');

router.use(authenticate);

// GET /api/doctors - Search doctors
router.get('/', async (req, res, next) => {
  try {
    const { specialty, city, country, area, search } = req.query;
    let sql = `SELECT d.id, d.specialization, d.bio, d.consultation_price, d.currency,
                      d.education, d.fellowship, d.experience_years, d.is_available_today, d.rating,
                      d.license_verified,
                      p.first_name, p.last_name, p.avatar_url,
                      dl.facility_name, dl.facility_type, dl.city, dl.country
               FROM doctors d
               JOIN users u ON u.id = d.user_id
               JOIN user_profiles p ON p.user_id = u.id
               LEFT JOIN doctor_locations dl ON dl.doctor_id = d.id AND dl.is_primary = true
               WHERE u.is_active = true AND d.license_verified = 'verified' AND EXISTS (SELECT 1 FROM doctor_availability da WHERE da.doctor_id = d.id AND da.is_active = true)`;
    const params = [];
    let idx = 1;

    if (specialty) { sql += ` AND LOWER(d.specialization) = LOWER($${idx++})`; params.push(specialty); }
    if (city) { sql += ` AND LOWER(dl.city) = LOWER($${idx++})`; params.push(city); }
    if (country) { sql += ` AND LOWER(dl.country) = LOWER($${idx++})`; params.push(country); }
    if (area) { sql += ` AND LOWER(dl.area) ILIKE LOWER($${idx++})`; params.push(`%${area}%`); }
    if (search) { sql += ` AND (LOWER(p.first_name || ' ' || p.last_name) LIKE $${idx++})`; params.push(`%${search.toLowerCase()}%`); }

    sql += ' ORDER BY d.rating DESC';
    const result = await query(sql, params);
    res.json(result.rows);
  } catch (err) { next(err); }
});

// GET /api/doctors/specialties
router.get('/specialties', async (req, res, next) => {
  try {
    const result = await query(`SELECT DISTINCT d.specialization FROM doctors d JOIN users u ON u.id = d.user_id WHERE u.is_active = true AND d.license_verified = 'verified' AND d.specialization IS NOT NULL AND EXISTS (SELECT 1 FROM doctor_availability da WHERE da.doctor_id = d.id AND da.is_active = true) ORDER BY d.specialization`);
    res.json(result.rows.map(r => r.specialization));
  } catch (err) { next(err); }
});

// GET /api/doctors/me — authenticated doctor views own profile
router.get('/me', authorize('doctor'), async (req, res, next) => {
  try {
    const result = await query(
      `SELECT d.*, p.first_name, p.last_name, p.phone, p.avatar_url, u.email, u.created_at AS account_created_at
       FROM doctors d
       JOIN users u ON u.id = d.user_id
       JOIN user_profiles p ON p.user_id = d.user_id
       WHERE d.user_id = $1`,
      [req.user.id]
    );
    if (result.rows.length === 0) return res.status(404).json({ error: 'Doctor profile not found' });
    res.json(result.rows[0]);
  } catch (err) { next(err); }
});

// PUT /api/doctors/me — doctor updates own profile
router.put('/me', authorize('doctor'), async (req, res, next) => {
  try {
    const { bio, consultationPrice, specialization, experienceYears, firstName, lastName, phone } = req.body;
    await query(
      `UPDATE doctors SET
         bio                = COALESCE($1, bio),
         consultation_price = COALESCE($2, consultation_price),
         specialization     = COALESCE($3, specialization),
         experience_years   = COALESCE($4, experience_years)
       WHERE user_id = $5`,
      [bio ?? null, consultationPrice ?? null, specialization ?? null, experienceYears ?? null, req.user.id]
    );
    if (firstName || lastName || phone) {
      await query(
        `UPDATE user_profiles SET
           first_name = COALESCE($1, first_name),
           last_name  = COALESCE($2, last_name),
           phone      = COALESCE($3, phone)
         WHERE user_id = $4`,
        [firstName ?? null, lastName ?? null, phone ?? null, req.user.id]
      );
    }
    res.json({ message: 'Profile updated' });
  } catch (err) { next(err); }
});

// GET /api/doctors/availability — doctor reads own availability rows
router.get('/availability', authorize('doctor'), async (req, res, next) => {
  try {
    const doc = await query('SELECT id FROM doctors WHERE user_id = $1', [req.user.id]);
    if (doc.rows.length === 0) return res.status(403).json({ error: 'Not a doctor' });
    const result = await query(
      'SELECT * FROM doctor_availability WHERE doctor_id = $1 ORDER BY day_of_week ASC',
      [doc.rows[0].id]
    );
    res.json(result.rows);
  } catch (err) { next(err); }
});

// POST /api/doctors/availability — doctor adds availability for a day
router.post('/availability', authorize('doctor'), validate(schemas.doctorAvailability), async (req, res, next) => {
  try {
    const { dayOfWeek, startTime, endTime, slotDurationMinutes = 30 } = req.body;
    const doc = await query('SELECT id FROM doctors WHERE user_id = $1', [req.user.id]);
    if (doc.rows.length === 0) return res.status(403).json({ error: 'Not a doctor' });
    const result = await query(
      `INSERT INTO doctor_availability (doctor_id, day_of_week, start_time, end_time, slot_duration_minutes)
       VALUES ($1, $2, $3, $4, $5) RETURNING *`,
      [doc.rows[0].id, dayOfWeek, startTime, endTime, slotDurationMinutes]
    );
    res.status(201).json(result.rows[0]);
  } catch (err) { next(err); }
});

// PUT /api/doctors/availability/:availId — doctor updates an availability row
router.put('/availability/:availId', authorize('doctor'), validate(schemas.updateDoctorAvailability), async (req, res, next) => {
  try {
    const doc = await query('SELECT id FROM doctors WHERE user_id = $1', [req.user.id]);
    if (doc.rows.length === 0) return res.status(403).json({ error: 'Not a doctor' });
    const { startTime, endTime, slotDurationMinutes, isActive } = req.body;
    const result = await query(
      `UPDATE doctor_availability
       SET start_time = COALESCE($1, start_time),
           end_time = COALESCE($2, end_time),
           slot_duration_minutes = COALESCE($3, slot_duration_minutes),
           is_active = COALESCE($4, is_active)
       WHERE id = $5 AND doctor_id = $6
       RETURNING *`,
      [startTime ?? null, endTime ?? null, slotDurationMinutes ?? null, isActive ?? null,
       req.params.availId, doc.rows[0].id]
    );
    if (result.rows.length === 0) return res.status(404).json({ error: 'Availability row not found' });
    res.json(result.rows[0]);
  } catch (err) { next(err); }
});

// DELETE /api/doctors/availability/:availId — doctor removes an availability row
router.delete('/availability/:availId', authorize('doctor'), async (req, res, next) => {
  try {
    const doc = await query('SELECT id FROM doctors WHERE user_id = $1', [req.user.id]);
    if (doc.rows.length === 0) return res.status(403).json({ error: 'Not a doctor' });
    const result = await query(
      'DELETE FROM doctor_availability WHERE id = $1 AND doctor_id = $2 RETURNING id',
      [req.params.availId, doc.rows[0].id]
    );
    if (result.rows.length === 0) return res.status(404).json({ error: 'Availability row not found' });
    res.json({ message: 'Availability removed' });
  } catch (err) { next(err); }
});

// GET /api/doctors/:id
router.get('/:id', async (req, res, next) => {
  try {
    const result = await query(
      `SELECT d.*, p.first_name, p.last_name, p.avatar_url, p.phone,
              json_agg(DISTINCT jsonb_build_object('id', dl.id, 'name', dl.facility_name, 'type', dl.facility_type, 'city', dl.city)) as locations
       FROM doctors d
       JOIN users u ON u.id = d.user_id
       JOIN user_profiles p ON p.user_id = u.id
       LEFT JOIN doctor_locations dl ON dl.doctor_id = d.id
       WHERE d.id = $1 GROUP BY d.id, p.first_name, p.last_name, p.avatar_url, p.phone`,
      [req.params.id]
    );
    if (result.rows.length === 0) return res.status(404).json({ error: 'Doctor not found' });
    res.json(result.rows[0]);
  } catch (err) { next(err); }
});

// GET /api/doctors/:id/reviews — paginated public reviews with histogram
router.get('/:id/reviews', async (req, res, next) => {
  try {
    const { limit = 20, offset = 0 } = req.query;

    const [reviews, aggregate] = await Promise.all([
      query(
        `SELECT dr.id, dr.rating, dr.comment, dr.created_at,
                p.first_name, p.last_name
         FROM doctor_reviews dr
         JOIN user_profiles p ON p.user_id = dr.patient_id
         WHERE dr.doctor_id = $1 AND dr.is_visible = true
         ORDER BY dr.created_at DESC
         LIMIT $2 OFFSET $3`,
        [req.params.id, parseInt(limit), parseInt(offset)]
      ),
      query(
        `SELECT
           ROUND(AVG(rating)::numeric, 2) AS average_rating,
           COUNT(*) AS total_count,
           COUNT(*) FILTER (WHERE rating = 1) AS r1,
           COUNT(*) FILTER (WHERE rating = 2) AS r2,
           COUNT(*) FILTER (WHERE rating = 3) AS r3,
           COUNT(*) FILTER (WHERE rating = 4) AS r4,
           COUNT(*) FILTER (WHERE rating = 5) AS r5
         FROM doctor_reviews
         WHERE doctor_id = $1 AND is_visible = true`,
        [req.params.id]
      ),
    ]);

    const agg = aggregate.rows[0];
    res.json({
      reviews: reviews.rows,
      averageRating: parseFloat(agg.average_rating) || 0,
      totalCount: parseInt(agg.total_count),
      histogram: { 1: parseInt(agg.r1), 2: parseInt(agg.r2), 3: parseInt(agg.r3), 4: parseInt(agg.r4), 5: parseInt(agg.r5) },
    });
  } catch (err) { next(err); }
});

// GET /api/doctors/:id/availability
router.get('/:id/availability', async (req, res, next) => {
  try {
    const { date } = req.query;
    const dayOfWeek = date ? new Date(date).getDay() : new Date().getDay();

    const slots = await query(
      `SELECT da.start_time, da.end_time, da.slot_duration_minutes
       FROM doctor_availability da WHERE da.doctor_id = $1 AND da.day_of_week = $2 AND da.is_active = true`,
      [req.params.id, dayOfWeek]
    );

    // Get booked slots
    const booked = await query(
      `SELECT start_time FROM appointments WHERE doctor_id = $1 AND appointment_date = $2 AND status != 'cancelled'`,
      [req.params.id, date || new Date().toISOString().split('T')[0]]
    );
    const bookedTimes = booked.rows.map(r => r.start_time);

    // Generate available time slots
    const available = [];
    for (const slot of slots.rows) {
      let current = slot.start_time;
      while (current < slot.end_time) {
        if (!bookedTimes.includes(current)) {
          available.push(current);
        }
        // Add slot_duration_minutes
        const [h, m] = current.split(':').map(Number);
        const total = h * 60 + m + slot.slot_duration_minutes;
        current = `${String(Math.floor(total / 60)).padStart(2, '0')}:${String(total % 60).padStart(2, '0')}:00`;
      }
    }

    res.json({ date: date || new Date().toISOString().split('T')[0], slots: available });
  } catch (err) { next(err); }
});

module.exports = router;

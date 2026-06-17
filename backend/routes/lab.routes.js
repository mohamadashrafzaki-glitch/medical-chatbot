const router = require('express').Router();
const { pool, query } = require('../config/database');
const { authenticate, authorize } = require('../middleware/auth');
const { validate, schemas } = require('../middleware/validation');
const { sendPushToUser } = require('../utils/fcm');
const { emitToUser } = require('../utils/realtime');
const { resultDocumentUrl } = require('../utils/fileToken');

router.use(authenticate);

// Helper: get lab record by logged-in user
const getLabByUser = async (userId) => {
  const r = await query('SELECT id, name, subscription_tier FROM labs WHERE user_id = $1', [userId]);
  return r.rows[0] || null;
};

// GET /api/lab/directory — public list of labs (any authenticated user, used by doctors for referrals)
router.get('/directory', async (req, res, next) => {
  try {
    const result = await query(
      `SELECT l.id, l.name, l.city, l.address, l.phone
       FROM labs l JOIN users u ON u.id = l.user_id
       WHERE u.is_active = true ORDER BY l.name`
    );
    res.json(result.rows);
  } catch (err) { next(err); }
});

// GET /api/lab/doctor-referrals — doctors view referrals they created; labs view incoming referrals
router.get('/doctor-referrals', authorize('doctor', 'lab', 'admin'), async (req, res, next) => {
  try {
    const referralSelect = `SELECT lo.*, l.name as lab_name, l.city as lab_city,
              pp.first_name as patient_first, pp.last_name as patient_last,
              json_agg(loi.test_name ORDER BY loi.test_name) FILTER (WHERE loi.id IS NOT NULL) as tests
       FROM lab_orders lo
       LEFT JOIN labs l ON l.id = lo.lab_id
       JOIN user_profiles pp ON pp.user_id = lo.patient_id
       LEFT JOIN lab_order_items loi ON loi.order_id = lo.id`;
    const referralGroupOrder = `GROUP BY lo.id, l.name, l.city, pp.first_name, pp.last_name
       ORDER BY lo.created_at DESC`;

    if (req.user.role === 'lab') {
      // Labs view incoming referral orders assigned to them
      const lab = await query('SELECT id FROM labs WHERE user_id = $1', [req.user.id]);
      if (lab.rows.length === 0) return res.status(404).json({ error: 'Lab not found' });
      const result = await query(
        `${referralSelect}
       WHERE lo.lab_id = $1
       ${referralGroupOrder}`,
        [lab.rows[0].id]
      );
      return res.json(result.rows);
    }

    // Doctors (and admins) view referrals they created
    const doc = await query('SELECT id FROM doctors WHERE user_id = $1', [req.user.id]);
    if (doc.rows.length === 0) return res.status(403).json({ error: 'Not a doctor' });
    const result = await query(
      `${referralSelect}
       WHERE lo.referring_doctor_id = $1
       ${referralGroupOrder}`,
      [doc.rows[0].id]
    );
    res.json(result.rows);
  } catch (err) { next(err); }
});

// GET /api/lab/doctor-results — doctor views released lab results for referrals they created.
// Relationship guard: lab_orders.referring_doctor_id must equal the caller's doctor id.
router.get('/doctor-results', authorize('doctor', 'admin'), async (req, res, next) => {
  try {
    const doc = await query('SELECT id FROM doctors WHERE user_id = $1', [req.user.id]);
    if (doc.rows.length === 0) return res.status(403).json({ error: 'Not a doctor' });
    const docId = doc.rows[0].id;

    const limit = Math.min(Math.max(parseInt(req.query.limit) || 50, 1), 100);
    const page = Math.max(parseInt(req.query.page) || 1, 1);
    const offset = (page - 1) * limit;
    const { patientId } = req.query;

    const params = [docId];
    let patientClause = '';
    if (patientId) { params.push(patientId); patientClause = `AND lr.patient_id = $${params.length}`; }
    params.push(limit); const limitIdx = params.length;
    params.push(offset); const offsetIdx = params.length;

    const result = await query(
      `SELECT lr.id, lr.order_id, TO_CHAR(lr.result_date, 'DD Mon YYYY') AS result_date,
              lr.notes, lr.file_url, lr.is_released, lr.released_at,
              lo.order_number,
              p.first_name, p.last_name,
              l.name AS lab_name,
              COALESCE(
                json_agg(json_build_object(
                  'id', lri.id, 'testName', lri.test_name, 'value', lri.value,
                  'unit', lri.unit, 'referenceRange', lri.reference_range, 'flag', COALESCE(lri.flag, 'normal')
                ) ORDER BY lri.test_name) FILTER (WHERE lri.id IS NOT NULL),
                '[]'
              ) AS items
         FROM lab_results lr
         JOIN lab_orders lo            ON lo.id = lr.order_id
         LEFT JOIN user_profiles p     ON p.user_id = lr.patient_id
         LEFT JOIN labs l              ON l.id = lr.lab_id
         LEFT JOIN lab_result_items lri ON lri.result_id = lr.id
        WHERE lr.is_released = true AND lo.referring_doctor_id = $1 ${patientClause}
        GROUP BY lr.id, lo.order_number, p.first_name, p.last_name, l.name
        ORDER BY lr.result_date DESC
        LIMIT $${limitIdx} OFFSET $${offsetIdx}`,
      params
    );

    // HIPAA audit — metadata only, never PHI. Best-effort.
    try {
      await query(
        `INSERT INTO audit_logs (user_id, action, resource_type, resource_id, details, ip_address)
         VALUES ($1, 'view_lab_results', 'lab_results', NULL, $2, $3)`,
        [req.user.id, JSON.stringify({ method: req.method, path: req.path, count: result.rows.length }), req.ip]
      );
    } catch (_) { /* audit best-effort */ }

    res.json(result.rows.map(r => ({
      ...r,
      documentUrl: resultDocumentUrl(req, { storedFileUrl: r.file_url, userId: req.user.id, resultId: r.id }),
    })));
  } catch (err) { next(err); }
});

// ─── Lab Self-Management ────────────────────────────────────────────────────

// GET /api/lab/info
router.get('/info', authorize('lab', 'admin'), async (req, res, next) => {
  try {
    const result = await query(
      `SELECT l.*, p.first_name, p.last_name, u.email, u.created_at AS account_created_at
       FROM labs l
       JOIN users u ON u.id = l.user_id
       LEFT JOIN user_profiles p ON p.user_id = l.user_id
       WHERE l.user_id = $1`,
      [req.user.id]
    );
    if (result.rows.length === 0) return res.status(404).json({ error: 'Lab not found' });
    res.json(result.rows[0]);
  } catch (err) { next(err); }
});

// PUT /api/lab/info
router.put('/info', authorize('lab'), async (req, res, next) => {
  try {
    const { name, address, city, country, phone, description, availableServices } = req.body;
    const lab = await getLabByUser(req.user.id);
    if (!lab) return res.status(404).json({ error: 'Lab not found' });

    await query(
      `UPDATE labs SET name=COALESCE($1,name), address=COALESCE($2,address), city=COALESCE($3,city),
       country=COALESCE($4,country), phone=COALESCE($5,phone), description=COALESCE($6,description),
       available_services=COALESCE($7,available_services)
       WHERE id=$8`,
      [name, address, city, country, phone, description,
       Array.isArray(availableServices) ? availableServices : null, lab.id]
    );
    res.json({ message: 'Lab info updated' });
  } catch (err) { next(err); }
});

// ─── Lab Orders (incoming) ───────────────────────────────────────────────────

// GET /api/lab/orders
router.get('/orders', authorize('lab', 'admin'), async (req, res, next) => {
  try {
    const lab = await getLabByUser(req.user.id);
    if (!lab) return res.status(404).json({ error: 'Lab not found' });

    const { status } = req.query;
    const params = [lab.id];
    const statusClause = status ? 'AND lo.status = $2' : '';
    if (status) params.push(status);

    const result = await query(
      `SELECT lo.*, p.first_name AS patient_first, p.last_name AS patient_last,
              dp.first_name AS doctor_first, dp.last_name AS doctor_last,
              json_agg(loi.*) FILTER (WHERE loi.id IS NOT NULL) AS items
       FROM lab_orders lo
       JOIN users u ON u.id = lo.patient_id
       JOIN user_profiles p ON p.user_id = lo.patient_id
       LEFT JOIN doctors d ON d.id = lo.referring_doctor_id
       LEFT JOIN user_profiles dp ON dp.user_id = d.user_id
       LEFT JOIN lab_order_items loi ON loi.order_id = lo.id
       WHERE lo.lab_id = $1 ${statusClause}
       GROUP BY lo.id, p.first_name, p.last_name, dp.first_name, dp.last_name
       ORDER BY lo.created_at DESC`,
      params
    );
    res.json(result.rows);
  } catch (err) { next(err); }
});

// PUT /api/lab/orders/:id/status
router.put('/orders/:id/status', authorize('lab', 'admin'), async (req, res, next) => {
  try {
    const lab = await getLabByUser(req.user.id);
    if (!lab) return res.status(404).json({ error: 'Lab not found' });

    const { status } = req.body;
    const validStatuses = ['sample_collected', 'processing', 'results_ready', 'delivered', 'cancelled'];
    if (!validStatuses.includes(status)) {
      return res.status(400).json({ error: 'Invalid status' });
    }

    const order = await query(
      'SELECT * FROM lab_orders WHERE id = $1 AND lab_id = $2',
      [req.params.id, lab.id]
    );
    if (order.rows.length === 0) return res.status(404).json({ error: 'Order not found' });

    await query('UPDATE lab_orders SET status = $1 WHERE id = $2', [status, req.params.id]);

    // Notify patient
    const patientId = order.rows[0].patient_id;
    const statusLabel = status.replace(/_/g, ' ');
    await query(
      `INSERT INTO notifications (user_id, type, title, message)
       VALUES ($1, 'update', 'Lab Order Update', $2)`,
      [patientId, `Your lab order #${order.rows[0].order_number} status: ${statusLabel}`]
    );
    sendPushToUser(patientId, 'Lab Order Update', `Status: ${statusLabel}`).catch(() => {});

    res.json({ message: 'Status updated', status });
  } catch (err) { next(err); }
});

// POST /api/lab/orders/:id/results
router.post('/orders/:id/results', authorize('lab'), validate(schemas.labResult), async (req, res, next) => {
  try {
    const lab = await getLabByUser(req.user.id);
    if (!lab) return res.status(404).json({ error: 'Lab not found' });

    const order = await query(
      'SELECT * FROM lab_orders WHERE id = $1 AND lab_id = $2',
      [req.params.id, lab.id]
    );
    if (order.rows.length === 0) return res.status(404).json({ error: 'Order not found' });

    const { resultDate, notes, items = [], fileUrl } = req.body;
    const patientId = order.rows[0].patient_id;

    // file_url holds an optional uploaded PDF/image (alternative to per-item entry).
    const resultRow = await query(
      `INSERT INTO lab_results (order_id, patient_id, lab_id, result_date, notes, file_url)
       VALUES ($1, $2, $3, $4, $5, $6) RETURNING id`,
      [req.params.id, patientId, lab.id, resultDate, notes, fileUrl || null]
    );
    const resultId = resultRow.rows[0].id;

    for (const item of items) {
      await query(
        `INSERT INTO lab_result_items (result_id, test_name, value, unit, reference_range, flag)
         VALUES ($1, $2, $3, $4, $5, $6)`,
        [resultId, item.testName, item.value, item.unit, item.referenceRange, item.flag || 'normal']
      );
    }

    // Update order status. Patient timeline visibility (medical_histories +
    // referral status flip) is deferred to the release handler so it respects
    // the is_released gate.
    await query('UPDATE lab_orders SET status = $1 WHERE id = $2', ['results_ready', req.params.id]);

    res.status(201).json({ id: resultId, message: 'Results uploaded' });
  } catch (err) { next(err); }
});

// PUT /api/lab/results/:id/release
// Releasing a result is the lab's explicit "share with patient" commit. For a
// doctor-referral order this is where the linked referral leaves 'pending' and
// the result surfaces on the patient's medical-history timeline — mirrors the
// doctor-side PUT /api/appointments/referrals/:id/upload path. Idempotent and
// transactional so it cannot duplicate events or clobber a referral the doctor
// path already advanced. Walk-in orders (no referral) simply release + notify.
router.put('/results/:id/release', authorize('lab'), async (req, res, next) => {
  const client = await pool.connect();
  try {
    const lab = await getLabByUser(req.user.id);
    if (!lab) return res.status(404).json({ error: 'Lab not found' });

    await client.query('BEGIN');

    // Atomic claim of the release — closes the check-then-write race so two
    // concurrent releases of the same result cannot both propagate.
    const claim = await client.query(
      `UPDATE lab_results SET is_released = true, released_at = NOW()
        WHERE id = $1 AND lab_id = $2 AND is_released = false
        RETURNING order_id, patient_id, file_url`,
      [req.params.id, lab.id]
    );
    if (claim.rows.length === 0) {
      await client.query('ROLLBACK');
      const chk = await client.query(
        'SELECT is_released FROM lab_results WHERE id = $1 AND lab_id = $2',
        [req.params.id, lab.id]
      );
      return res
        .status(chk.rows.length === 0 ? 404 : 409)
        .json({ error: chk.rows.length === 0 ? 'Result not found' : 'Already released' });
    }
    const { order_id, patient_id: patientId, file_url: resultsUrl } = claim.rows[0];

    // Mark the order delivered.
    await client.query('UPDATE lab_orders SET status = $1 WHERE id = $2', ['delivered', order_id]);

    // Resolve the linked doctor referral (NULL for walk-in orders).
    const ord = await client.query('SELECT referral_id FROM lab_orders WHERE id = $1', [order_id]);
    const referralId = ord.rows[0] ? ord.rows[0].referral_id : null;

    // Flip the referral off 'pending' so the patient app stops showing it
    // pending. Only advance a still-pending referral — the doctor-side
    // /referrals/:id/upload path may have already advanced it.
    let referralAdvanced = false;
    if (referralId) {
      const upd = await client.query(
        `UPDATE referrals
            SET results_payload_url = COALESCE($1, results_payload_url),
                results_uploaded_at = NOW(),
                status = 'uploaded'
          WHERE id = $2 AND status NOT IN ('uploaded', 'completed')
          RETURNING id`,
        [resultsUrl, referralId]
      );
      referralAdvanced = upd.rows.length > 0;
    }

    // Surface the result on the patient medical-history timeline. Skip only
    // when a referral exists but was already advanced elsewhere — prevents a
    // duplicate lab_result event.
    if (referralAdvanced || !referralId) {
      await client.query(
        `INSERT INTO medical_histories (patient_id, event_type, event_date, referral_id, notes, document_url)
         VALUES ($1, 'lab_result', CURRENT_DATE, $2, $3, $4)`,
        [patientId, referralId, `Lab results released by ${lab.name}`, resultsUrl]
      );
    }

    // Patient notification.
    await client.query(
      `INSERT INTO notifications (user_id, type, title, message, icon_name, bg_class, color_class)
       VALUES ($1, 'update', 'Lab Results Ready', $2, 'Science', 'bg-teal-100', 'text-teal-800')`,
      [patientId, `Your lab results from ${lab.name} are ready. Tap to view.`]
    );

    await client.query('COMMIT');

    // Side-effects after commit (never inside the transaction).
    sendPushToUser(patientId, 'Lab Results Ready', `Results from ${lab.name} are available.`).catch(() => {});
    if (referralAdvanced) {
      emitToUser(req.app, patientId, 'referral_result_ready', { referralId });
    }

    res.json({ message: 'Results released to patient' });
  } catch (err) {
    await client.query('ROLLBACK').catch(() => {});
    next(err);
  } finally {
    client.release();
  }
});

// ─── Lab Results (for lab to review what was issued) ───────────────────────

// GET /api/lab/results
router.get('/results', authorize('lab', 'admin'), async (req, res, next) => {
  try {
    const lab = await getLabByUser(req.user.id);
    if (!lab) return res.status(404).json({ error: 'Lab not found' });

    const result = await query(
      `SELECT lr.*, lo.order_number, p.first_name, p.last_name,
              json_agg(lri.*) FILTER (WHERE lri.id IS NOT NULL) AS items
       FROM lab_results lr
       JOIN lab_orders lo ON lo.id = lr.order_id
       JOIN user_profiles p ON p.user_id = lr.patient_id
       LEFT JOIN lab_result_items lri ON lri.result_id = lr.id
       WHERE lr.lab_id = $1
       GROUP BY lr.id, lo.order_number, p.first_name, p.last_name
       ORDER BY lr.created_at DESC`,
      [lab.id]
    );
    res.json(result.rows);
  } catch (err) { next(err); }
});

// ─── Test Catalog ────────────────────────────────────────────────────────────

// GET /api/lab/tests — intentionally public for lab discovery (any authenticated user can browse tests)
router.get('/tests', async (req, res, next) => {
  try {
    const { labId } = req.query;
    if (!labId) {
      // Return tests for the authenticated lab
      const lab = await getLabByUser(req.user.id);
      if (!lab) return res.status(404).json({ error: 'Lab not found' });
      const result = await query(
        'SELECT * FROM lab_tests WHERE lab_id = $1 ORDER BY test_name',
        [lab.id]
      );
      return res.json(result.rows);
    }
    const result = await query(
      'SELECT * FROM lab_tests WHERE lab_id = $1 AND is_available = true ORDER BY test_name',
      [labId]
    );
    res.json(result.rows);
  } catch (err) { next(err); }
});

// POST /api/lab/tests (lab premium or admin)
router.post('/tests', authorize('lab', 'admin'), async (req, res, next) => {
  try {
    const lab = await getLabByUser(req.user.id);
    if (!lab) return res.status(404).json({ error: 'Lab not found' });
    if (lab.subscription_tier !== 'premium') {
      return res.status(403).json({ error: 'Premium subscription required for test catalog management' });
    }

    const { testName, testCode, description, price, turnaroundHours } = req.body;
    const result = await query(
      `INSERT INTO lab_tests (lab_id, test_name, test_code, description, price, turnaround_hours)
       VALUES ($1, $2, $3, $4, $5, $6) RETURNING *`,
      [lab.id, testName, testCode, description, price || 0, turnaroundHours || 24]
    );
    res.status(201).json(result.rows[0]);
  } catch (err) { next(err); }
});

// PUT /api/lab/tests/:id
router.put('/tests/:id', authorize('lab'), async (req, res, next) => {
  try {
    const lab = await getLabByUser(req.user.id);
    if (!lab) return res.status(404).json({ error: 'Lab not found' });
    const { testName, price, turnaroundHours, isAvailable } = req.body;
    await query(
      `UPDATE lab_tests SET
         test_name=COALESCE($1,test_name), price=COALESCE($2,price),
         turnaround_hours=COALESCE($3,turnaround_hours), is_available=COALESCE($4,is_available)
       WHERE id=$5 AND lab_id=$6`,
      [testName, price, turnaroundHours, isAvailable, req.params.id, lab.id]
    );
    res.json({ message: 'Test updated' });
  } catch (err) { next(err); }
});

// ─── Patient Routes ──────────────────────────────────────────────────────────

// GET /api/lab/my-results (any authenticated user — views their own results)
router.get('/my-results', async (req, res, next) => {
  try {
    const { page = 1, limit = 50 } = req.query;
    const offset = (parseInt(page) - 1) * parseInt(limit);

    const result = await query(
      `SELECT lr.id, lr.result_date, lr.notes, lr.is_released, lr.released_at,
              lo.order_number, lo.source, l.name AS lab_name,
              json_agg(json_build_object(
                'testName', lri.test_name, 'value', lri.value, 'unit', lri.unit,
                'referenceRange', lri.reference_range, 'flag', lri.flag
              )) FILTER (WHERE lri.id IS NOT NULL) AS items
       FROM lab_results lr
       JOIN lab_orders lo ON lo.id = lr.order_id
       JOIN labs l ON l.id = lr.lab_id
       LEFT JOIN lab_result_items lri ON lri.result_id = lr.id
       WHERE lr.patient_id = $1 AND lr.is_released = true
       GROUP BY lr.id, lo.order_number, lo.source, l.name
       ORDER BY lr.result_date DESC
       LIMIT $2 OFFSET $3`,
      [req.user.id, parseInt(limit), offset]
    );
    res.json(result.rows);
  } catch (err) { next(err); }
});

// POST /api/lab/book (any authenticated user can book a lab test)
router.post('/book', validate(schemas.labOrder), async (req, res, next) => {
  try {
    const { labId, tests, notes, scheduledDate, scheduledTime } = req.body;

    const labExists = await query('SELECT id FROM labs WHERE id = $1', [labId]);
    if (labExists.rows.length === 0) return res.status(404).json({ error: 'Lab not found' });

    const orderNum = 'LAB-' + Date.now().toString(36).toUpperCase();
    const total = tests.reduce((sum, t) => sum + (t.unitPrice || 0), 0);

    const orderRow = await query(
      `INSERT INTO lab_orders (patient_id, lab_id, order_number, source, notes, scheduled_date, scheduled_time, total)
       VALUES ($1, $2, $3, 'walk_in', $4, $5, $6, $7) RETURNING id`,
      [req.user.id, labId, orderNum, notes, scheduledDate || null, scheduledTime || null, total]
    );
    const orderId = orderRow.rows[0].id;

    for (const t of tests) {
      await query(
        'INSERT INTO lab_order_items (order_id, test_name, test_code, unit_price) VALUES ($1, $2, $3, $4)',
        [orderId, t.testName, t.testCode || null, t.unitPrice || 0]
      );
    }

    // Get lab user_id to notify the lab
    const labUser = await query('SELECT user_id FROM labs WHERE id = $1', [labId]);
    if (labUser.rows.length > 0) {
      const labUserId = labUser.rows[0].user_id;
      await query(
        `INSERT INTO notifications (user_id, type, title, message)
         VALUES ($1, 'update', 'New Lab Order', $2)`,
        [labUserId, `New walk-in order #${orderNum} received`]
      );
      sendPushToUser(labUserId, 'New Lab Order', `Walk-in order #${orderNum} received`).catch(() => {});
    }

    res.status(201).json({ id: orderId, orderNumber: orderNum, message: 'Lab order created' });
  } catch (err) { next(err); }
});

// GET /api/lab/my-orders (any authenticated user — list their own lab orders)
router.get('/my-orders', async (req, res, next) => {
  try {
    const { page = 1, limit = 50 } = req.query;
    const offset = (parseInt(page) - 1) * parseInt(limit);

    const result = await query(
      `SELECT lo.*, l.name AS lab_name,
              json_agg(loi.*) FILTER (WHERE loi.id IS NOT NULL) AS items,
              lr.id AS result_id, lr.is_released
       FROM lab_orders lo
       JOIN labs l ON l.id = lo.lab_id
       LEFT JOIN lab_order_items loi ON loi.order_id = lo.id
       LEFT JOIN lab_results lr ON lr.order_id = lo.id
       WHERE lo.patient_id = $1
       GROUP BY lo.id, l.name, lr.id, lr.is_released
       ORDER BY lo.created_at DESC
       LIMIT $2 OFFSET $3`,
      [req.user.id, parseInt(limit), offset]
    );
    res.json(result.rows);
  } catch (err) { next(err); }
});

// PUT /api/lab/my-orders/:id/change-lab — patient reassigns a pending order to a different lab
router.put('/my-orders/:id/change-lab', async (req, res, next) => {
  try {
    const { labId } = req.body;
    if (!labId) return res.status(400).json({ error: 'labId is required' });

    const order = await query(
      `SELECT id, status FROM lab_orders WHERE id = $1 AND patient_id = $2`,
      [req.params.id, req.user.id]
    );
    if (order.rows.length === 0) return res.status(404).json({ error: 'Order not found' });
    if (order.rows[0].status !== 'pending') {
      return res.status(400).json({ error: 'Lab can only be changed for pending orders' });
    }

    const lab = await query(`SELECT id FROM labs WHERE id = $1`, [labId]);
    if (lab.rows.length === 0) return res.status(404).json({ error: 'Lab not found' });

    await query(`UPDATE lab_orders SET lab_id = $1 WHERE id = $2`, [labId, req.params.id]);
    res.json({ message: 'Lab updated' });
  } catch (err) { next(err); }
});

// ─── CRM (Premium) ──────────────────────────────────────────────────────────

// GET /api/lab/crm/patients
router.get('/crm/patients', authorize('lab'), async (req, res, next) => {
  try {
    const lab = await getLabByUser(req.user.id);
    if (!lab) return res.status(404).json({ error: 'Lab not found' });
    if (lab.subscription_tier !== 'premium') {
      return res.status(403).json({ error: 'Premium subscription required' });
    }
    const result = await query('SELECT * FROM lab_crm_patients WHERE lab_id = $1 ORDER BY created_at DESC', [lab.id]);
    res.json(result.rows);
  } catch (err) { next(err); }
});

// POST /api/lab/crm/patients
router.post('/crm/patients', authorize('lab'), async (req, res, next) => {
  try {
    const lab = await getLabByUser(req.user.id);
    if (!lab) return res.status(404).json({ error: 'Lab not found' });
    if (lab.subscription_tier !== 'premium') {
      return res.status(403).json({ error: 'Premium subscription required' });
    }
    const { patientName, patientPhone, patientEmail, notes, appUserId } = req.body;
    const result = await query(
      `INSERT INTO lab_crm_patients (lab_id, patient_name, patient_phone, patient_email, notes, app_user_id)
       VALUES ($1, $2, $3, $4, $5, $6) RETURNING *`,
      [lab.id, patientName, patientPhone, patientEmail, notes, appUserId || null]
    );
    res.status(201).json(result.rows[0]);
  } catch (err) { next(err); }
});

module.exports = router;

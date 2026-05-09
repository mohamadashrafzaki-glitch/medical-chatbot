const router = require('express').Router();
const { query } = require('../config/database');
const { authenticate, authorize } = require('../middleware/auth');

router.use(authenticate);

// ── PATIENT-FACING ENDPOINTS (before pharmacy-only authorize) ──

// GET /api/pharmacy/directory — list all active pharmacies (any authenticated user)
router.get('/directory', async (req, res, next) => {
  try {
    const result = await query(
      `SELECT ph.id, ph.name, ph.address, ph.city, ph.phone,
              json_agg(jsonb_build_object(
                'id', pi.id, 'name', pi.medication_name,
                'dosage', pi.dosage, 'price', pi.unit_price, 'stock', pi.quantity_in_stock
              ) ORDER BY pi.medication_name) FILTER (WHERE pi.id IS NOT NULL AND pi.quantity_in_stock > 0) as inventory
       FROM pharmacies ph
       JOIN users u ON u.id = ph.user_id
       LEFT JOIN pharmacy_inventory pi ON pi.pharmacy_id = ph.id
       WHERE u.is_active = true
       GROUP BY ph.id ORDER BY ph.name`
    );
    res.json(result.rows);
  } catch (err) { next(err); }
});

// POST /api/pharmacy/patient-order — patient places a direct medication order
router.post('/patient-order', authorize('patient'), async (req, res, next) => {
  try {
    const { pharmacyId, items, deliveryAddress, notes } = req.body;
    if (!pharmacyId || !items || !Array.isArray(items) || items.length === 0) {
      return res.status(400).json({ error: 'pharmacyId and items are required' });
    }

    const pharmacy = await query('SELECT id FROM pharmacies WHERE id = $1', [pharmacyId]);
    if (pharmacy.rows.length === 0) return res.status(404).json({ error: 'Pharmacy not found' });

    const orderNum = 'ORD-' + Date.now().toString(36).toUpperCase();
    const total = items.reduce((sum, i) => sum + ((i.price || 0) * (i.quantity || 1)), 0);

    const orderRow = await query(
      `INSERT INTO refill_orders (patient_id, pharmacy_id, order_number, status, total_amount, delivery_address, notes)
       VALUES ($1, $2, $3, 'pending', $4, $5, $6) RETURNING id`,
      [req.user.id, pharmacyId, orderNum, total, deliveryAddress || '', notes || '']
    );
    const orderId = orderRow.rows[0].id;

    for (const item of items) {
      await query(
        `INSERT INTO refill_order_items (order_id, medication_name, dosage, quantity, unit_price)
         VALUES ($1, $2, $3, $4, $5)`,
        [orderId, item.name, item.dosage || '', item.quantity || 1, item.price || 0]
      );
    }

    await query(
      `INSERT INTO notifications (user_id, type, title, message, icon_name, color_class, bg_class)
       VALUES ($1, 'update', 'Order Placed', $2, 'Pill', 'text-blue-600', 'bg-blue-50')`,
      [req.user.id, `Your order #${orderNum} has been placed and is awaiting confirmation.`]
    );

    const io = req.app.get('io');
    if (io) io.to(`user:${req.user.id}`).emit('notification', { type: 'order', message: `Order ${orderNum} placed` });

    res.status(201).json({ orderId, orderNumber: orderNum, total, message: 'Order placed successfully' });
  } catch (err) { next(err); }
});

// GET /api/pharmacy/my-orders — patient views their own orders
router.get('/my-orders', authorize('patient'), async (req, res, next) => {
  try {
    const result = await query(
      `SELECT ro.*, ph.name as pharmacy_name, ph.phone as pharmacy_phone,
              json_agg(jsonb_build_object('name', roi.medication_name, 'dosage', roi.dosage, 'qty', roi.quantity, 'price', roi.unit_price)) as items
       FROM refill_orders ro
       JOIN pharmacies ph ON ph.id = ro.pharmacy_id
       JOIN refill_order_items roi ON roi.order_id = ro.id
       WHERE ro.patient_id = $1
       GROUP BY ro.id, ph.name, ph.phone
       ORDER BY ro.created_at DESC`,
      [req.user.id]
    );
    res.json(result.rows);
  } catch (err) { next(err); }
});

router.use(authorize('pharmacy', 'admin'));

// Helper to get pharmacy ID for current user
const getPharmacyId = async (userId) => {
  const result = await query('SELECT id, subscription_tier FROM pharmacies WHERE user_id = $1', [userId]);
  return result.rows.length > 0 ? result.rows[0] : null;
};

// GET /api/pharmacy/info
router.get('/info', async (req, res, next) => {
  try {
    const result = await query(
      `SELECT ph.*, p.first_name, p.last_name, u.email
       FROM pharmacies ph
       JOIN users u ON u.id = ph.user_id
       LEFT JOIN user_profiles p ON p.user_id = ph.user_id
       WHERE ph.user_id = $1`,
      [req.user.id]
    );
    if (result.rows.length === 0) return res.status(404).json({ error: 'Pharmacy not found' });
    res.json(result.rows[0]);
  } catch (err) { next(err); }
});

// PUT /api/pharmacy/info
router.put('/info', async (req, res, next) => {
  try {
    const { name, address, city, country, phone } = req.body;
    const pharmacy = await getPharmacyId(req.user.id);
    if (!pharmacy) return res.status(404).json({ error: 'Pharmacy not found' });
    await query(
      `UPDATE pharmacies SET name=COALESCE($1,name), address=COALESCE($2,address), city=COALESCE($3,city),
       country=COALESCE($4,country), phone=COALESCE($5,phone) WHERE id=$6`,
      [name, address, city, country, phone, pharmacy.id]
    );
    res.json({ message: 'Pharmacy info updated' });
  } catch (err) { next(err); }
});

// GET /api/pharmacy/orders - View incoming refill orders
router.get('/orders', async (req, res, next) => {
  try {
    const pharmacy = await getPharmacyId(req.user.id);
    if (!pharmacy) return res.status(403).json({ error: 'Not a pharmacy' });

    const result = await query(
      `SELECT ro.*, pp.first_name, pp.last_name, pp.phone,
              json_agg(jsonb_build_object('name', roi.medication_name, 'dosage', roi.dosage, 'qty', roi.quantity, 'price', roi.unit_price)) as items
       FROM refill_orders ro
       JOIN user_profiles pp ON pp.user_id = ro.patient_id
       JOIN refill_order_items roi ON roi.order_id = ro.id
       WHERE ro.pharmacy_id = $1 GROUP BY ro.id, pp.first_name, pp.last_name, pp.phone
       ORDER BY ro.created_at DESC`,
      [pharmacy.id]
    );
    res.json(result.rows);
  } catch (err) { next(err); }
});

// PUT /api/pharmacy/orders/:id/fulfill
router.put('/orders/:id/fulfill', async (req, res, next) => {
  try {
    const { status } = req.body;
    await query('UPDATE refill_orders SET status = $1 WHERE id = $2', [status, req.params.id]);

    // Notify patient
    const order = await query('SELECT patient_id, order_number FROM refill_orders WHERE id = $1', [req.params.id]);
    if (order.rows.length > 0) {
      await query(
        `INSERT INTO notifications (user_id, type, title, message, icon_name, color_class, bg_class)
         VALUES ($1, 'update', 'Order Update', $2, 'Pill', 'text-blue-600', 'bg-blue-50')`,
        [order.rows[0].patient_id, `Order #${order.rows[0].order_number} status: ${status}`]
      );
    }
    res.json({ message: 'Order updated' });
  } catch (err) { next(err); }
});

// ── PREMIUM CRM FEATURES ──

// GET /api/pharmacy/inventory (Premium only)
router.get('/inventory', async (req, res, next) => {
  try {
    const pharmacy = await getPharmacyId(req.user.id);
    if (!pharmacy) return res.status(403).json({ error: 'Not a pharmacy' });
    if (pharmacy.subscription_tier !== 'premium') return res.status(403).json({ error: 'Premium subscription required' });

    const result = await query('SELECT * FROM pharmacy_inventory WHERE pharmacy_id = $1 ORDER BY medication_name', [pharmacy.id]);
    res.json(result.rows);
  } catch (err) { next(err); }
});

// POST /api/pharmacy/inventory (Premium only)
router.post('/inventory', async (req, res, next) => {
  try {
    const pharmacy = await getPharmacyId(req.user.id);
    if (!pharmacy || pharmacy.subscription_tier !== 'premium') return res.status(403).json({ error: 'Premium required' });

    const { medicationName, dosage, quantityInStock, unitPrice, reorderLevel, expiryDate } = req.body;
    const result = await query(
      `INSERT INTO pharmacy_inventory (pharmacy_id, medication_name, dosage, quantity_in_stock, unit_price, reorder_level, expiry_date)
       VALUES ($1,$2,$3,$4,$5,$6,$7) RETURNING *`,
      [pharmacy.id, medicationName, dosage, quantityInStock, unitPrice, reorderLevel || 10, expiryDate]
    );
    res.status(201).json(result.rows[0]);
  } catch (err) { next(err); }
});

// PUT /api/pharmacy/inventory/:id
router.put('/inventory/:id', async (req, res, next) => {
  try {
    const { quantityInStock, unitPrice } = req.body;
    await query('UPDATE pharmacy_inventory SET quantity_in_stock = $1, unit_price = $2 WHERE id = $3', [quantityInStock, unitPrice, req.params.id]);
    res.json({ message: 'Inventory updated' });
  } catch (err) { next(err); }
});

// GET /api/pharmacy/sales (Premium CRM)
router.get('/sales', async (req, res, next) => {
  try {
    const pharmacy = await getPharmacyId(req.user.id);
    if (!pharmacy || pharmacy.subscription_tier !== 'premium') return res.status(403).json({ error: 'Premium required' });

    const result = await query('SELECT * FROM pharmacy_crm_sales WHERE pharmacy_id = $1 ORDER BY sale_date DESC', [pharmacy.id]);
    res.json(result.rows);
  } catch (err) { next(err); }
});

// POST /api/pharmacy/sales (Premium CRM)
router.post('/sales', async (req, res, next) => {
  try {
    const pharmacy = await getPharmacyId(req.user.id);
    if (!pharmacy || pharmacy.subscription_tier !== 'premium') return res.status(403).json({ error: 'Premium required' });

    const { customerName, items, total, paymentType } = req.body;
    const result = await query(
      `INSERT INTO pharmacy_crm_sales (pharmacy_id, customer_name, items, total, payment_type) VALUES ($1,$2,$3,$4,$5) RETURNING *`,
      [pharmacy.id, customerName, JSON.stringify(items), total, paymentType]
    );
    res.status(201).json(result.rows[0]);
  } catch (err) { next(err); }
});

module.exports = router;

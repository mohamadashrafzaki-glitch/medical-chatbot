const router = require('express').Router();
const { query } = require('../config/database');
const { authenticate, authorize } = require('../middleware/auth');

router.use(authenticate);
router.use(authorize('pharmacy', 'admin'));

// Helper to get pharmacy ID for current user
const getPharmacyId = async (userId) => {
  const result = await query('SELECT id, subscription_tier FROM pharmacies WHERE user_id = $1', [userId]);
  return result.rows.length > 0 ? result.rows[0] : null;
};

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

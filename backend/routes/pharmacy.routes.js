const router = require('express').Router();
const { query } = require('../config/database');
const { authenticate, authorize } = require('../middleware/auth');
const { validate, schemas } = require('../middleware/validation');
const { encrypt, decrypt } = require('../utils/crypto');
const { emitToUser } = require('../utils/realtime');

router.use(authenticate);

// Resolve the pharmacy.id the caller is allowed to act on for inventory writes.
// Returns { pharmacyId, subscriptionTier } or null if access is denied.
//   - pharmacy: own pharmacy row
//   - staff:    pharmacy linked via active entity_staff with 'inventory:write' permission
//   - admin:    any pharmacy that owns the given inventory item
async function resolveInventoryPharmacy(user, inventoryId) {
  if (user.role === 'pharmacy') {
    const r = await query(
      `SELECT ph.id, ph.subscription_tier
         FROM pharmacies ph
         JOIN pharmacy_inventory pi ON pi.pharmacy_id = ph.id
        WHERE ph.user_id = $1 AND pi.id = $2`,
      [user.id, inventoryId]
    );
    return r.rows[0] ? { pharmacyId: r.rows[0].id, subscriptionTier: r.rows[0].subscription_tier } : null;
  }

  if (user.role === 'staff') {
    const r = await query(
      `SELECT ph.id, ph.subscription_tier, es.permissions
         FROM entity_staff es
         JOIN users u  ON u.id = es.entity_user_id AND u.role = 'pharmacy'
         JOIN pharmacies ph ON ph.user_id = es.entity_user_id
         JOIN pharmacy_inventory pi ON pi.pharmacy_id = ph.id
        WHERE es.staff_user_id = $1 AND es.is_active = true AND pi.id = $2`,
      [user.id, inventoryId]
    );
    if (!r.rows[0]) return null;
    const perms = Array.isArray(r.rows[0].permissions)
      ? r.rows[0].permissions
      : JSON.parse(r.rows[0].permissions || '[]');
    if (!perms.includes('inventory:write')) return null;
    return { pharmacyId: r.rows[0].id, subscriptionTier: r.rows[0].subscription_tier };
  }

  if (user.role === 'admin') {
    const r = await query(
      `SELECT ph.id, ph.subscription_tier
         FROM pharmacies ph
         JOIN pharmacy_inventory pi ON pi.pharmacy_id = ph.id
        WHERE pi.id = $1`,
      [inventoryId]
    );
    return r.rows[0] ? { pharmacyId: r.rows[0].id, subscriptionTier: r.rows[0].subscription_tier } : null;
  }

  return null;
}

// PUT /api/pharmacy/inventory/:id — pharmacy owner, admin, or staff with 'inventory:write'
// Sensitive fields (batchNumber, supplierNotes) are AES-256-CBC encrypted before storage.
router.put('/inventory/:id',
  authorize('pharmacy', 'admin', 'staff'),
  validate(schemas.pharmacyInventory),
  async (req, res, next) => {
    try {
      const access = await resolveInventoryPharmacy(req.user, req.params.id);
      // 404 (not 403) on access denial to avoid leaking inventory IDs.
      if (!access) return res.status(404).json({ error: 'Inventory item not found' });

      const {
        quantityInStock, unitPrice, reorderLevel, expiryDate,
        batchNumber, supplierNotes
      } = req.body;

      await query(
        `UPDATE pharmacy_inventory SET
           quantity_in_stock        = COALESCE($1, quantity_in_stock),
           unit_price               = COALESCE($2, unit_price),
           reorder_level            = COALESCE($3, reorder_level),
           expiry_date              = COALESCE($4, expiry_date),
           batch_number_encrypted   = COALESCE($5, batch_number_encrypted),
           supplier_notes_encrypted = COALESCE($6, supplier_notes_encrypted),
           updated_at               = NOW()
         WHERE id = $7 AND pharmacy_id = $8`,
        [
          quantityInStock ?? null,
          unitPrice ?? null,
          reorderLevel ?? null,
          expiryDate || null,
          batchNumber !== undefined ? encrypt(batchNumber) : null,
          supplierNotes !== undefined ? encrypt(supplierNotes) : null,
          req.params.id,
          access.pharmacyId
        ]
      );

      res.json({ message: 'Inventory updated' });
    } catch (err) { next(err); }
  }
);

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
      `INSERT INTO refill_orders (patient_id, pharmacy_id, order_number, status, total, delivery_address)
       VALUES ($1, $2, $3, 'pending', $4, $5) RETURNING id`,
      [req.user.id, pharmacyId, orderNum, total, deliveryAddress || '']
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

    emitToUser(req.app, req.user.id, 'notification', { type: 'order', message: `Order ${orderNum} placed` });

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
      `SELECT ph.*, p.first_name, p.last_name, u.email, u.created_at AS account_created_at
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

    const limit = Math.min(parseInt(req.query.limit) || 50, 200);
    const offset = parseInt(req.query.offset) || 0;

    const result = await query(
      `SELECT ro.*, pp.first_name, pp.last_name, pp.phone,
              json_agg(jsonb_build_object('name', roi.medication_name, 'dosage', roi.dosage, 'qty', roi.quantity, 'price', roi.unit_price)) as items
       FROM refill_orders ro
       JOIN user_profiles pp ON pp.user_id = ro.patient_id
       JOIN refill_order_items roi ON roi.order_id = ro.id
       WHERE ro.pharmacy_id = $1 GROUP BY ro.id, pp.first_name, pp.last_name, pp.phone
       ORDER BY ro.created_at DESC LIMIT $2 OFFSET $3`,
      [pharmacy.id, limit, offset]
    );
    res.json(result.rows);
  } catch (err) { next(err); }
});

const ALLOWED_ORDER_STATUSES = ['pending', 'confirmed', 'processing', 'ready', 'delivered', 'cancelled'];

// PUT /api/pharmacy/orders/:id/status
router.put('/orders/:id/status', async (req, res, next) => {
  try {
    const { status } = req.body;
    if (!ALLOWED_ORDER_STATUSES.includes(status)) {
      return res.status(400).json({ error: `Invalid status. Allowed: ${ALLOWED_ORDER_STATUSES.join(', ')}` });
    }
    // Read prior status first so the stock top-up only fires on the transition
    // INTO 'delivered' (prevents double-adding on repeat saves).
    const prior = await query('SELECT patient_id, status FROM refill_orders WHERE id = $1', [req.params.id]);
    const wasDelivered = prior.rows.length > 0 && prior.rows[0].status === 'delivered';

    await query('UPDATE refill_orders SET status = $1 WHERE id = $2', [status, req.params.id]);

    // On delivery, return each ordered quantity to the matching medication's
    // remaining stock (match by patient + medication name, case-insensitive).
    if (status === 'delivered' && !wasDelivered && prior.rows.length > 0) {
      const patientId = prior.rows[0].patient_id;
      const items = await query(
        'SELECT medication_name, quantity FROM refill_order_items WHERE order_id = $1',
        [req.params.id]
      );
      for (const it of items.rows) {
        const qty = parseInt(it.quantity, 10) || 0;
        if (qty <= 0) continue;
        await query(
          `UPDATE medications
             SET stock_doses = COALESCE(stock_doses, 0) + $1,
                 total_doses = GREATEST(COALESCE(total_doses, 0), COALESCE(stock_doses, 0) + $1)
           WHERE patient_id = $2 AND LOWER(name) = LOWER($3)`,
          [qty, patientId, it.medication_name]
        );
      }
    }

    const order = await query('SELECT patient_id, order_number FROM refill_orders WHERE id = $1', [req.params.id]);
    if (order.rows.length > 0) {
      await query(
        `INSERT INTO notifications (user_id, type, title, message, icon_name, color_class, bg_class)
         VALUES ($1, 'update', 'Order Update', $2, 'Pill', 'text-blue-600', 'bg-blue-50')`,
        [order.rows[0].patient_id, `Order #${order.rows[0].order_number} status: ${status}`]
      );
      emitToUser(req.app, order.rows[0].patient_id, 'refill_update', {
        orderId: req.params.id,
        orderNumber: order.rows[0].order_number,
        status,
      });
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
    const result = await query('SELECT * FROM pharmacy_inventory WHERE pharmacy_id = $1 ORDER BY medication_name', [pharmacy.id]);
    const rows = result.rows.map(row => {
      const r = { ...row };
      r.batch_number = decrypt(r.batch_number_encrypted);
      r.supplier_notes = decrypt(r.supplier_notes_encrypted);
      delete r.batch_number_encrypted;
      delete r.supplier_notes_encrypted;
      return r;
    });
    res.json(rows);
  } catch (err) { next(err); }
});

// POST /api/pharmacy/inventory (Premium only)
router.post('/inventory', async (req, res, next) => {
  try {
    const pharmacy = await getPharmacyId(req.user.id);
    if (!pharmacy) return res.status(403).json({ error: 'Not a pharmacy' });

    const { medicationName, dosage, quantityInStock, unitPrice, reorderLevel, expiryDate } = req.body;
    const result = await query(
      `INSERT INTO pharmacy_inventory (pharmacy_id, medication_name, dosage, quantity_in_stock, unit_price, reorder_level, expiry_date)
       VALUES ($1,$2,$3,$4,$5,$6,$7) RETURNING *`,
      [pharmacy.id, medicationName, dosage, quantityInStock, unitPrice, reorderLevel || 10, expiryDate]
    );
    res.status(201).json(result.rows[0]);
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

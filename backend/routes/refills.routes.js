const router = require('express').Router();
const { query } = require('../config/database');
const { authenticate, authorize } = require('../middleware/auth');
const { validate, schemas } = require('../middleware/validation');
const { sendPushToUser } = require('../utils/fcm');
const { emitToUser } = require('../utils/realtime');

router.use(authenticate);

// POST /api/refills/order
router.post('/order', validate(schemas.refillOrder), async (req, res, next) => {
  try {
    const { pharmacyId, medications } = req.body;
    const pharmacy = await query('SELECT * FROM pharmacies WHERE id = $1', [pharmacyId]);
    if (pharmacy.rows.length === 0) return res.status(404).json({ error: 'Pharmacy not found' });

    // Get medication prices
    const meds = await query('SELECT name, dosage, price FROM medications WHERE patient_id = $1 AND name = ANY($2)', [req.user.id, medications]);
    const subtotal = meds.rows.reduce((sum, m) => sum + parseFloat(m.price), 0);
    const deliveryFee = parseFloat(pharmacy.rows[0].delivery_fee);
    const total = subtotal + deliveryFee;
    const orderNumber = 'ORD-' + Math.floor(Math.random() * 100000 + 10000);

    const order = await query(
      `INSERT INTO refill_orders (patient_id, pharmacy_id, order_number, subtotal, delivery_fee, total, delivery_address, delivery_time)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8) RETURNING *`,
      [req.user.id, pharmacyId, orderNumber, subtotal, deliveryFee, total, pharmacy.rows[0].address, pharmacy.rows[0].delivery_time]
    );

    // Insert order items
    for (const med of meds.rows) {
      await query('INSERT INTO refill_order_items (order_id, medication_name, dosage, unit_price) VALUES ($1,$2,$3,$4)',
        [order.rows[0].id, med.name, med.dosage, med.price]);
    }

    // Notify pharmacy
    await query(`INSERT INTO notifications (user_id, type, title, message, icon_name, color_class, bg_class)
      VALUES ($1, 'alert', 'New Refill Order', $2, 'Pill', 'text-blue-600', 'bg-blue-50')`,
      [pharmacy.rows[0].user_id, `New refill order #${orderNumber} received`]);

    emitToUser(req.app, pharmacy.rows[0].user_id, 'notification', { type: 'order', orderNumber });
    sendPushToUser(pharmacy.rows[0].user_id, 'New Refill Order', `Order #${orderNumber} received`).catch(() => {});

    res.status(201).json(order.rows[0]);
  } catch (err) { next(err); }
});

// GET /api/refills/orders
router.get('/orders', async (req, res, next) => {
  try {
    let result;
    if (req.user.role === 'pharmacy') {
      const ph = await query('SELECT id FROM pharmacies WHERE user_id = $1', [req.user.id]);
      if (ph.rows.length === 0) return res.status(403).json({ error: 'Not a pharmacy' });
      result = await query(`SELECT ro.*, pp.first_name, pp.last_name FROM refill_orders ro
        JOIN user_profiles pp ON pp.user_id = ro.patient_id WHERE ro.pharmacy_id = $1 ORDER BY ro.created_at DESC`, [ph.rows[0].id]);
    } else if (req.user.role === 'patient') {
      result = await query(`SELECT ro.*, ph.name as pharmacy_name FROM refill_orders ro
        JOIN pharmacies ph ON ph.id = ro.pharmacy_id WHERE ro.patient_id = $1 ORDER BY ro.created_at DESC`, [req.user.id]);
    } else {
      return res.status(403).json({ error: 'Access denied' });
    }
    res.json(result.rows);
  } catch (err) { next(err); }
});

// PUT /api/refills/orders/:id/status
router.put('/orders/:id/status', authorize('pharmacy', 'admin'), validate(schemas.refillOrderStatus), async (req, res, next) => {
  try {
    const { status } = req.body;
    // Read prior status first so the stock top-up only fires on the transition
    // INTO 'delivered' (prevents double-adding on repeat saves).
    const prior = await query('SELECT patient_id, status FROM refill_orders WHERE id = $1', [req.params.id]);
    const wasDelivered = prior.rows.length > 0 && prior.rows[0].status === 'delivered';

    let updateResult;
    if (req.user.role === 'pharmacy') {
      updateResult = await query(
        `UPDATE refill_orders SET status = $1
         WHERE id = $2 AND pharmacy_id = (SELECT id FROM pharmacies WHERE user_id = $3)`,
        [status, req.params.id, req.user.id]
      );
      if (updateResult.rowCount === 0) return res.status(404).json({ error: 'Order not found' });
    } else {
      await query('UPDATE refill_orders SET status = $1 WHERE id = $2', [status, req.params.id]);
    }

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
      emitToUser(req.app, order.rows[0].patient_id, 'refill_update', {
        orderId: req.params.id,
        orderNumber: order.rows[0].order_number,
        status,
      });
    }
    res.json({ message: 'Order status updated' });
  } catch (err) { next(err); }
});

module.exports = router;

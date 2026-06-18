'use strict';

const express = require('express');
const router = express.Router();
const Joi = require('joi');
const { pool } = require('../config/database');
const { authenticate, authorize } = require('../middleware/auth');
const { requirePremium } = require('../middleware/premium');
const { encrypt, decrypt } = require('../utils/crypto');

router.use(authenticate, authorize('pharmacy'), requirePremium);

async function getPharmacyId(userId) {
  const { rows } = await pool.query('SELECT id FROM pharmacies WHERE user_id = $1', [userId]);
  return rows[0]?.id || null;
}

// ─── SUPPLIERS ────────────────────────────────────────────────────────────────

const supplierSchema = Joi.object({
  name:    Joi.string().min(1).max(255).required(),
  email:   Joi.string().email().allow(null, ''),
  phone:   Joi.string().max(30).allow(null, ''),
  address: Joi.string().max(500).allow(null, ''),
  notes:   Joi.string().max(2000).allow(null, ''),
});

function decryptSupplier(row) {
  if (!row) return row;
  const { email_encrypted, phone_encrypted, ...rest } = row;
  return { ...rest, email: decrypt(email_encrypted), phone: decrypt(phone_encrypted) };
}

router.get('/suppliers', async (req, res, next) => {
  try {
    const pharmacyId = await getPharmacyId(req.user.id);
    if (!pharmacyId) return res.status(404).json({ error: 'Pharmacy profile not found' });
    const { rows } = await pool.query(
      `SELECT * FROM suppliers WHERE pharmacy_id = $1 ORDER BY name`,
      [pharmacyId]
    );
    res.json({ suppliers: rows.map(decryptSupplier) });
  } catch (err) { next(err); }
});

router.post('/suppliers', async (req, res, next) => {
  try {
    const { error, value } = supplierSchema.validate(req.body, { abortEarly: false, stripUnknown: true });
    if (error) return res.status(400).json({ error: 'Validation failed', details: error.details.map(d => d.message) });
    const pharmacyId = await getPharmacyId(req.user.id);
    if (!pharmacyId) return res.status(404).json({ error: 'Pharmacy profile not found' });
    const { rows: [supplier] } = await pool.query(
      `INSERT INTO suppliers (pharmacy_id, name, email_encrypted, phone_encrypted, address, notes)
       VALUES ($1, $2, $3, $4, $5, $6) RETURNING *`,
      [pharmacyId, value.name, encrypt(value.email), encrypt(value.phone),
       value.address || null, value.notes || null]
    );
    res.status(201).json({ supplier: decryptSupplier(supplier) });
  } catch (err) { next(err); }
});

router.put('/suppliers/:id', async (req, res, next) => {
  try {
    const { name, email, phone, address, notes } = req.body;
    const pharmacyId = await getPharmacyId(req.user.id);
    if (!pharmacyId) return res.status(404).json({ error: 'Pharmacy profile not found' });
    const { rows: [supplier] } = await pool.query(
      `UPDATE suppliers
       SET name            = COALESCE($3, name),
           email_encrypted = COALESCE($4, email_encrypted),
           phone_encrypted = COALESCE($5, phone_encrypted),
           address         = COALESCE($6, address),
           notes           = COALESCE($7, notes)
       WHERE id = $1 AND pharmacy_id = $2 RETURNING *`,
      [req.params.id, pharmacyId, name || null,
       email ? encrypt(email) : null, phone ? encrypt(phone) : null,
       address || null, notes || null]
    );
    if (!supplier) return res.status(404).json({ error: 'Supplier not found' });
    res.json({ supplier: decryptSupplier(supplier) });
  } catch (err) { next(err); }
});

router.delete('/suppliers/:id', async (req, res, next) => {
  try {
    const pharmacyId = await getPharmacyId(req.user.id);
    if (!pharmacyId) return res.status(404).json({ error: 'Pharmacy profile not found' });
    const { rows: [s] } = await pool.query(
      `DELETE FROM suppliers WHERE id = $1 AND pharmacy_id = $2 RETURNING id`,
      [req.params.id, pharmacyId]
    );
    if (!s) return res.status(404).json({ error: 'Supplier not found' });
    res.json({ deleted: true });
  } catch (err) { next(err); }
});

// ─── PURCHASE ORDERS ──────────────────────────────────────────────────────────

const purchaseOrderSchema = Joi.object({
  supplier_id:       Joi.string().uuid().required(),
  reference_number:  Joi.string().max(100).allow(null, ''),
  expected_delivery: Joi.date().iso().allow(null, ''),
  notes:             Joi.string().max(2000).allow(null, ''),
  items: Joi.array().items(Joi.object({
    medication_name: Joi.string().min(1).max(255).required(),
    dosage:          Joi.string().max(100).allow(null, ''),
    quantity_ordered: Joi.number().integer().min(1).required(),
    unit_price:      Joi.number().min(0).required(),
  })).min(1).required(),
});

router.get('/purchase-orders', async (req, res, next) => {
  try {
    const pharmacyId = await getPharmacyId(req.user.id);
    if (!pharmacyId) return res.status(404).json({ error: 'Pharmacy profile not found' });
    const { rows } = await pool.query(
      `SELECT po.*, s.name AS supplier_name
       FROM purchase_orders po
       LEFT JOIN suppliers s ON s.id = po.supplier_id
       WHERE po.pharmacy_id = $1
       ORDER BY po.created_at DESC`,
      [pharmacyId]
    );
    res.json({ purchase_orders: rows });
  } catch (err) { next(err); }
});

router.post('/purchase-orders', async (req, res, next) => {
  const client = await pool.connect();
  try {
    const { error, value } = purchaseOrderSchema.validate(req.body, { abortEarly: false, stripUnknown: true });
    if (error) return res.status(400).json({ error: 'Validation failed', details: error.details.map(d => d.message) });
    const pharmacyId = await getPharmacyId(req.user.id);
    if (!pharmacyId) return res.status(404).json({ error: 'Pharmacy profile not found' });

    await client.query('BEGIN');

    const totalAmount = value.items.reduce((sum, item) => sum + item.quantity_ordered * item.unit_price, 0);
    const { rows: [po] } = await client.query(
      `INSERT INTO purchase_orders
         (pharmacy_id, supplier_id, reference_number, expected_delivery, notes, total_amount, status)
       VALUES ($1, $2, $3, $4, $5, $6, 'pending') RETURNING *`,
      [pharmacyId, value.supplier_id, value.reference_number || null,
       value.expected_delivery || null, value.notes || null, totalAmount]
    );
    for (const item of value.items) {
      await client.query(
        `INSERT INTO purchase_order_items
           (po_id, medication_name, dosage, quantity_ordered, unit_price)
         VALUES ($1, $2, $3, $4, $5)`,
        [po.id, item.medication_name, item.dosage || null, item.quantity_ordered, item.unit_price]
      );
    }

    await client.query('COMMIT');
    res.status(201).json({ purchase_order: po });
  } catch (err) {
    await client.query('ROLLBACK');
    next(err);
  } finally {
    client.release();
  }
});

router.post('/purchase-orders/:id/receive', async (req, res, next) => {
  const client = await pool.connect();
  try {
    const pharmacyId = await getPharmacyId(req.user.id);
    if (!pharmacyId) return res.status(404).json({ error: 'Pharmacy profile not found' });
    const { items = [] } = req.body;

    await client.query('BEGIN');

    const { rows: [po] } = await client.query(
      `UPDATE purchase_orders
       SET status = 'received', received_at = NOW()
       WHERE id = $1 AND pharmacy_id = $2 AND status != 'received'
       RETURNING *`,
      [req.params.id, pharmacyId]
    );
    if (!po) { await client.query('ROLLBACK'); return res.status(404).json({ error: 'Order not found or already received' }); }

    for (const item of items) {
      if (item.id && item.quantity_received != null) {
        await client.query(
          `UPDATE purchase_order_items SET quantity_received = $1 WHERE id = $2 AND po_id = $3`,
          [item.quantity_received, item.id, req.params.id]
        );
        if (item.inventory_item_id) {
          await client.query(
            `UPDATE pharmacy_inventory SET quantity_in_stock = quantity_in_stock + $1 WHERE id = $2`,
            [item.quantity_received, item.inventory_item_id]
          );
        }
      }
    }

    await client.query('COMMIT');
    res.json({ purchase_order: po });
  } catch (err) {
    await client.query('ROLLBACK');
    next(err);
  } finally {
    client.release();
  }
});

// ─── BATCH LOTS ───────────────────────────────────────────────────────────────

router.get('/batch-lots', async (req, res, next) => {
  try {
    const pharmacyId = await getPharmacyId(req.user.id);
    if (!pharmacyId) return res.status(404).json({ error: 'Pharmacy profile not found' });
    const { rows } = await pool.query(
      `SELECT * FROM medication_batch_lots WHERE pharmacy_id = $1 ORDER BY expiry_date`,
      [pharmacyId]
    );
    res.json({ batch_lots: rows });
  } catch (err) { next(err); }
});

router.post('/batch-lots', async (req, res, next) => {
  try {
    const { inventory_item_id, lot_number, batch_number, quantity, expiry_date, notes } = req.body;
    if (!inventory_item_id || !lot_number) return res.status(400).json({ error: 'inventory_item_id and lot_number required' });
    const pharmacyId = await getPharmacyId(req.user.id);
    if (!pharmacyId) return res.status(404).json({ error: 'Pharmacy profile not found' });
    const { rows: [lot] } = await pool.query(
      `INSERT INTO medication_batch_lots (pharmacy_id, inventory_item_id, lot_number, batch_number, quantity, expiry_date, notes)
       VALUES ($1, $2, $3, $4, $5, $6, $7) RETURNING *`,
      [pharmacyId, inventory_item_id, lot_number, batch_number || null, quantity || 0, expiry_date || null, notes || null]
    );
    res.status(201).json({ batch_lot: lot });
  } catch (err) { next(err); }
});

router.delete('/batch-lots/:id', async (req, res, next) => {
  try {
    const pharmacyId = await getPharmacyId(req.user.id);
    if (!pharmacyId) return res.status(404).json({ error: 'Pharmacy profile not found' });
    const { rows: [lot] } = await pool.query(
      `DELETE FROM medication_batch_lots WHERE id = $1 AND pharmacy_id = $2 RETURNING id`,
      [req.params.id, pharmacyId]
    );
    if (!lot) return res.status(404).json({ error: 'Batch lot not found' });
    res.json({ deleted: true });
  } catch (err) { next(err); }
});

// ─── REORDER ALERTS ───────────────────────────────────────────────────────────

router.get('/reorder-alerts', async (req, res, next) => {
  try {
    const pharmacyId = await getPharmacyId(req.user.id);
    if (!pharmacyId) return res.status(404).json({ error: 'Pharmacy profile not found' });
    const { rows } = await pool.query(
      `SELECT pra.*, pi.medication_name, pi.quantity_in_stock
       FROM pharmacy_reorder_alerts pra
       JOIN pharmacy_inventory pi ON pi.id = pra.inventory_item_id
       WHERE pra.pharmacy_id = $1
       ORDER BY pra.created_at DESC`,
      [pharmacyId]
    );
    res.json({ reorder_alerts: rows });
  } catch (err) { next(err); }
});

router.post('/reorder-alerts', async (req, res, next) => {
  try {
    const { inventory_item_id, threshold_quantity } = req.body;
    if (!inventory_item_id || threshold_quantity == null) {
      return res.status(400).json({ error: 'inventory_item_id and threshold_quantity required' });
    }
    const pharmacyId = await getPharmacyId(req.user.id);
    if (!pharmacyId) return res.status(404).json({ error: 'Pharmacy profile not found' });
    const { rows: [alert] } = await pool.query(
      `INSERT INTO pharmacy_reorder_alerts (pharmacy_id, inventory_item_id, threshold_quantity, is_active)
       VALUES ($1, $2, $3, true) RETURNING *`,
      [pharmacyId, inventory_item_id, threshold_quantity]
    );
    res.status(201).json({ reorder_alert: alert });
  } catch (err) { next(err); }
});

router.put('/reorder-alerts/:id', async (req, res, next) => {
  try {
    const { threshold_quantity, is_active } = req.body;
    const pharmacyId = await getPharmacyId(req.user.id);
    if (!pharmacyId) return res.status(404).json({ error: 'Pharmacy profile not found' });
    const { rows: [alert] } = await pool.query(
      `UPDATE pharmacy_reorder_alerts
       SET threshold_quantity = COALESCE($3, threshold_quantity),
           is_active          = COALESCE($4, is_active)
       WHERE id = $1 AND pharmacy_id = $2 RETURNING *`,
      [req.params.id, pharmacyId,
       threshold_quantity != null ? threshold_quantity : null,
       is_active != null ? is_active : null]
    );
    if (!alert) return res.status(404).json({ error: 'Alert not found' });
    res.json({ reorder_alert: alert });
  } catch (err) { next(err); }
});

// ─── ANALYTICS: INVENTORY ─────────────────────────────────────────────────────

router.get('/analytics/inventory', async (req, res, next) => {
  try {
    const pharmacyId = await getPharmacyId(req.user.id);
    if (!pharmacyId) return res.status(404).json({ error: 'Pharmacy profile not found' });

    const [turnover, deadStock, fastMovers, margin] = await Promise.all([
      pool.query(
        `SELECT roi.medication_name, SUM(roi.quantity) AS total_dispensed
         FROM refill_order_items roi
         JOIN refill_orders ro ON ro.id = roi.order_id
         JOIN pharmacies ph ON ph.id = ro.pharmacy_id
         WHERE ph.id = $1 AND ro.created_at >= NOW() - INTERVAL '90 days'
         GROUP BY roi.medication_name
         ORDER BY total_dispensed DESC`,
        [pharmacyId]
      ),
      pool.query(
        `SELECT pi.id, pi.medication_name, pi.quantity_in_stock
         FROM pharmacy_inventory pi
         WHERE pi.pharmacy_id = $1
           AND NOT EXISTS (
             SELECT 1 FROM refill_order_items roi
             JOIN refill_orders ro ON ro.id = roi.order_id
             WHERE ro.pharmacy_id = $1
               AND roi.medication_name = pi.medication_name
               AND ro.created_at >= NOW() - INTERVAL '90 days'
           )`,
        [pharmacyId]
      ),
      pool.query(
        `SELECT roi.medication_name, COUNT(DISTINCT ro.id) AS order_count
         FROM refill_order_items roi
         JOIN refill_orders ro ON ro.id = roi.order_id
         WHERE ro.pharmacy_id = $1 AND ro.created_at >= NOW() - INTERVAL '90 days'
         GROUP BY roi.medication_name
         ORDER BY order_count DESC
         LIMIT 5`,
        [pharmacyId]
      ),
      pool.query(
        `SELECT pi.medication_name,
                pi.unit_price,
                AVG(poi.unit_price) AS avg_purchase_price,
                CASE WHEN pi.unit_price > 0
                  THEN ROUND((pi.unit_price - AVG(poi.unit_price)) / pi.unit_price * 100, 2)
                  ELSE 0
                END AS margin_pct
         FROM pharmacy_inventory pi
         JOIN purchase_order_items poi ON poi.medication_name = pi.medication_name
         JOIN purchase_orders po ON po.id = poi.po_id
         WHERE po.pharmacy_id = $1
         GROUP BY pi.id, pi.medication_name, pi.unit_price
         ORDER BY margin_pct DESC`,
        [pharmacyId]
      ),
    ]);

    res.json({
      turnover: turnover.rows,
      dead_stock: deadStock.rows,
      top_fast_movers: fastMovers.rows,
      margin_analysis: margin.rows,
    });
  } catch (err) { next(err); }
});

module.exports = router;

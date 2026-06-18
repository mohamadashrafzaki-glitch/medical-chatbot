'use strict';

const express = require('express');
const router = express.Router();
const Joi = require('joi');
const { pool } = require('../config/database');
const { authenticate, authorize } = require('../middleware/auth');
const { requirePremium } = require('../middleware/premium');

const BILLING_ROLES = ['doctor', 'hospital', 'pharmacy', 'lab'];
router.use(authenticate, authorize(...BILLING_ROLES), requirePremium);

// ─── INVOICES ─────────────────────────────────────────────────────────────────

const invoiceSchema = Joi.object({
  patient_id: Joi.string().uuid().required(),
  due_date:   Joi.date().iso().allow(null, ''),
  tax_rate:   Joi.number().min(0).max(100).default(0),
  notes:      Joi.string().max(2000).allow(null, ''),
  items: Joi.array().items(Joi.object({
    description: Joi.string().min(1).max(500).required(),
    quantity:    Joi.number().positive().required(),
    unit_price:  Joi.number().min(0).required(),
  })).min(1).required(),
});

router.get('/invoices', async (req, res, next) => {
  try {
    const { status, from, to } = req.query;
    const params = [req.user.id];
    let where = `WHERE provider_id = $1`;
    if (status) { params.push(status); where += ` AND status = $${params.length}`; }
    if (from)   { params.push(from);   where += ` AND issue_date >= $${params.length}`; }
    if (to)     { params.push(to);     where += ` AND issue_date <= $${params.length}`; }
    const { rows } = await pool.query(
      `SELECT * FROM invoices ${where} ORDER BY created_at DESC`,
      params
    );
    res.json({ invoices: rows });
  } catch (err) { next(err); }
});

router.post('/invoices', async (req, res, next) => {
  const client = await pool.connect();
  try {
    const { error, value } = invoiceSchema.validate(req.body, { abortEarly: false, stripUnknown: true });
    if (error) return res.status(400).json({ error: 'Validation failed', details: error.details.map(d => d.message) });

    await client.query('BEGIN');

    const subtotal = value.items.reduce((sum, i) => sum + i.quantity * i.unit_price, 0);
    const tax = subtotal * (value.tax_rate / 100);
    const total = subtotal + tax;

    const { rows: [invoice] } = await client.query(
      `INSERT INTO invoices
         (provider_id, patient_id, due_date, tax_rate, subtotal, tax_amount, total, notes, status, issue_date)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, 'unpaid', CURRENT_DATE)
       RETURNING *`,
      [req.user.id, value.patient_id, value.due_date || null,
       value.tax_rate, subtotal, tax, total, value.notes || null]
    );
    for (const item of value.items) {
      await client.query(
        `INSERT INTO invoice_items (invoice_id, description, quantity, unit_price, subtotal)
         VALUES ($1, $2, $3, $4, $5)`,
        [invoice.id, item.description, item.quantity, item.unit_price, item.quantity * item.unit_price]
      );
    }

    await client.query('COMMIT');
    res.status(201).json({ invoice });
  } catch (err) {
    await client.query('ROLLBACK');
    next(err);
  } finally {
    client.release();
  }
});

router.get('/invoices/:id', async (req, res, next) => {
  try {
    const { rows: [invoice] } = await pool.query(
      `SELECT * FROM invoices WHERE id = $1 AND provider_id = $2`,
      [req.params.id, req.user.id]
    );
    if (!invoice) return res.status(404).json({ error: 'Invoice not found' });
    const { rows: items } = await pool.query(
      `SELECT * FROM invoice_items WHERE invoice_id = $1 ORDER BY created_at`,
      [req.params.id]
    );
    res.json({ invoice, items });
  } catch (err) { next(err); }
});

router.post('/invoices/:id/items', async (req, res, next) => {
  const client = await pool.connect();
  try {
    const { description, quantity, unit_price } = req.body;
    if (!description || !quantity || unit_price == null) {
      return res.status(400).json({ error: 'description, quantity, and unit_price required' });
    }

    await client.query('BEGIN');

    const { rows: [invoice] } = await client.query(
      `SELECT * FROM invoices WHERE id = $1 AND provider_id = $2 AND status = 'unpaid' FOR UPDATE`,
      [req.params.id, req.user.id]
    );
    if (!invoice) { await client.query('ROLLBACK'); return res.status(404).json({ error: 'Invoice not found or not editable' }); }

    const lineTotal = quantity * unit_price;
    const { rows: [item] } = await client.query(
      `INSERT INTO invoice_items (invoice_id, description, quantity, unit_price, subtotal)
       VALUES ($1, $2, $3, $4, $5) RETURNING *`,
      [req.params.id, description, quantity, unit_price, lineTotal]
    );

    const { rows: [updated] } = await client.query(
      `UPDATE invoices
       SET subtotal   = subtotal + $2,
           tax_amount = (subtotal + $2) * (tax_rate / 100),
           total      = (subtotal + $2) * (1 + tax_rate / 100)
       WHERE id = $1 RETURNING *`,
      [req.params.id, lineTotal]
    );

    await client.query('COMMIT');
    res.status(201).json({ item, invoice: updated });
  } catch (err) {
    await client.query('ROLLBACK');
    next(err);
  } finally {
    client.release();
  }
});

router.put('/invoices/:id/mark-paid', async (req, res, next) => {
  try {
    const { rows: [existing] } = await pool.query(
      `SELECT status FROM invoices WHERE id = $1 AND provider_id = $2`,
      [req.params.id, req.user.id]
    );
    if (!existing) return res.status(404).json({ error: 'Invoice not found' });
    if (existing.status === 'paid') return res.status(409).json({ error: 'Invoice already paid' });

    const { rows: [invoice] } = await pool.query(
      `UPDATE invoices SET status = 'paid', paid_at = NOW()
       WHERE id = $1 AND provider_id = $2 RETURNING *`,
      [req.params.id, req.user.id]
    );
    res.json({ invoice });
  } catch (err) { next(err); }
});

router.delete('/invoices/:id', async (req, res, next) => {
  try {
    const { rows: [existing] } = await pool.query(
      `SELECT status FROM invoices WHERE id = $1 AND provider_id = $2`,
      [req.params.id, req.user.id]
    );
    if (!existing) return res.status(404).json({ error: 'Invoice not found' });
    if (existing.status !== 'unpaid') return res.status(409).json({ error: 'Only unpaid invoices can be deleted' });

    await pool.query('DELETE FROM invoices WHERE id = $1 AND provider_id = $2', [req.params.id, req.user.id]);
    res.json({ deleted: true });
  } catch (err) { next(err); }
});

// ─── ANALYTICS: REVENUE ───────────────────────────────────────────────────────
// F-068: TODO — revenue aggregation logic is duplicated in pro-doctor.routes.js.
//               Extract shared logic into a utils/revenueAnalytics.js helper.

router.get('/analytics/revenue', async (req, res, next) => {
  try {
    const { rows } = await pool.query(
      `SELECT DATE_TRUNC('month', issue_date) AS month,
              SUM(total) AS revenue,
              COUNT(*) AS invoice_count
       FROM invoices
       WHERE provider_id = $1 AND status = 'paid'
       GROUP BY 1
       ORDER BY 1 DESC
       LIMIT 12`,
      [req.user.id]
    );
    res.json({ revenue: rows });
  } catch (err) { next(err); }
});

module.exports = router;

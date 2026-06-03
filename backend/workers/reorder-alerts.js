'use strict';

const { pool } = require('../config/database');
const { sendPushToUser } = require('../utils/fcm');

const POLL_INTERVAL_MS = 24 * 60 * 60 * 1000;

const metrics = {
  firedCount: 0,
  errorCount: 0,
  lastRunAt: null,
  lastError: null,
};

const logger = {
  info:  (msg, ctx = {}) =>
    process.stdout.write(JSON.stringify({ level: 'info',  msg, ...ctx, ts: new Date().toISOString() }) + '\n'),
  error: (msg, ctx = {}) =>
    process.stderr.write(JSON.stringify({ level: 'error', msg, ...ctx, ts: new Date().toISOString() }) + '\n'),
};

async function scanReorderAlerts() {
  metrics.lastRunAt = new Date().toISOString();
  try {
    const { rows } = await pool.query(
      `SELECT pra.id, pra.pharmacy_id, pra.inventory_item_id, pra.threshold_quantity,
              pi.quantity_in_stock, pi.medication_name, ph.user_id
       FROM pharmacy_reorder_alerts pra
       JOIN pharmacy_inventory pi ON pi.id = pra.inventory_item_id
       JOIN pharmacies ph ON ph.id = pra.pharmacy_id
       WHERE pra.is_active = true
         AND pi.quantity_in_stock <= pra.threshold_quantity
         AND (pra.last_alerted_at IS NULL OR pra.last_alerted_at < NOW() - INTERVAL '24 hours')`
    );

    for (const row of rows) {
      try {
        const title = 'Reorder Alert';
        const message = `${row.medication_name} is low (${row.quantity_in_stock} left, threshold: ${row.threshold_quantity})`;

        await pool.query(
          `INSERT INTO notifications (user_id, type, title, message)
           VALUES ($1, 'alert', $2, $3)`,
          [row.user_id, title, message]
        );

        await sendPushToUser(row.user_id, title, message);

        await pool.query(
          `UPDATE pharmacy_reorder_alerts SET last_alerted_at = NOW() WHERE id = $1`,
          [row.id]
        );

        metrics.firedCount += 1;
        logger.info('reorder alert sent', { alertId: row.id, userId: row.user_id, medication: row.medication_name });
      } catch (err) {
        metrics.errorCount += 1;
        metrics.lastError = err.message;
        logger.error('reorder alert send failed', { alertId: row.id, error: err.message });
      }
    }
  } catch (err) {
    metrics.errorCount += 1;
    metrics.lastError = err.message;
    logger.error('reorder alerts scan error', { error: err.message });
  }
}

function getMetrics() {
  return { ...metrics };
}

function startReorderAlertsWorker() {
  scanReorderAlerts();
  setInterval(scanReorderAlerts, POLL_INTERVAL_MS);
}

module.exports = { startReorderAlertsWorker, getMetrics, scanReorderAlerts };

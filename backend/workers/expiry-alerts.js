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

async function scanExpiryAlerts() {
  metrics.lastRunAt = new Date().toISOString();
  try {
    const { rows } = await pool.query(
      `SELECT pi.id, pi.medication_name, pi.expiry_date, pi.pharmacy_id, p.user_id
       FROM pharmacy_inventory pi
       JOIN pharmacies p ON p.id = pi.pharmacy_id
       WHERE pi.expiry_date <= NOW() + INTERVAL '30 days'
         AND pi.expiry_date > NOW()
         AND NOT EXISTS (
           SELECT 1 FROM notifications n
           WHERE n.user_id = p.user_id
             AND n.type = 'alert'
             AND n.message LIKE '%' || pi.medication_name || '%expiry%'
             AND n.created_at > NOW() - INTERVAL '7 days'
         )`
    );

    for (const row of rows) {
      try {
        const expiryStr = new Date(row.expiry_date).toISOString().split('T')[0];
        const title = 'Expiry Alert';
        const message = `${row.medication_name} expires on ${expiryStr}`;

        await pool.query(
          `INSERT INTO notifications (user_id, type, title, message)
           VALUES ($1, 'alert', $2, $3)`,
          [row.user_id, title, message]
        );

        await sendPushToUser(row.user_id, title, message);

        metrics.firedCount += 1;
        logger.info('expiry alert sent', { inventoryId: row.id, userId: row.user_id, medication: row.medication_name });
      } catch (err) {
        metrics.errorCount += 1;
        metrics.lastError = err.message;
        logger.error('expiry alert send failed', { inventoryId: row.id, error: err.message });
      }
    }
  } catch (err) {
    metrics.errorCount += 1;
    metrics.lastError = err.message;
    logger.error('expiry alerts scan error', { error: err.message });
  }
}

function getMetrics() {
  return { ...metrics };
}

function startExpiryAlertsWorker() {
  scanExpiryAlerts();
  setInterval(scanExpiryAlerts, POLL_INTERVAL_MS);
}

module.exports = { startExpiryAlertsWorker, getMetrics, scanExpiryAlerts };

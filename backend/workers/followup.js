'use strict';

const { query } = require('../config/database');
const { sendPushToUser } = require('../utils/fcm');

const SCAN_INTERVAL_MS    = 60 * 1000;           // 1 min — discover newly inserted rows
const CLEANUP_INTERVAL_MS = 24 * 60 * 60 * 1000; // 24 hours — purge old fired rows
const LOOKAHEAD_PARAM     = '1 hour';             // schedule timers up to 1 hour ahead
const RETENTION_DAYS      = 90;

const scheduled = new Set(); // reminder IDs with a pending setTimeout

// ── Observability counters ──
const metrics = {
  firedCount: 0,
  errorCount: 0,
  lastRunAt: null,
  lastError: null,
  purgedCount: 0,
  lastPurgeAt: null,
  lastPurgeError: null,
};

const logger = {
  info:  (msg, ctx = {}) =>
    process.stdout.write(JSON.stringify({ level: 'info',  msg, ...ctx, ts: new Date().toISOString() }) + '\n'),
  warn:  (msg, ctx = {}) =>
    process.stderr.write(JSON.stringify({ level: 'warn',  msg, ...ctx, ts: new Date().toISOString() }) + '\n'),
  error: (msg, ctx = {}) =>
    process.stderr.write(JSON.stringify({ level: 'error', msg, ...ctx, ts: new Date().toISOString() }) + '\n'),
};

async function fireReminder(row) {
  try {
    // Atomic claim — only the replica that flips fired false→true sends the push.
    // Prevents duplicate sends across multiple worker replicas.
    const claim = await query(
      'UPDATE followup_reminders SET fired = true WHERE id = $1 AND fired = false RETURNING id',
      [row.id]
    );
    if (claim.rows.length === 0) {
      logger.info('followup already claimed', { reminderId: row.id });
      return;
    }
    await sendPushToUser(
      row.patient_id,
      'Follow-up Reminder',
      'Your doctor scheduled a follow-up visit. Tap to book your appointment.'
    );
    metrics.firedCount += 1;
    logger.info('followup fired', { reminderId: row.id, patientId: row.patient_id });
  } catch (err) {
    metrics.errorCount += 1;
    metrics.lastError = err.message;
    logger.error('followup fire failed', { reminderId: row.id, error: err.message });
  } finally {
    scheduled.delete(row.id);
  }
}

function scheduleReminder(row) {
  if (scheduled.has(row.id)) return;
  const delayMs = Math.max(0, new Date(row.fire_at).getTime() - Date.now());
  scheduled.add(row.id);
  setTimeout(() => fireReminder(row), delayMs);
  logger.info('followup scheduled', { reminderId: row.id, fireAt: row.fire_at, delayMs });
}

async function scanAndSchedule() {
  metrics.lastRunAt = new Date().toISOString();
  try {
    const { rows } = await query(
      `SELECT id, patient_id, fire_at FROM followup_reminders
       WHERE fired = false AND fire_at <= NOW() + $1::INTERVAL
       LIMIT 500`,
      [LOOKAHEAD_PARAM]
    );
    for (const row of rows) {
      scheduleReminder(row);
    }
  } catch (err) {
    metrics.errorCount += 1;
    metrics.lastError = err.message;
    logger.error('followup scan error', { error: err.message });
  }
}

async function purgeOldFiredReminders() {
  metrics.lastPurgeAt = new Date().toISOString();
  try {
    const { rowCount } = await query(
      `DELETE FROM followup_reminders
       WHERE fired = true AND fire_at < NOW() - $1::INTERVAL`,
      [`${RETENTION_DAYS} days`]
    );
    metrics.purgedCount += rowCount || 0;
    metrics.lastPurgeError = null;
    logger.info('followup reminders purge complete', { deletedThisRun: rowCount, totalPurged: metrics.purgedCount });
  } catch (err) {
    metrics.lastPurgeError = err.message;
    logger.error('followup reminders purge failed', { error: err.message });
  }
}

function getMetrics() {
  return {
    firedCount: metrics.firedCount,
    errorCount: metrics.errorCount,
    lastRunAt: metrics.lastRunAt,
    lastError: metrics.lastError,
    scheduledPending: scheduled.size,
    purgedCount: metrics.purgedCount,
    lastPurgeAt: metrics.lastPurgeAt,
    lastPurgeError: metrics.lastPurgeError,
  };
}

function startFollowupWorker() {
  scanAndSchedule();
  setInterval(scanAndSchedule, SCAN_INTERVAL_MS);
  purgeOldFiredReminders();
  setInterval(purgeOldFiredReminders, CLEANUP_INTERVAL_MS);
}

module.exports = { startFollowupWorker, getMetrics, fireReminder, scheduleReminder, scanAndSchedule, purgeOldFiredReminders, logger, _scheduled: scheduled };

'use strict';

const { query } = require('../config/database');

// Run once every 24 hours
const SCAN_INTERVAL_MS = 24 * 60 * 60 * 1000;
// Documented erasure window — must match the INTERVAL in gdpr.routes.js DELETE /api/gdpr/delete
// and the DEFAULT on data_deletion_requests.scheduled_wipe_at (migration 024).
const RETENTION_DAYS = 30;

const metrics = {
  lastRunAt: null,
  lastPurgedCount: 0,
  totalPurged: 0,
  lastErrorCount: 0,
  errors: [],
};

const logger = {
  info:  (msg, ctx = {}) =>
    process.stdout.write(JSON.stringify({ level: 'info',  msg, ...ctx, ts: new Date().toISOString() }) + '\n'),
  warn:  (msg, ctx = {}) =>
    process.stderr.write(JSON.stringify({ level: 'warn',  msg, ...ctx, ts: new Date().toISOString() }) + '\n'),
  error: (msg, ctx = {}) =>
    process.stderr.write(JSON.stringify({ level: 'error', msg, ...ctx, ts: new Date().toISOString() }) + '\n'),
};

/**
 * Anonymize / delete all PII for a single user_id within a DB transaction.
 * Cascading deletes are used where FK ON DELETE CASCADE is defined; otherwise
 * we anonymize in-place so audit_logs / deletion_requests records are preserved
 * for compliance evidence.
 */
async function purgeUser(userId, requestId) {
  const client = await (require('../config/database').pool).connect();
  try {
    await client.query('BEGIN');

    // 1. Anonymize the core users row — do NOT hard-delete so FK chains stay intact
    await client.query(
      `UPDATE users SET
         email             = 'deleted_' || $1 || '@purged.invalid',
         password_hash     = '[PURGED]',
         refresh_token_hash = NULL,
         fcm_token          = NULL,
         is_active          = false,
         failed_login_count = 0,
         locked_until       = NULL
       WHERE id = $1`,
      [userId]
    );

    // 2. Wipe user_profiles PII
    await client.query(
      `UPDATE user_profiles SET
         first_name   = '[PURGED]',
         last_name    = '[PURGED]',
         phone        = NULL,
         date_of_birth = NULL,
         gender        = NULL,
         blood_type    = NULL,
         city          = NULL,
         country       = NULL,
         profile_photo_url = NULL
       WHERE user_id = $1`,
      [userId]
    );

    // 3. Delete personal health data tables
    await client.query('DELETE FROM user_consents       WHERE user_id   = $1', [userId]);
    await client.query('DELETE FROM insurance_info      WHERE user_id   = $1', [userId]);
    await client.query('DELETE FROM medications         WHERE patient_id = $1', [userId]);
    await client.query('DELETE FROM reports             WHERE patient_id = $1', [userId]);
    await client.query('DELETE FROM notifications       WHERE user_id   = $1', [userId]);

    // 4. Anonymize appointments (preserve records for clinical audit, wipe PII link)
    await client.query(
      `UPDATE appointments SET notes = '[PURGED]' WHERE patient_id = $1`,
      [userId]
    );

    // 5. Mark the deletion request as completed
    await client.query(
      `UPDATE data_deletion_requests
          SET status = 'completed', completed_at = NOW()
        WHERE id = $1`,
      [requestId]
    );

    await client.query('COMMIT');
    logger.info('gdpr purge completed', { userId, requestId });
    return true;
  } catch (err) {
    await client.query('ROLLBACK');
    logger.error('gdpr purge failed', { userId, requestId, error: err.message });
    metrics.errors.push({ userId, requestId, error: err.message, at: new Date().toISOString() });
    if (metrics.errors.length > 100) metrics.errors.shift(); // cap ring-buffer
    return false;
  } finally {
    client.release();
  }
}

async function runPurgeCycle() {
  metrics.lastRunAt = new Date().toISOString();
  metrics.lastPurgedCount = 0;
  metrics.lastErrorCount  = 0;

  let rows;
  try {
    const result = await query(
      `SELECT id, user_id FROM data_deletion_requests
        WHERE status = 'pending'
          AND scheduled_wipe_at <= NOW()
        LIMIT 500`
    );
    rows = result.rows;
  } catch (err) {
    logger.error('gdpr purge scan failed', { error: err.message });
    return;
  }

  if (rows.length === 0) {
    logger.info('gdpr purge scan: nothing to purge');
    return;
  }

  logger.info('gdpr purge scan: found candidates', { count: rows.length });

  for (const row of rows) {
    const ok = await purgeUser(row.user_id, row.id);
    if (ok) {
      metrics.lastPurgedCount += 1;
      metrics.totalPurged     += 1;
    } else {
      metrics.lastErrorCount  += 1;
    }
  }

  logger.info('gdpr purge cycle done', {
    purged: metrics.lastPurgedCount,
    errors: metrics.lastErrorCount,
    totalPurged: metrics.totalPurged,
  });
}

function startGdprPurgeWorker() {
  logger.info('gdpr purge worker started', { intervalMs: SCAN_INTERVAL_MS, retentionDays: RETENTION_DAYS });
  // Run immediately at startup, then on schedule
  runPurgeCycle();
  setInterval(runPurgeCycle, SCAN_INTERVAL_MS);
}

function getMetrics() {
  return { ...metrics };
}

module.exports = { startGdprPurgeWorker, getMetrics, runPurgeCycle, purgeUser };

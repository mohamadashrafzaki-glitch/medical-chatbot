'use strict';

const { query } = require('../config/database');

const INTERVAL_MS = 24 * 60 * 60 * 1000; // 24 hours

const logger = {
  info:  (msg, ctx = {}) =>
    process.stdout.write(JSON.stringify({ level: 'info',  msg, ...ctx, ts: new Date().toISOString() }) + '\n'),
  warn:  (msg, ctx = {}) =>
    process.stderr.write(JSON.stringify({ level: 'warn',  msg, ...ctx, ts: new Date().toISOString() }) + '\n'),
  error: (msg, ctx = {}) =>
    process.stderr.write(JSON.stringify({ level: 'error', msg, ...ctx, ts: new Date().toISOString() }) + '\n'),
};

const metrics = {
  deletedCount: 0,
  lastRunAt: null,
  lastError: null,
};

async function purgeOldAuditLogs() {
  try {
    const { rowCount } = await query(
      `DELETE FROM audit_logs WHERE created_at < NOW() - INTERVAL '2 years'`
    );
    metrics.deletedCount += rowCount || 0;
    metrics.lastRunAt = new Date().toISOString();
    metrics.lastError = null;
    logger.info('audit retention purge complete', { deletedThisRun: rowCount, totalDeleted: metrics.deletedCount });
  } catch (err) {
    metrics.lastError = err.message;
    metrics.lastRunAt = new Date().toISOString();
    logger.error('audit retention purge failed', { error: err.message });
  }
}

function startAuditRetentionWorker() {
  purgeOldAuditLogs();
  setInterval(purgeOldAuditLogs, INTERVAL_MS);
}

function getMetrics() {
  return { ...metrics };
}

module.exports = { startAuditRetentionWorker, getMetrics, purgeOldAuditLogs };

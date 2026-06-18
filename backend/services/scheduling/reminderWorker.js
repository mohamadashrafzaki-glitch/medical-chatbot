'use strict';
/**
 * Persistent notification loop. Ticks every 60s, finds doses whose
 * next_reminder_at has elapsed, and re-pings the patient until the dose is
 * marked taken/skipped or reminder_max_attempts is hit (→ missed).
 *
 * DB bookkeeping runs inside a transaction with FOR UPDATE SKIP LOCKED so
 * multiple API instances never double-fire. Pushes/sockets fire AFTER commit.
 */

const { pool } = require('../../config/database');
const { mapRuleRow } = require('./scheduleRepository');
const { computeReminder } = require('./computeNextDose');
const { sendPushToUser } = require('../../utils/fcm');
const { emitToUser } = require('../../utils/realtime');
const logger = require('../../utils/logger');

const TICK_MS = 60 * 1000;
const BATCH = 100;

/** One worker tick. Returns the dispatch actions taken (for tests). */
async function reminderTick(app, now = new Date()) {
  const client = await pool.connect();
  const dispatch = []; // { patientId, doseId, medicationName, action }
  try {
    await client.query('BEGIN');
    const due = await client.query(
      `SELECT d.*, m.name AS medication_name,
              r.reminder_interval_minutes, r.reminder_max_attempts,
              r.escalate_to_caregiver
       FROM medication_dose_instances d
       JOIN medications m ON m.id = d.medication_id
       JOIN medication_schedule_rules r ON r.id = d.rule_id
       WHERE d.status IN ('pending','snoozed') AND d.next_reminder_at <= $1
       ORDER BY d.next_reminder_at
       LIMIT ${BATCH}
       FOR UPDATE OF d SKIP LOCKED`, [now]);

    for (const row of due.rows) {
      const rule = mapRuleRow(row);
      const rem = computeReminder({ reminderCount: row.reminder_count }, rule, now);

      if (rem.action === 'miss') {
        await client.query(
          `UPDATE medication_dose_instances
           SET status = 'missed', next_reminder_at = NULL, updated_at = NOW()
           WHERE id = $1`, [row.id]);
        dispatch.push({
          patientId: row.patient_id, doseId: row.id,
          medicationName: row.medication_name, action: 'miss',
          escalate: row.escalate_to_caregiver,
        });
      } else {
        await client.query(
          `UPDATE medication_dose_instances
           SET reminder_count = $1, next_reminder_at = $2, updated_at = NOW()
           WHERE id = $3`, [rem.reminderCount, rem.nextReminderAt, row.id]);
        dispatch.push({
          patientId: row.patient_id, doseId: row.id,
          medicationName: row.medication_name, action: 'ping',
          attempt: rem.reminderCount,
        });
      }
    }
    await client.query('COMMIT');
  } catch (err) {
    await client.query('ROLLBACK');
    logger.error({ msg: 'reminderTick failed', error: err.message });
    client.release();
    return [];
  }
  client.release();

  // Side effects after commit — never hold the row lock during network I/O.
  for (const d of dispatch) {
    try {
      if (d.action === 'ping') {
        const title = 'Medication reminder';
        const body = `Time to take ${d.medicationName}. Tap when taken.`;
        await sendPushToUser(d.patientId, title, body, {
          type: 'medication', doseId: d.doseId, attempt: d.attempt,
        });
        await pool.query(
          `INSERT INTO notifications (user_id, type, title, message, icon_name)
           VALUES ($1,'medication',$2,$3,'Pill')`, [d.patientId, title, body]);
        emitToUser(app, d.patientId, 'medication_reminder',
          { doseId: d.doseId, medication: d.medicationName, attempt: d.attempt });
      } else { // miss
        emitToUser(app, d.patientId, 'medication_missed',
          { doseId: d.doseId, medication: d.medicationName });
        // caregiver escalation deferred to v2 (column reserved)
      }
    } catch (err) {
      logger.error({ msg: 'reminder dispatch failed', doseId: d.doseId, error: err.message });
    }
  }
  return dispatch;
}

let timer = null;
function startReminderWorker(app) {
  if (timer) return;
  timer = setInterval(() => {
    reminderTick(app).catch(err =>
      logger.error({ msg: 'reminder worker tick error', error: err.message }));
  }, TICK_MS);
  if (timer.unref) timer.unref();
  logger.info({ msg: `Medication reminder worker started (${TICK_MS / 1000}s tick)` });
}

function stopReminderWorker() {
  if (timer) { clearInterval(timer); timer = null; }
}

module.exports = { reminderTick, startReminderWorker, stopReminderWorker, TICK_MS };

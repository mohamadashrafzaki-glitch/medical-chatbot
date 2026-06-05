'use strict';

const { query } = require('../config/database');
const { sendPushToUser } = require('../utils/fcm');

const SCAN_INTERVAL_MS = 5 * 60 * 1000; // 5 minutes

const logger = {
  info:  (msg, ctx = {}) =>
    process.stdout.write(JSON.stringify({ level: 'info',  msg, ...ctx, ts: new Date().toISOString() }) + '\n'),
  error: (msg, ctx = {}) =>
    process.stderr.write(JSON.stringify({ level: 'error', msg, ...ctx, ts: new Date().toISOString() }) + '\n'),
};

async function fireDueReminders() {
  let rows;
  try {
    const result = await query(
      `SELECT ar.id, ar.appointment_id, ar.patient_id, ar.stage,
              up.first_name AS doctor_first, up.last_name AS doctor_last
       FROM appointment_reminders ar
       JOIN appointments a ON a.id = ar.appointment_id
       JOIN doctors d ON d.id = a.doctor_id
       JOIN user_profiles up ON up.user_id = d.user_id
       WHERE ar.remind_at <= NOW()
         AND ar.sent_at IS NULL
         AND ar.is_cancelled = false`
    );
    rows = result.rows;
  } catch (err) {
    logger.error('appointment reminder scan failed', { error: err.message });
    return;
  }

  for (const row of rows) {
    try {
      const doctorName = `Dr. ${row.doctor_first || ''} ${row.doctor_last || ''}`.trim();
      const timeLabel = row.stage === '24h' ? '24 hours' : row.stage === '2h' ? '2 hours' : '30 minutes';
      await sendPushToUser(
        row.patient_id,
        'Appointment Reminder',
        `Your appointment with ${doctorName} is in ${timeLabel}.`
      );
      await query(
        `UPDATE appointment_reminders SET sent_at = NOW() WHERE id = $1`,
        [row.id]
      );
      logger.info('appointment reminder sent', { reminderId: row.id, stage: row.stage });
    } catch (err) {
      logger.error('appointment reminder send failed', { reminderId: row.id, error: err.message });
    }
  }
}

function startAppointmentReminderWorker() {
  logger.info('appointment reminder worker started');
  setInterval(fireDueReminders, SCAN_INTERVAL_MS);
  fireDueReminders().catch(() => {}); // run immediately on start
}

module.exports = { startAppointmentReminderWorker };

const { query } = require('../config/database');
const { sendPushToUser } = require('../utils/fcm');

const POLL_INTERVAL_MS = 5 * 60 * 1000; // 5 minutes

async function runFollowupBatch() {
  try {
    const due = await query(
      `SELECT id, patient_id FROM followup_reminders
       WHERE fired = false AND fire_at <= NOW()
       LIMIT 100`
    );
    if (due.rows.length === 0) return;

    for (const row of due.rows) {
      try {
        await sendPushToUser(row.patient_id, 'Follow-up Reminder', 'Your doctor scheduled a follow-up visit. Tap to book your appointment.');
        await query('UPDATE followup_reminders SET fired = true WHERE id = $1', [row.id]);
      } catch (err) {
        console.error(`followup worker: failed for reminder ${row.id}:`, err.message);
      }
    }
  } catch (err) {
    console.error('followup worker: batch error:', err.message);
  }
}

function startFollowupWorker() {
  runFollowupBatch();
  setInterval(runFollowupBatch, POLL_INTERVAL_MS);
}

module.exports = { startFollowupWorker };

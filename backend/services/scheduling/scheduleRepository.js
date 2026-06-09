'use strict';
/**
 * Data access + transactional orchestration for dynamic medication scheduling.
 * Pure dose math lives in computeNextDose.js; this file owns DB I/O only.
 */

const { pool, query } = require('../../config/database');
const { encryptField, decryptField } = require('../../utils/fieldEncryption');
const { computeNextDoseTime } = require('./computeNextDose');

// ── mappers ────────────────────────────────────────────────────────────────

/** snake_case rule row → camelCase shape consumed by computeNextDose. */
function mapRuleRow(r) {
  return {
    id: r.id,
    medicationId: r.medication_id,
    patientId: r.patient_id,
    paradigm: r.paradigm,
    intervalMinutes: r.interval_minutes,
    driftCapMinutes: r.drift_cap_minutes,
    respectSleepWindow: r.respect_sleep_window,
    anchorPoints: r.anchor_points || [],
    anchorOffsetMinutes: r.anchor_offset_minutes,
    reminderIntervalMinutes: r.reminder_interval_minutes,
    reminderMaxAttempts: r.reminder_max_attempts,
    escalateToCaregiver: r.escalate_to_caregiver,
    startsOn: r.starts_on,
    endsOn: r.ends_on,
    active: r.active,
  };
}

// ── lifestyle profile (encrypted rhythm) ────────────────────────────────────

const ANCHORS = ['wake', 'breakfast', 'lunch', 'dinner', 'bedtime'];

/** Returns decrypted rhythm shape { timezone, wake, ... } or null. */
async function getDecryptedProfile(patientId, client = null) {
  const exec = client ? (t, p) => client.query(t, p) : query;
  const res = await exec(
    'SELECT * FROM user_lifestyle_profiles WHERE patient_id = $1', [patientId]);
  if (res.rows.length === 0) return null;
  const row = res.rows[0];
  const out = { timezone: row.timezone, mealOffsetMinutes: row.meal_offset_minutes };
  for (const a of ANCHORS) out[a] = decryptField(row[`${a}_time_encrypted`]);
  return out;
}

/** Upsert encrypted rhythm. times = { wake, breakfast, lunch, dinner, bedtime } "HH:MM". */
async function upsertProfile(patientId, { timezone, times, mealOffsetMinutes }) {
  const enc = {};
  for (const a of ANCHORS) enc[a] = times[a] ? encryptField(times[a]) : null;
  const res = await query(
    `INSERT INTO user_lifestyle_profiles
       (patient_id, timezone, wake_time_encrypted, breakfast_time_encrypted,
        lunch_time_encrypted, dinner_time_encrypted, bedtime_time_encrypted,
        meal_offset_minutes, onboarded_at)
     VALUES ($1,$2,$3,$4,$5,$6,$7,$8,NOW())
     ON CONFLICT (patient_id) DO UPDATE SET
       timezone = EXCLUDED.timezone,
       wake_time_encrypted = EXCLUDED.wake_time_encrypted,
       breakfast_time_encrypted = EXCLUDED.breakfast_time_encrypted,
       lunch_time_encrypted = EXCLUDED.lunch_time_encrypted,
       dinner_time_encrypted = EXCLUDED.dinner_time_encrypted,
       bedtime_time_encrypted = EXCLUDED.bedtime_time_encrypted,
       meal_offset_minutes = EXCLUDED.meal_offset_minutes,
       onboarded_at = COALESCE(user_lifestyle_profiles.onboarded_at, NOW()),
       updated_at = NOW()
     RETURNING id, onboarded_at`,
    [patientId, timezone || 'UTC', enc.wake, enc.breakfast, enc.lunch,
     enc.dinner, enc.bedtime, mealOffsetMinutes ?? 30]);
  return res.rows[0];
}

// ── rules + dose materialization ────────────────────────────────────────────

async function createRule(patientId, medicationId, rule) {
  const res = await query(
    `INSERT INTO medication_schedule_rules
       (medication_id, patient_id, paradigm, interval_minutes, drift_cap_minutes,
        respect_sleep_window, anchor_points, anchor_offset_minutes,
        reminder_interval_minutes, reminder_max_attempts, escalate_to_caregiver,
        starts_on, ends_on)
     VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13) RETURNING *`,
    [medicationId, patientId, rule.paradigm, rule.intervalMinutes ?? null,
     rule.driftCapMinutes ?? 120, rule.respectSleepWindow ?? true,
     rule.anchorPoints ?? [], rule.anchorOffsetMinutes ?? -30,
     rule.reminderIntervalMinutes ?? 10, rule.reminderMaxAttempts ?? 6,
     rule.escalateToCaregiver ?? false, rule.startsOn, rule.endsOn ?? null]);
  return mapRuleRow(res.rows[0]);
}

/**
 * Insert a dose instance. Idempotent on (rule_id, expected_at).
 * Arms the persistent notification loop by setting next_reminder_at = expected_at.
 * @returns {object|null} inserted row, or null if it already existed.
 */
async function materializeDose(rule, dose, client = null) {
  const exec = client ? (t, p) => client.query(t, p) : query;
  const res = await exec(
    `INSERT INTO medication_dose_instances
       (rule_id, medication_id, patient_id, expected_at, scheduled_at,
        anchor, shifted_from, next_reminder_at)
     VALUES ($1,$2,$3,$4,$5,$6,$7,$5)
     ON CONFLICT (rule_id, expected_at) DO NOTHING
     RETURNING *`,
    [rule.id, rule.medicationId, rule.patientId,
     dose.expectedAt, dose.scheduledAt, dose.anchor ?? null, dose.shiftedFrom ?? null]);
  return res.rows[0] || null;
}

/** Denormalized cache on medications.next_dose_time for fast list reads. */
async function cacheNextDose(medicationId, scheduledAt, client = null) {
  const exec = client ? (t, p) => client.query(t, p) : query;
  await exec('UPDATE medications SET next_dose_time = $1, updated_at = NOW() WHERE id = $2',
    [scheduledAt, medicationId]);
}

// ── the "taken" transition: closes loop + computes the shift ────────────────

/**
 * Mark a dose taken, append the immutable log, and materialize the next dose
 * shifted from the ACTUAL ingestion time. Single transaction, row-locked.
 * @returns {{status:string, dose:object, next:object|null}}
 */
async function markDoseTaken(doseId, patientId, takenAt = new Date()) {
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    const lock = await client.query(
      `SELECT * FROM medication_dose_instances
       WHERE id = $1 AND patient_id = $2 FOR UPDATE`, [doseId, patientId]);
    if (lock.rows.length === 0) {
      await client.query('ROLLBACK');
      return { status: 'not_found', dose: null, next: null };
    }
    const dose = lock.rows[0];
    if (dose.status === 'taken') {           // idempotent — double tap safe
      await client.query('ROLLBACK');
      return { status: 'already_taken', dose, next: null };
    }

    await client.query(
      `UPDATE medication_dose_instances
       SET status = 'taken', taken_at = $1, next_reminder_at = NULL, updated_at = NOW()
       WHERE id = $2`, [takenAt, doseId]);

    await client.query(
      'INSERT INTO medication_logs (medication_id, patient_id, taken_at, was_taken) VALUES ($1,$2,$3,true)',
      [dose.medication_id, patientId, takenAt]);

    const ruleRes = await client.query(
      'SELECT * FROM medication_schedule_rules WHERE id = $1', [dose.rule_id]);
    const rule = mapRuleRow(ruleRes.rows[0]);
    const profile = await getDecryptedProfile(patientId, client);

    let nextInstance = null;
    if (rule.active) {
      const next = computeNextDoseTime(rule, takenAt, profile, takenAt, dose.expected_at);
      if (next) {
        next.shiftedFrom = dose.scheduled_at; // audit the original plan
        nextInstance = await materializeDose(rule, next, client);
        await cacheNextDose(dose.medication_id, next.scheduledAt, client);
      } else {
        await cacheNextDose(dose.medication_id, null, client);
      }
    }

    await client.query('COMMIT');
    return { status: 'taken', dose, next: nextInstance };
  } catch (err) {
    await client.query('ROLLBACK');
    throw err;
  } finally {
    client.release();
  }
}

async function skipDose(doseId, patientId) {
  const res = await query(
    `UPDATE medication_dose_instances
     SET status = 'skipped', next_reminder_at = NULL, updated_at = NOW()
     WHERE id = $1 AND patient_id = $2 AND status IN ('pending','snoozed')
     RETURNING *`, [doseId, patientId]);
  return res.rows[0] || null;
}

async function listDoses(patientId, fromIso, toIso) {
  const res = await query(
    `SELECT d.*, m.name AS medication_name, m.dosage
     FROM medication_dose_instances d
     JOIN medications m ON m.id = d.medication_id
     WHERE d.patient_id = $1 AND d.scheduled_at >= $2 AND d.scheduled_at <= $3
     ORDER BY d.scheduled_at`, [patientId, fromIso, toIso]);
  return res.rows;
}

module.exports = {
  mapRuleRow, getDecryptedProfile, upsertProfile,
  createRule, materializeDose, cacheNextDose,
  markDoseTaken, skipDose, listDoses,
};

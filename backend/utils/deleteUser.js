/**
 * Hard-delete a user and all their data from the database.
 * Appointments are preserved with patient_id/doctor_id NULLed (via FK ON DELETE SET NULL).
 * Everything else referencing the account is removed.
 *
 * Must be called inside a BEGIN transaction — caller owns the client.
 *
 * @param {import('pg').PoolClient} client
 * @param {string} userId
 */
async function hardDeleteUser(client, userId) {
  // ── Nullify nullable FKs that have no ON DELETE action ───────────────────
  await client.query('UPDATE audit_logs SET user_id = NULL WHERE user_id = $1', [userId]);
  await client.query('UPDATE report_attachments SET uploaded_by = NULL WHERE uploaded_by = $1', [userId]);
  await client.query('UPDATE family_members SET member_user_id = NULL WHERE member_user_id = $1', [userId]);

  // ── Patient-owned tables with RESTRICT FK (must delete before user row) ──
  await client.query('DELETE FROM referrals WHERE patient_id = $1', [userId]);
  await client.query('DELETE FROM chat_summaries WHERE patient_id = $1', [userId]);
  await client.query('DELETE FROM medication_logs WHERE patient_id = $1', [userId]);
  await client.query('DELETE FROM lab_results WHERE patient_id = $1', [userId]);
  await client.query('DELETE FROM data_deletion_requests WHERE user_id = $1', [userId]);

  // ── Doctor-owned tables with RESTRICT FK ─────────────────────────────────
  await client.query(
    'DELETE FROM prescriptions WHERE doctor_id IN (SELECT id FROM doctors WHERE user_id = $1)',
    [userId]
  );
  await client.query(
    'DELETE FROM referrals WHERE from_doctor_id IN (SELECT id FROM doctors WHERE user_id = $1)',
    [userId]
  );
  await client.query(
    'UPDATE referrals SET to_doctor_id = NULL WHERE to_doctor_id IN (SELECT id FROM doctors WHERE user_id = $1)',
    [userId]
  );
  await client.query(
    'UPDATE lab_orders SET referring_doctor_id = NULL WHERE referring_doctor_id IN (SELECT id FROM doctors WHERE user_id = $1)',
    [userId]
  );

  // ── Lab-owned tables with RESTRICT FK ────────────────────────────────────
  await client.query(
    'DELETE FROM lab_orders WHERE lab_id IN (SELECT id FROM labs WHERE user_id = $1)',
    [userId]
  );
  await client.query(
    'UPDATE referrals SET to_lab_id = NULL WHERE to_lab_id IN (SELECT id FROM labs WHERE user_id = $1)',
    [userId]
  );

  // ── Pharmacy-owned tables with RESTRICT FK ────────────────────────────────
  await client.query(
    'DELETE FROM refill_orders WHERE pharmacy_id IN (SELECT id FROM pharmacies WHERE user_id = $1)',
    [userId]
  );

  // ── Staff assignment rows where this user is the staff member ─────────────
  // ON DELETE SET NULL keeps the entity_staff row alive (orphaned) — delete it explicitly
  await client.query('DELETE FROM entity_staff WHERE staff_user_id = $1', [userId]);

  // ── Delete user (CASCADE + ON DELETE SET NULL handle the rest) ────────────
  await client.query('DELETE FROM users WHERE id = $1', [userId]);
}

module.exports = { hardDeleteUser };

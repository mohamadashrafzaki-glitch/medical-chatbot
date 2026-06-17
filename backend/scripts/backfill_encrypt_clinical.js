#!/usr/bin/env node
/**
 * ONE-OFF backfill: encrypt existing plaintext clinical PII into the
 * *_encrypted columns on user_profiles for rows not yet migrated.
 *
 * Columns handled:
 *   chronic_diseases      -> chronic_diseases_encrypted
 *   previous_operations   -> previous_operations_encrypted
 *   transplants           -> transplants_encrypted
 *
 * Run:
 *   node backend/scripts/backfill_encrypt_clinical.js
 *
 * Run AFTER migration 059 has been applied and the backend deployed.
 * Idempotent / safe to re-run: only fills encrypted columns that are still
 * NULL while the plaintext source is non-NULL. Logs COUNTS only — never the
 * plaintext PII values.
 */

'use strict';

const { pool, query } = require('../config/database');
const { encryptField } = require('../utils/fieldEncryption');

const BATCH_SIZE = 200;

// plaintext source column -> target encrypted column
const FIELDS = [
  { src: 'chronic_diseases',    enc: 'chronic_diseases_encrypted' },
  { src: 'previous_operations', enc: 'previous_operations_encrypted' },
  { src: 'transplants',         enc: 'transplants_encrypted' },
];

const SELECT_SQL = `
  SELECT id,
         chronic_diseases,
         previous_operations,
         transplants
    FROM user_profiles
   WHERE (chronic_diseases IS NOT NULL AND chronic_diseases_encrypted IS NULL)
      OR (previous_operations IS NOT NULL AND previous_operations_encrypted IS NULL)
      OR (transplants IS NOT NULL AND transplants_encrypted IS NULL)
   ORDER BY id
   LIMIT $1 OFFSET $2
`;

function assertKeyPresent() {
  const raw = process.env.AES_ENCRYPTION_KEY;
  if (!raw) throw new Error('AES_ENCRYPTION_KEY is not set — aborting backfill.');
  if (Buffer.from(raw, 'hex').length !== 32) {
    throw new Error('AES_ENCRYPTION_KEY must be 32 bytes (64 hex chars).');
  }
}

async function backfillRow(client, row) {
  const sets = [];
  const params = [];

  for (const { src, enc } of FIELDS) {
    const plaintext = row[src];
    if (plaintext !== null && plaintext !== undefined) {
      const ciphertext = encryptField(plaintext);
      if (ciphertext !== null) {
        params.push(ciphertext);
        // Only fill when target is still NULL (idempotent guard at SQL level).
        sets.push(`${enc} = COALESCE(${enc}, $${params.length})`);
      }
    }
  }

  if (sets.length === 0) return false;

  params.push(row.id);
  await client.query(
    `UPDATE user_profiles SET ${sets.join(', ')} WHERE id = $${params.length}`,
    params
  );
  return true;
}

async function main() {
  assertKeyPresent();

  let scanned = 0;
  let updated = 0;
  let offset = 0;

  const client = await pool.connect();
  try {
    // Page the candidate scan so memory stays O(BATCH_SIZE). The idempotent
    // SQL guard (COALESCE) means OFFSET-based paging is safe here: every UPDATE
    // only fills still-NULL encrypted columns, so already-processed rows do not
    // re-enter the candidate set on subsequent runs.
    for (;;) {
      const { rows } = await query(SELECT_SQL, [BATCH_SIZE, offset]);
      if (rows.length === 0) break;

      scanned += rows.length;

      await client.query('BEGIN');
      try {
        for (const row of rows) {
          const didUpdate = await backfillRow(client, row);
          if (didUpdate) updated += 1;
        }
        await client.query('COMMIT');
      } catch (err) {
        await client.query('ROLLBACK');
        throw err;
      }

      console.log(`[backfill] processed ${scanned} candidate row(s) so far ...`);

      offset += BATCH_SIZE;
      if (rows.length < BATCH_SIZE) break;
    }
  } finally {
    client.release();
  }

  console.log(`[backfill] summary: scanned=${scanned} updated=${updated}`);
}

main()
  .then(async () => {
    await pool.end();
    process.exit(0);
  })
  .catch(async (err) => {
    console.error(`[backfill] FAILED: ${err.message}`);
    try { await pool.end(); } catch (_) { /* ignore */ }
    process.exit(1);
  });

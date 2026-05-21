#!/usr/bin/env node
/**
 * AES-256-CBC key rotation script.
 *
 * Re-encrypts every _encrypted column with a new key while the old key
 * still resolves reads. Safe to re-run: rows already encrypted with the
 * new key are detected and skipped automatically.
 *
 * Usage:
 *   OLD_AES_KEY=<64hex> NEW_AES_KEY=<64hex> DATABASE_URL=<url> \
 *     node backend/scripts/rotate-aes-key.js [--dry-run]
 *
 * See docs/aes-key-rotation.md for the full runbook.
 */

'use strict';

const crypto = require('crypto');
const { Pool } = require('pg');

const DRY_RUN = process.argv.includes('--dry-run');
const ALGORITHM = 'aes-256-cbc';
const BATCH_SIZE = 100;

// All _encrypted columns that need rotation, keyed by table.
// Add entries here whenever a new _encrypted column is added to schema.sql.
const TARGETS = [
  { table: 'user_profiles',      columns: ['emergency_contact_encrypted', 'allergies_encrypted'] },
  { table: 'payment_methods',    columns: ['token_encrypted'] },
  { table: 'pharmacy_inventory', columns: ['batch_number_encrypted', 'supplier_notes_encrypted'] },
];

function parseKey(hexKey, name) {
  if (!hexKey) throw new Error(`${name} env var is not set`);
  const buf = Buffer.from(hexKey, 'hex');
  if (buf.length !== 32) throw new Error(`${name} must be 32 bytes (64 hex chars)`);
  return buf;
}

function decryptWithKey(stored, keyBuf) {
  if (!stored) return null;
  const [ivHex, dataHex] = String(stored).split(':');
  if (!ivHex || !dataHex) return null;
  const decipher = crypto.createDecipheriv(ALGORITHM, keyBuf, Buffer.from(ivHex, 'hex'));
  const dec = Buffer.concat([decipher.update(Buffer.from(dataHex, 'hex')), decipher.final()]);
  return dec.toString('utf8');
}

function encryptWithKey(plaintext, keyBuf) {
  if (plaintext == null) return null;
  const iv = crypto.randomBytes(16);
  const cipher = crypto.createCipheriv(ALGORITHM, keyBuf, iv);
  const enc = Buffer.concat([cipher.update(String(plaintext), 'utf8'), cipher.final()]);
  return `${iv.toString('hex')}:${enc.toString('hex')}`;
}

async function rotateColumn(client, table, column, oldKey, newKey, stats) {
  let offset = 0;
  for (;;) {
    const { rows } = await client.query(
      `SELECT id, ${column} FROM ${table} WHERE ${column} IS NOT NULL ORDER BY id LIMIT $1 OFFSET $2`,
      [BATCH_SIZE, offset]
    );
    if (rows.length === 0) break;

    for (const row of rows) {
      const stored = row[column];

      // Check if already rotated: try new key first.
      let alreadyRotated = false;
      try {
        const check = decryptWithKey(stored, newKey);
        if (check !== null) { alreadyRotated = true; }
      } catch { /* fall through */ }

      if (alreadyRotated) {
        stats.skipped++;
        continue;
      }

      let plaintext;
      try {
        plaintext = decryptWithKey(stored, oldKey);
      } catch (err) {
        console.error(`  WARN: ${table}.${column} id=${row.id} — decrypt with old key failed: ${err.message}`);
        stats.errors++;
        continue;
      }

      if (plaintext === null) {
        console.error(`  WARN: ${table}.${column} id=${row.id} — decrypt returned null (corrupt?)`);
        stats.errors++;
        continue;
      }

      const reEncrypted = encryptWithKey(plaintext, newKey);

      if (!DRY_RUN) {
        await client.query(
          `UPDATE ${table} SET ${column} = $1 WHERE id = $2`,
          [reEncrypted, row.id]
        );
      }

      stats.rotated++;
    }

    offset += rows.length;
    if (rows.length < BATCH_SIZE) break;
  }
}

async function main() {
  const oldKey = parseKey(process.env.OLD_AES_KEY, 'OLD_AES_KEY');
  const newKey = parseKey(process.env.NEW_AES_KEY, 'NEW_AES_KEY');

  if (oldKey.equals(newKey)) {
    console.error('OLD_AES_KEY and NEW_AES_KEY are identical — nothing to do.');
    process.exit(1);
  }

  if (DRY_RUN) console.log('[DRY RUN] No writes will be made.\n');

  const pool = new Pool({
    connectionString: process.env.DATABASE_URL,
    ssl: process.env.DB_SSL === 'true' ? { rejectUnauthorized: false } : false,
  });

  const client = await pool.connect();
  try {
    for (const { table, columns } of TARGETS) {
      for (const column of columns) {
        const stats = { rotated: 0, skipped: 0, errors: 0 };
        console.log(`Rotating ${table}.${column} ...`);
        await rotateColumn(client, table, column, oldKey, newKey, stats);
        console.log(`  rotated=${stats.rotated}  skipped(already new)=${stats.skipped}  errors=${stats.errors}`);
        if (stats.errors > 0) {
          console.error(`  ERROR: ${stats.errors} row(s) failed in ${table}.${column} — check output above.`);
        }
      }
    }
    console.log('\nRotation complete.');
    if (DRY_RUN) console.log('[DRY RUN] Re-run without --dry-run to apply changes.');
  } finally {
    client.release();
    await pool.end();
  }
}

main().catch((err) => {
  console.error('Fatal:', err.message);
  process.exit(1);
});

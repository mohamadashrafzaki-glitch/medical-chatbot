#!/usr/bin/env node
/**
 * AES-256-CBC Key Rotation Script
 *
 * Re-encrypts every _encrypted column in the MediMe database using a new key
 * while decrypting with the old key. Runs in a transaction per table.
 *
 * Usage:
 *   OLD_AES_KEY=<64-hex-old>  NEW_AES_KEY=<64-hex-new>  \
 *   DATABASE_URL=postgres://...  node scripts/rotate_aes_key.js [--dry-run]
 *
 * Or use DB_* vars: DB_HOST, DB_PORT, DB_NAME, DB_USER, DB_PASSWORD
 */

'use strict';

const crypto = require('crypto');
const { Client } = require('pg');

const ALGORITHM = 'aes-256-cbc';
const IV_LENGTH = 16;
const DRY_RUN = process.argv.includes('--dry-run');

// ── Key helpers ──────────────────────────────────────────────────────────────

function parseKey(hex, name) {
  if (!hex) throw new Error(`${name} env var is required`);
  const buf = Buffer.from(hex, 'hex');
  if (buf.length !== 32) throw new Error(`${name} must be 64 hex chars (32 bytes)`);
  return buf;
}

function decryptField(stored, key) {
  if (!stored) return null;
  const [ivHex, dataHex] = String(stored).split(':');
  if (!ivHex || !dataHex) return null;
  try {
    const decipher = crypto.createDecipheriv(ALGORITHM, key, Buffer.from(ivHex, 'hex'));
    const dec = Buffer.concat([decipher.update(Buffer.from(dataHex, 'hex')), decipher.final()]);
    return dec.toString('utf8');
  } catch {
    return null; // NULL/un-decryptable values pass through as NULL
  }
}

function encryptField(plaintext, key) {
  if (plaintext == null || plaintext === '') return null;
  const iv = crypto.randomBytes(IV_LENGTH);
  const cipher = crypto.createCipheriv(ALGORITHM, key, iv);
  const enc = Buffer.concat([cipher.update(String(plaintext), 'utf8'), cipher.final()]);
  return `${iv.toString('hex')}:${enc.toString('hex')}`;
}

// ── Table / column manifest ───────────────────────────────────────────────────
// All _encrypted columns from schema.sql.

const TABLES = [
  {
    table: 'user_profiles',
    pk: 'id',
    columns: ['emergency_contact_encrypted', 'allergies_encrypted'],
  },
  {
    table: 'payment_methods',
    pk: 'id',
    columns: ['token_encrypted'],
  },
  {
    table: 'pharmacy_inventory',
    pk: 'id',
    columns: ['batch_number_encrypted', 'supplier_notes_encrypted'],
  },
];

// ── Progress logging ─────────────────────────────────────────────────────────

function log(msg) {
  const ts = new Date().toISOString();
  process.stdout.write(`[${ts}] ${msg}\n`);
}

// ── Per-table rotation ────────────────────────────────────────────────────────

async function rotateTable(client, tableSpec, oldKey, newKey) {
  const { table, pk, columns } = tableSpec;

  log(`${table}: fetching rows …`);
  const selectCols = [pk, ...columns].join(', ');
  const { rows } = await client.query(`SELECT ${selectCols} FROM ${table}`);
  log(`${table}: ${rows.length} rows found`);

  if (rows.length === 0) return;

  let updated = 0;
  let skipped = 0;

  if (!DRY_RUN) {
    await client.query('BEGIN');
  }

  try {
    for (const row of rows) {
      const setClauses = [];
      const values = [];
      let paramIdx = 1;

      for (const col of columns) {
        const oldCiphertext = row[col];
        if (!oldCiphertext) {
          // NULL / empty — leave as-is
          continue;
        }
        const plaintext = decryptField(oldCiphertext, oldKey);
        if (plaintext === null) {
          // Could not decrypt — skip this field to avoid data loss
          log(`  WARN ${table}.${col} id=${row[pk]}: decrypt failed, skipping field`);
          skipped++;
          continue;
        }
        const newCiphertext = encryptField(plaintext, newKey);
        setClauses.push(`${col} = $${paramIdx++}`);
        values.push(newCiphertext);
      }

      if (setClauses.length === 0) continue;

      values.push(row[pk]);
      const sql = `UPDATE ${table} SET ${setClauses.join(', ')} WHERE ${pk} = $${paramIdx}`;

      if (DRY_RUN) {
        log(`  DRY-RUN ${table} id=${row[pk]}: would update ${setClauses.length} column(s)`);
      } else {
        await client.query(sql, values);
      }
      updated++;
    }

    if (!DRY_RUN) {
      await client.query('COMMIT');
    }
    log(`${table}: done — ${updated} rows re-encrypted, ${skipped} fields skipped`);
  } catch (err) {
    if (!DRY_RUN) {
      await client.query('ROLLBACK');
    }
    throw new Error(`${table}: transaction rolled back — ${err.message}`);
  }
}

// ── Main ──────────────────────────────────────────────────────────────────────

async function main() {
  const oldKey = parseKey(process.env.OLD_AES_KEY, 'OLD_AES_KEY');
  const newKey = parseKey(process.env.NEW_AES_KEY, 'NEW_AES_KEY');

  if (Buffer.compare(oldKey, newKey) === 0) {
    throw new Error('OLD_AES_KEY and NEW_AES_KEY are identical — nothing to do');
  }

  const connectionString =
    process.env.DATABASE_URL ||
    `postgresql://${process.env.DB_USER || 'medime_user'}:${process.env.DB_PASSWORD}` +
      `@${process.env.DB_HOST || 'localhost'}:${process.env.DB_PORT || 5432}` +
      `/${process.env.DB_NAME || 'medime_db'}`;

  const client = new Client({ connectionString });

  log(DRY_RUN ? '=== DRY-RUN MODE (no changes written) ===' : '=== LIVE MODE ===');
  log(`Connecting to database …`);
  await client.connect();

  try {
    for (const tableSpec of TABLES) {
      await rotateTable(client, tableSpec, oldKey, newKey);
    }
    log('=== Key rotation complete ===');
    if (DRY_RUN) log('Re-run without --dry-run to apply changes.');
  } finally {
    await client.end();
  }
}

main().catch((err) => {
  process.stderr.write(`FATAL: ${err.message}\n`);
  process.exit(1);
});

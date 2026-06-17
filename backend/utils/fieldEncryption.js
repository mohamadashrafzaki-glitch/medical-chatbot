'use strict';

/**
 * AES-256-CBC field-level encryption for sensitive columns:
 * national ID, clinical conditions, allergies, medications.
 *
 * Key source: AES_ENCRYPTION_KEY env var (32 hex-encoded bytes = 64 hex chars).
 * Format stored in DB: `<iv_hex>:<ciphertext_hex>`
 */

const crypto = require('crypto');

const ALGORITHM = 'aes-256-cbc';
const IV_BYTES  = 16;

function getKey() {
  const raw = process.env.AES_ENCRYPTION_KEY;
  if (!raw) throw new Error('AES_ENCRYPTION_KEY is not set');
  const buf = Buffer.from(raw, 'hex');
  if (buf.length !== 32) throw new Error('AES_ENCRYPTION_KEY must be 32 bytes (64 hex chars)');
  return buf;
}

/**
 * Encrypt a plaintext string.
 * @param {string} plaintext
 * @returns {string} `<iv_hex>:<ciphertext_hex>`
 */
function encryptField(plaintext) {
  if (plaintext === null || plaintext === undefined) return null;
  const key = getKey();
  const iv  = crypto.randomBytes(IV_BYTES);
  const cipher = crypto.createCipheriv(ALGORITHM, key, iv);
  const encrypted = Buffer.concat([cipher.update(String(plaintext), 'utf8'), cipher.final()]);
  return `${iv.toString('hex')}:${encrypted.toString('hex')}`;
}

/**
 * Decrypt a ciphertext produced by encryptField.
 * @param {string} stored `<iv_hex>:<ciphertext_hex>`
 * @returns {string|null} plaintext, or null on malformed input to match crypto.js semantics.
 */
function decryptField(stored) {
  if (!stored) return null;
  try {
    const colonIdx = stored.indexOf(':');
    if (colonIdx !== 32) return null;           // IV hex is always 32 chars (16 bytes)
    const ivHex = stored.slice(0, colonIdx);
    const ctHex = stored.slice(colonIdx + 1);
    if (!ctHex) return null;
    const key = getKey();
    const iv  = Buffer.from(ivHex, 'hex');
    const ct  = Buffer.from(ctHex, 'hex');
    const decipher = crypto.createDecipheriv(ALGORITHM, key, iv);
    return Buffer.concat([decipher.update(ct), decipher.final()]).toString('utf8');
  } catch {
    return null;
  }
}

module.exports = { encryptField, decryptField };

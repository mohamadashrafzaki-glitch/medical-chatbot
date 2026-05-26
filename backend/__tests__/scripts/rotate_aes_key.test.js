'use strict';

jest.mock('pg', () => ({ Client: jest.fn() }));

const { parseKey, encryptField, decryptField } = require('../../../scripts/rotate_aes_key');

const KEY_HEX_A = 'a'.repeat(64); // 32 bytes, all 0xaa
const KEY_HEX_B = 'b'.repeat(64); // 32 bytes, all 0xbb
const KEY_A = Buffer.from(KEY_HEX_A, 'hex');
const KEY_B = Buffer.from(KEY_HEX_B, 'hex');

// ── parseKey ──────────────────────────────────────────────────────────────────

describe('parseKey', () => {
  test('returns 32-byte Buffer for valid 64-hex string', () => {
    const result = parseKey(KEY_HEX_A, 'TEST_KEY');
    expect(Buffer.isBuffer(result)).toBe(true);
    expect(result.length).toBe(32);
  });

  test('throws when value is undefined', () => {
    expect(() => parseKey(undefined, 'MY_KEY')).toThrow('MY_KEY env var is required');
  });

  test('throws when value is empty string', () => {
    expect(() => parseKey('', 'MY_KEY')).toThrow('MY_KEY env var is required');
  });

  test('throws when hex string is too short', () => {
    expect(() => parseKey('aabbcc', 'MY_KEY')).toThrow('MY_KEY must be 64 hex chars (32 bytes)');
  });

  test('throws when hex string is too long', () => {
    expect(() => parseKey('a'.repeat(66), 'MY_KEY')).toThrow('MY_KEY must be 64 hex chars (32 bytes)');
  });
});

// ── encryptField ──────────────────────────────────────────────────────────────

describe('encryptField', () => {
  test('returns null for null input', () => {
    expect(encryptField(null, KEY_A)).toBeNull();
  });

  test('returns null for empty string', () => {
    expect(encryptField('', KEY_A)).toBeNull();
  });

  test('returns iv:ciphertext format string', () => {
    const result = encryptField('hello', KEY_A);
    expect(result).toMatch(/^[0-9a-f]{32}:[0-9a-f]+$/);
  });

  test('produces different ciphertext each call (random IV)', () => {
    const a = encryptField('same-value', KEY_A);
    const b = encryptField('same-value', KEY_A);
    expect(a).not.toBe(b);
  });
});

// ── decryptField ──────────────────────────────────────────────────────────────

describe('decryptField', () => {
  test('returns null for null input', () => {
    expect(decryptField(null, KEY_A)).toBeNull();
  });

  test('returns null for empty string', () => {
    expect(decryptField('', KEY_A)).toBeNull();
  });

  test('returns null for malformed ciphertext (no colon)', () => {
    expect(decryptField('notavalidciphertext', KEY_A)).toBeNull();
  });

  test('returns null when decrypting with wrong key', () => {
    const ct = encryptField('secret', KEY_A);
    expect(decryptField(ct, KEY_B)).toBeNull();
  });
});

// ── encrypt + decrypt roundtrip ───────────────────────────────────────────────

describe('encryptField / decryptField roundtrip', () => {
  test('recovers original plaintext', () => {
    const plain = 'patient@example.com';
    const ct = encryptField(plain, KEY_A);
    expect(decryptField(ct, KEY_A)).toBe(plain);
  });

  test('roundtrip with unicode plaintext', () => {
    const plain = 'محمد موسى';
    const ct = encryptField(plain, KEY_A);
    expect(decryptField(ct, KEY_A)).toBe(plain);
  });

  test('roundtrip with numeric string', () => {
    const plain = '1234567890';
    const ct = encryptField(plain, KEY_A);
    expect(decryptField(ct, KEY_A)).toBe(plain);
  });
});

// ── re-encryption with new key ────────────────────────────────────────────────

describe('re-encryption roundtrip (old key → new key)', () => {
  test('plaintext survives oldKey encrypt → oldKey decrypt → newKey encrypt → newKey decrypt', () => {
    const plain = 'super-secret-batch-ABC-123';
    const oldCt = encryptField(plain, KEY_A);
    const recovered = decryptField(oldCt, KEY_A);
    const newCt = encryptField(recovered, KEY_B);
    expect(decryptField(newCt, KEY_B)).toBe(plain);
  });

  test('old ciphertext cannot be decrypted with new key', () => {
    const oldCt = encryptField('private-data', KEY_A);
    expect(decryptField(oldCt, KEY_B)).toBeNull();
  });

  test('new ciphertext cannot be decrypted with old key', () => {
    const plain = 'private-data';
    const oldCt = encryptField(plain, KEY_A);
    const newCt = encryptField(decryptField(oldCt, KEY_A), KEY_B);
    expect(decryptField(newCt, KEY_A)).toBeNull();
  });
});

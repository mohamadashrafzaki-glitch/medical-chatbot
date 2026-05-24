'use strict';

// Must be set before requiring crypto.js so parseKey() sees a valid 64-hex-char key.
const KEY_HEX = 'a'.repeat(64); // 32 bytes = valid AES-256 key
const OLD_KEY_HEX = 'b'.repeat(64);
process.env.AES_ENCRYPTION_KEY = KEY_HEX;

const { encrypt, decrypt, encryptWithKey, decryptWithKey, parseKey } = require('../../utils/crypto');

describe('parseKey', () => {
  test('returns Buffer of length 32 for valid 64-char hex string', () => {
    const buf = parseKey(KEY_HEX, 'TEST_KEY');
    expect(Buffer.isBuffer(buf)).toBe(true);
    expect(buf.length).toBe(32);
  });

  test('throws when env var is missing (falsy)', () => {
    expect(() => parseKey('', 'MY_KEY')).toThrow('MY_KEY is not set');
    expect(() => parseKey(null, 'MY_KEY')).toThrow('MY_KEY is not set');
    expect(() => parseKey(undefined, 'MY_KEY')).toThrow('MY_KEY is not set');
  });

  test('throws when hex string decodes to != 32 bytes', () => {
    expect(() => parseKey('aabb', 'MY_KEY')).toThrow('must be 32 bytes');
    expect(() => parseKey('a'.repeat(62), 'MY_KEY')).toThrow('must be 32 bytes');
  });
});

describe('encryptWithKey / decryptWithKey — low-level roundtrip', () => {
  const keyBuf = parseKey(KEY_HEX, 'TEST_KEY');
  const wrongBuf = parseKey('c'.repeat(64), 'WRONG_KEY');

  test('decryptWithKey(encryptWithKey(x)) === x', () => {
    const plain = 'patient-allergy: penicillin';
    expect(decryptWithKey(encryptWithKey(plain, keyBuf), keyBuf)).toBe(plain);
  });

  test('ciphertext has <iv_hex>:<data_hex> format', () => {
    const enc = encryptWithKey('batch-001', keyBuf);
    const [ivHex, dataHex] = enc.split(':');
    expect(ivHex).toHaveLength(32); // 16 bytes → 32 hex chars
    expect(dataHex).toMatch(/^[0-9a-f]+$/i);
  });

  test('encryptWithKey(null) === null', () => {
    expect(encryptWithKey(null, keyBuf)).toBeNull();
  });

  test("encryptWithKey('') === null", () => {
    expect(encryptWithKey('', keyBuf)).toBeNull();
  });

  test('decryptWithKey(null) === null', () => {
    expect(decryptWithKey(null, keyBuf)).toBeNull();
  });

  test('decryptWithKey with wrong key returns null without throwing', () => {
    const enc = encryptWithKey('sensitive', keyBuf);
    expect(decryptWithKey(enc, wrongBuf)).toBeNull();
  });

  test('decryptWithKey on malformed ciphertext (no colon) returns null', () => {
    expect(decryptWithKey('notvalidciphertext', keyBuf)).toBeNull();
  });

  test('each call produces different ciphertext (random IV)', () => {
    const enc1 = encryptWithKey('same-value', keyBuf);
    const enc2 = encryptWithKey('same-value', keyBuf);
    expect(enc1).not.toBe(enc2);
    expect(decryptWithKey(enc1, keyBuf)).toBe('same-value');
    expect(decryptWithKey(enc2, keyBuf)).toBe('same-value');
  });
});

describe('encrypt / decrypt — high-level column roundtrip', () => {
  test('decrypt(encrypt(x)) === x', () => {
    const plain = 'allergies: latex, aspirin';
    expect(decrypt(encrypt(plain))).toBe(plain);
  });

  test('roundtrip preserves unicode and special characters', () => {
    const plain = 'مستشفى | batch#001 / lot@2026 — "quoted"';
    expect(decrypt(encrypt(plain))).toBe(plain);
  });

  test('encrypt output differs from plaintext', () => {
    const plain = 'emergency-contact: Jane Doe +971500000000';
    expect(encrypt(plain)).not.toBe(plain);
  });

  test('each encrypt call produces different ciphertext (random IV)', () => {
    const plain = 'supplier: MedCo Ltd';
    const enc1 = encrypt(plain);
    const enc2 = encrypt(plain);
    expect(enc1).not.toBe(enc2);
    expect(decrypt(enc1)).toBe(plain);
    expect(decrypt(enc2)).toBe(plain);
  });

  test('encrypt(null) === null', () => {
    expect(encrypt(null)).toBeNull();
  });

  test('decrypt(null) === null', () => {
    expect(decrypt(null)).toBeNull();
  });

  test("encrypt('') === null  (empty treated as absent)", () => {
    expect(encrypt('')).toBeNull();
  });

  test('decrypt on malformed ciphertext returns null without throwing', () => {
    expect(decrypt('notvalidciphertext')).toBeNull();
    expect(decrypt('badhex:badhex')).toBeNull();
  });

  test('ciphertext from primary key is not decryptable with wrong key', () => {
    const wrongBuf = parseKey('c'.repeat(64), 'WRONG');
    const enc = encrypt('private-data');
    expect(decryptWithKey(enc, wrongBuf)).toBeNull();
  });
});

describe('AES_ENCRYPTION_KEY_OLD — key-rotation fallback', () => {
  test('decrypt falls back to old key for legacy-encrypted rows', () => {
    const oldKeyBuf = parseKey(OLD_KEY_HEX, 'OLD');
    const legacyEnc = encryptWithKey('legacy allergy data', oldKeyBuf);

    process.env.AES_ENCRYPTION_KEY_OLD = OLD_KEY_HEX;
    try {
      expect(decrypt(legacyEnc)).toBe('legacy allergy data');
    } finally {
      delete process.env.AES_ENCRYPTION_KEY_OLD;
    }
  });

  test('primary key takes precedence when both keys could decrypt', () => {
    const enc = encrypt('current key row');
    process.env.AES_ENCRYPTION_KEY_OLD = OLD_KEY_HEX;
    try {
      expect(decrypt(enc)).toBe('current key row');
    } finally {
      delete process.env.AES_ENCRYPTION_KEY_OLD;
    }
  });

  test('returns null when both primary and old key fail', () => {
    const unrelatedBuf = parseKey('c'.repeat(64), 'UNRELATED');
    const enc = encryptWithKey('data', unrelatedBuf);
    process.env.AES_ENCRYPTION_KEY_OLD = OLD_KEY_HEX;
    try {
      expect(decrypt(enc)).toBeNull();
    } finally {
      delete process.env.AES_ENCRYPTION_KEY_OLD;
    }
  });

  test('returns null when old key env var is absent and primary fails', () => {
    const unrelatedBuf = parseKey('c'.repeat(64), 'UNRELATED');
    const enc = encryptWithKey('data', unrelatedBuf);
    delete process.env.AES_ENCRYPTION_KEY_OLD;
    expect(decrypt(enc)).toBeNull();
  });
});

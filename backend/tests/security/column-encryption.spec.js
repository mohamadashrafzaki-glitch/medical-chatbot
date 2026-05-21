// AES-256-CBC round-trip tests for _encrypted columns.
//
// Mirrors the strategy from upload-encryption.spec.js but operates on the
// application-layer crypto helpers (utils/crypto.js, utils/mfa.js) directly —
// no database or HTTP required.
//
// Columns covered:
//   user_profiles.allergies_encrypted         (encrypt/decrypt via utils/crypto)
//   user_profiles.emergency_contact_encrypted (same)
//   payment_methods.token_encrypted           (same)
//   pharmacy_inventory.batch_number_encrypted (same)
//   pharmacy_inventory.supplier_notes_encrypted (same)
//   users.mfa_secret_encrypted                (encryptSecret/decryptSecret via utils/mfa)

const KEY_HEX = 'a'.repeat(64); // 32-byte deterministic test key
const OLD_KEY_HEX = 'b'.repeat(64);

process.env.AES_ENCRYPTION_KEY = KEY_HEX;

const { encrypt, decrypt, encryptWithKey, decryptWithKey, parseKey } = require('../../utils/crypto');

describe('utils/crypto — _encrypted column round-trip', () => {
  test('encrypt output differs from plaintext', () => {
    expect(encrypt('penicillin, ibuprofen')).not.toBe('penicillin, ibuprofen');
  });

  test('encrypted value has <iv_hex>:<data_hex> format', () => {
    const enc = encrypt('batch-001');
    const [ivHex, dataHex] = enc.split(':');
    expect(ivHex).toHaveLength(32); // 16 bytes → 32 hex chars
    expect(dataHex).toMatch(/^[0-9a-f]+$/i);
  });

  test('decrypt(encrypt(x)) === x  — basic round-trip', () => {
    const plain = 'allergies: penicillin, latex';
    expect(decrypt(encrypt(plain))).toBe(plain);
  });

  test('round-trip preserves unicode and special characters', () => {
    const plain = 'مستشفى | batch#001 / lot@2026 — "quoted"';
    expect(decrypt(encrypt(plain))).toBe(plain);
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

  test('each encrypt call produces different ciphertext (random IV)', () => {
    const plain = 'supplier: MedCo Ltd';
    const enc1 = encrypt(plain);
    const enc2 = encrypt(plain);
    expect(enc1).not.toBe(enc2);
    expect(decrypt(enc1)).toBe(plain);
    expect(decrypt(enc2)).toBe(plain);
  });

  test('decrypt with wrong key returns null without throwing', () => {
    const enc = encrypt('sensitive value');
    const wrongKey = parseKey('c'.repeat(64), 'WRONG');
    expect(decryptWithKey(enc, wrongKey)).toBeNull();
  });

  test('malformed ciphertext (no colon) returns null without throwing', () => {
    expect(decrypt('notvalidciphertext')).toBeNull();
  });

  test('AES_ENCRYPTION_KEY_OLD fallback decrypts legacy-key rows', () => {
    const oldKey = parseKey(OLD_KEY_HEX, 'OLD');
    const legacyEnc = encryptWithKey('legacy allergy data', oldKey);

    // Primary key cannot decrypt an old-key row; fallback must succeed.
    process.env.AES_ENCRYPTION_KEY_OLD = OLD_KEY_HEX;
    try {
      expect(decrypt(legacyEnc)).toBe('legacy allergy data');
    } finally {
      delete process.env.AES_ENCRYPTION_KEY_OLD;
    }
  });

  test('primary key takes precedence when both keys can decrypt', () => {
    // Row encrypted with current primary key.
    const enc = encrypt('current key row');
    process.env.AES_ENCRYPTION_KEY_OLD = OLD_KEY_HEX;
    try {
      expect(decrypt(enc)).toBe('current key row');
    } finally {
      delete process.env.AES_ENCRYPTION_KEY_OLD;
    }
  });
});

describe('utils/mfa — mfa_secret_encrypted round-trip', () => {
  const { encryptSecret, decryptSecret } = require('../../utils/mfa');

  test('encryptSecret output differs from plaintext base32 secret', () => {
    const secret = 'JBSWY3DPEHPK3PXP';
    expect(encryptSecret(secret)).not.toBe(secret);
  });

  test('encryptSecret output has <iv_hex>:<data_hex> format', () => {
    const enc = encryptSecret('JBSWY3DPEHPK3PXP');
    const [ivHex, dataHex] = enc.split(':');
    expect(ivHex).toHaveLength(32);
    expect(dataHex).toMatch(/^[0-9a-f]+$/i);
  });

  test('decryptSecret(encryptSecret(x)) === x  — round-trip', () => {
    const secret = 'JBSWY3DPEHPK3PXP';
    expect(decryptSecret(encryptSecret(secret))).toBe(secret);
  });

  test('each encryptSecret call produces different ciphertext (random IV)', () => {
    const secret = 'JBSWY3DPEHPK3PXP';
    const enc1 = encryptSecret(secret);
    const enc2 = encryptSecret(secret);
    expect(enc1).not.toBe(enc2);
    expect(decryptSecret(enc1)).toBe(secret);
    expect(decryptSecret(enc2)).toBe(secret);
  });
});

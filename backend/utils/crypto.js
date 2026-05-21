const crypto = require('crypto');

const ALGORITHM = 'aes-256-cbc';
const IV_LENGTH = 16;

function parseKey(hexKey, envVarName) {
  if (!hexKey) throw new Error(`${envVarName} is not set`);
  const buf = Buffer.from(hexKey, 'hex');
  if (buf.length !== 32) throw new Error(`${envVarName} must be 32 bytes (64 hex chars)`);
  return buf;
}

function getKey() {
  return parseKey(process.env.AES_ENCRYPTION_KEY, 'AES_ENCRYPTION_KEY');
}

function encryptWithKey(plaintext, keyBuf) {
  if (plaintext == null || plaintext === '') return null;
  const iv = crypto.randomBytes(IV_LENGTH);
  const cipher = crypto.createCipheriv(ALGORITHM, keyBuf, iv);
  const enc = Buffer.concat([cipher.update(String(plaintext), 'utf8'), cipher.final()]);
  return `${iv.toString('hex')}:${enc.toString('hex')}`;
}

function decryptWithKey(stored, keyBuf) {
  if (!stored) return null;
  const [ivHex, dataHex] = String(stored).split(':');
  if (!ivHex || !dataHex) return null;
  try {
    const decipher = crypto.createDecipheriv(ALGORITHM, keyBuf, Buffer.from(ivHex, 'hex'));
    const dec = Buffer.concat([decipher.update(Buffer.from(dataHex, 'hex')), decipher.final()]);
    return dec.toString('utf8');
  } catch {
    return null;
  }
}

function encrypt(plaintext) {
  return encryptWithKey(plaintext, getKey());
}

// During key rotation: if AES_ENCRYPTION_KEY_OLD is set, decrypt falls back to it
// when the primary key fails. This allows the app to serve both old- and new-key
// encrypted rows while the rotation script runs.
function decrypt(stored) {
  if (!stored) return null;
  const primary = decryptWithKey(stored, getKey());
  if (primary !== null) return primary;

  const oldKeyHex = process.env.AES_ENCRYPTION_KEY_OLD;
  if (!oldKeyHex) return null;
  try {
    return decryptWithKey(stored, parseKey(oldKeyHex, 'AES_ENCRYPTION_KEY_OLD'));
  } catch {
    return null;
  }
}

module.exports = { encrypt, decrypt, encryptWithKey, decryptWithKey, parseKey };

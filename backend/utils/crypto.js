const crypto = require('crypto');

const ALGORITHM = 'aes-256-cbc';
const IV_LENGTH = 16;

function getKey() {
  const k = process.env.AES_ENCRYPTION_KEY;
  if (!k) throw new Error('AES_ENCRYPTION_KEY is not set');
  const buf = Buffer.from(k, 'hex');
  if (buf.length !== 32) throw new Error('AES_ENCRYPTION_KEY must be 32 bytes (64 hex chars)');
  return buf;
}

function encrypt(plaintext) {
  if (plaintext == null || plaintext === '') return null;
  const iv = crypto.randomBytes(IV_LENGTH);
  const cipher = crypto.createCipheriv(ALGORITHM, getKey(), iv);
  const enc = Buffer.concat([cipher.update(String(plaintext), 'utf8'), cipher.final()]);
  return `${iv.toString('hex')}:${enc.toString('hex')}`;
}

function decrypt(stored) {
  if (!stored) return null;
  const [ivHex, dataHex] = String(stored).split(':');
  if (!ivHex || !dataHex) return null;
  try {
    const decipher = crypto.createDecipheriv(ALGORITHM, getKey(), Buffer.from(ivHex, 'hex'));
    const dec = Buffer.concat([decipher.update(Buffer.from(dataHex, 'hex')), decipher.final()]);
    return dec.toString('utf8');
  } catch {
    return null;
  }
}

module.exports = { encrypt, decrypt };

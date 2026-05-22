const speakeasy = require('speakeasy');
const qrcode = require('qrcode');
const crypto = require('crypto');

const ALGORITHM = 'aes-256-cbc';

// In-process TOTP replay guard: maps "<secret-digest>:<token>" → expiry (epoch ms).
// Covers a 90-second window (3 × 30 s TOTP steps: previous, current, next).
// Not cluster-safe; sufficient for single-node deployments.
const _usedCodes = new Map();

function _pruneUsedCodes() {
  const now = Date.now();
  for (const [k, exp] of _usedCodes) {
    if (now > exp) _usedCodes.delete(k);
  }
}

function _replayKey(plainSecret, token) {
  return crypto.createHash('sha256').update(plainSecret).digest('hex').slice(0, 16) + ':' + String(token);
}

function _key() {
  const hex = process.env.AES_ENCRYPTION_KEY;
  if (!hex || hex.length !== 64) throw new Error('AES_ENCRYPTION_KEY must be 64 hex chars (32 bytes)');
  return Buffer.from(hex, 'hex');
}

function encryptSecret(plaintext) {
  const iv = crypto.randomBytes(16);
  const cipher = crypto.createCipheriv(ALGORITHM, _key(), iv);
  const encrypted = Buffer.concat([cipher.update(plaintext, 'utf8'), cipher.final()]);
  return iv.toString('hex') + ':' + encrypted.toString('hex');
}

function decryptSecret(ciphertext) {
  const [ivHex, encHex] = ciphertext.split(':');
  const decipher = crypto.createDecipheriv(ALGORITHM, _key(), Buffer.from(ivHex, 'hex'));
  return Buffer.concat([decipher.update(Buffer.from(encHex, 'hex')), decipher.final()]).toString('utf8');
}

function generateTotpSecret() {
  return speakeasy.generateSecret({ length: 20 });
}

async function generateQrCodeDataUrl(secretBase32, email) {
  const otpauthUrl = speakeasy.otpauthURL({
    secret: secretBase32,
    label: encodeURIComponent(`MediMe:${email}`),
    issuer: 'MediMe',
    encoding: 'base32',
  });
  return qrcode.toDataURL(otpauthUrl);
}

function verifyTotp(encryptedSecret, token) {
  const plain = decryptSecret(encryptedSecret);

  _pruneUsedCodes();
  const key = _replayKey(plain, token);
  if (_usedCodes.has(key)) return false;

  const valid = speakeasy.totp.verify({
    secret: plain,
    encoding: 'base32',
    token: String(token),
    window: 1,
  });

  if (valid) {
    _usedCodes.set(key, Date.now() + 90_000);
  }

  return valid;
}

module.exports = { encryptSecret, decryptSecret, generateTotpSecret, generateQrCodeDataUrl, verifyTotp };

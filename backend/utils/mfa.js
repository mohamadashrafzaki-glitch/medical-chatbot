const speakeasy = require('speakeasy');
const qrcode = require('qrcode');
const crypto = require('crypto');

const ALGORITHM = 'aes-256-cbc';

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
  return speakeasy.totp.verify({
    secret: plain,
    encoding: 'base32',
    token: String(token),
    window: 1,
  });
}

module.exports = { encryptSecret, decryptSecret, generateTotpSecret, generateQrCodeDataUrl, verifyTotp };

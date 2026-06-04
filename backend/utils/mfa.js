const speakeasy = require('speakeasy');
const qrcode = require('qrcode');
const crypto = require('crypto');
const { getRedisClient } = require('../config/redis');
const logger = require('./logger');

const ALGORITHM = 'aes-256-cbc';
// 90-second replay window (3 × 30 s TOTP steps: previous, current, next).
const REPLAY_TTL_MS = 90_000;

// In-process fallback: used when Redis is unavailable.
const _usedCodes = new Map();

function _pruneUsedCodes() {
  const now = Date.now();
  for (const [k, exp] of _usedCodes) {
    if (now > exp) _usedCodes.delete(k);
  }
}

function _replayKey(plainSecret, token) {
  // Hash the secret so the raw TOTP seed never touches Redis keys or logs.
  return 'mfa:replay:' + crypto.createHash('sha256').update(plainSecret).digest('hex').slice(0, 16) + ':' + String(token);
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

/**
 * Attempts to record the replay key in Redis using SET NX with a TTL.
 * Returns true if the key was newly set (not a replay), false if it already existed (replay).
 * Throws on unexpected Redis errors so the caller can fall back to the in-process Map.
 */
async function _redisSetNx(redis, key) {
  // SET key 1 PX 90000 NX — only sets if not exists; returns 'OK' or null
  const result = await redis.set(key, '1', 'PX', REPLAY_TTL_MS, 'NX');
  return result === 'OK'; // null means key already existed
}

/**
 * Verify a TOTP code and guard against replay attacks.
 *
 * Redis path (when REDIS_URL is set and Redis is reachable):
 *   - SET key 1 PX 90000 NX before accepting the token.
 *   - Returns false immediately if the key already exists (replay).
 *
 * Fallback path (no Redis or Redis error):
 *   - Uses the in-process _usedCodes Map (single-node safe, not cluster-safe).
 *
 * @param {string} encryptedSecret — AES-256-CBC encrypted TOTP base32 secret
 * @param {string|number} token    — 6-digit TOTP code from the authenticator app
 * @returns {Promise<boolean>}
 */
async function verifyTotp(encryptedSecret, token) {
  const plain = decryptSecret(encryptedSecret);
  const replayKey = _replayKey(plain, token);

  const redis = getRedisClient();

  if (redis) {
    try {
      // Check replay guard in Redis before doing the expensive TOTP verification.
      // We optimistically SET NX first; if the token is invalid we delete the key.
      const wasNew = await _redisSetNx(redis, replayKey);
      if (!wasNew) return false; // replay detected

      const valid = speakeasy.totp.verify({
        secret: plain,
        encoding: 'base32',
        token: String(token),
        window: 1,
      });

      if (!valid) {
        // Remove the key we just set — the token was wrong, not replayed.
        await redis.del(replayKey).catch(() => {}); // best-effort
      }

      return valid;
    } catch (err) {
      // Redis error — fall through to in-process Map fallback below.
      if (process.env.NODE_ENV !== 'test') {
        logger.error({ msg: 'TOTP replay guard error, falling back to in-process Map', error: err.message });
      }
    }
  }

  // --- In-process Map fallback ---
  _pruneUsedCodes();
  if (_usedCodes.has(replayKey)) return false;

  const valid = speakeasy.totp.verify({
    secret: plain,
    encoding: 'base32',
    token: String(token),
    window: 1,
  });

  if (valid) {
    _usedCodes.set(replayKey, Date.now() + REPLAY_TTL_MS);
  }

  return valid;
}

module.exports = { encryptSecret, decryptSecret, generateTotpSecret, generateQrCodeDataUrl, verifyTotp };

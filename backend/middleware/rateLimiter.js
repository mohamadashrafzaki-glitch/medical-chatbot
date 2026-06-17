const rateLimit = require('express-rate-limit');
const crypto = require('crypto');

const _parseInt = (envVal, defaultVal) => (v => Number.isFinite(v) ? v : defaultVal)(parseInt(envVal, 10));

const _keyByIp = (req) => req.ip;

// Opt-in CI/e2e bypass via a non-spoofable shared secret header.
// IP allowlisting is unsafe here: trust proxy=1 + nginx-appended X-Forwarded-For
// lets a client inject an allowlisted IP as req.ip. A secret header cannot be
// forged without the secret. Default unset => zero production behavior change.
// Set RATE_LIMIT_CI_SECRET (>=16 chars) on the server only; the trusted test
// client sends it as `x-ci-bypass-secret`.
const _ciSecret = process.env.RATE_LIMIT_CI_SECRET || '';
const _safeEq = (a, b) => {
  if (!a || !b) return false;
  const ab = Buffer.from(String(a));
  const bb = Buffer.from(String(b));
  if (ab.length !== bb.length) return false;
  return crypto.timingSafeEqual(ab, bb);
};
const _skipCiBypass = (req) =>
  _ciSecret.length >= 16 && _safeEq(req.headers['x-ci-bypass-secret'], _ciSecret);

const globalRateLimiter = rateLimit({
  windowMs: _parseInt(process.env.RATE_LIMIT_WINDOW_MS, 15 * 60 * 1000),
  max: _parseInt(process.env.RATE_LIMIT_MAX, 2000),
  keyGenerator: _keyByIp,
  skip: _skipCiBypass,
  message: { error: 'Too many requests. Please try again later.' },
  standardHeaders: true,
  legacyHeaders: false
});

const authRateLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: _parseInt(process.env.RATE_LIMIT_AUTH_MAX, 20),
  keyGenerator: _keyByIp,
  skip: _skipCiBypass,
  message: { error: 'Too many login attempts. Try again in 15 minutes.' },
  standardHeaders: true,
  legacyHeaders: false
});

const chatRateLimiter = rateLimit({
  windowMs: 60 * 1000,
  max: _parseInt(process.env.RATE_LIMIT_CHAT_MAX, 200),
  keyGenerator: _keyByIp,
  skip: _skipCiBypass,
  message: { error: 'Chat rate limit reached. Please wait.' },
  standardHeaders: true,
  legacyHeaders: false
});

const registrationRateLimiter = rateLimit({
  windowMs: 60 * 60 * 1000,
  max: 30,
  keyGenerator: _keyByIp,
  skip: _skipCiBypass,
  message: { error: 'Too many registration attempts. Try again in an hour.' },
  standardHeaders: true,
  legacyHeaders: false
});

const otpRateLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 15,
  keyGenerator: _keyByIp,
  skip: _skipCiBypass,
  message: { error: 'Too many OTP attempts. Try again in 15 minutes.' },
  standardHeaders: true,
  legacyHeaders: false
});

module.exports = { globalRateLimiter, authRateLimiter, chatRateLimiter, registrationRateLimiter, otpRateLimiter };

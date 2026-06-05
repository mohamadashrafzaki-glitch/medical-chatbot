const rateLimit = require('express-rate-limit');

const _parseInt = (envVal, defaultVal) => (v => Number.isFinite(v) ? v : defaultVal)(parseInt(envVal, 10));

const _keyByIp = (req) => req.ip;

const globalRateLimiter = rateLimit({
  windowMs: _parseInt(process.env.RATE_LIMIT_WINDOW_MS, 15 * 60 * 1000),
  max: _parseInt(process.env.RATE_LIMIT_MAX, 2000),
  keyGenerator: _keyByIp,
  message: { error: 'Too many requests. Please try again later.' },
  standardHeaders: true,
  legacyHeaders: false
});

const authRateLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: _parseInt(process.env.RATE_LIMIT_AUTH_MAX, 20),
  keyGenerator: _keyByIp,
  message: { error: 'Too many login attempts. Try again in 15 minutes.' },
  standardHeaders: true,
  legacyHeaders: false
});

const chatRateLimiter = rateLimit({
  windowMs: 60 * 1000,
  max: _parseInt(process.env.RATE_LIMIT_CHAT_MAX, 200),
  keyGenerator: _keyByIp,
  message: { error: 'Chat rate limit reached. Please wait.' },
  standardHeaders: true,
  legacyHeaders: false
});

const registrationRateLimiter = rateLimit({
  windowMs: 60 * 60 * 1000,
  max: 30,
  keyGenerator: _keyByIp,
  message: { error: 'Too many registration attempts. Try again in an hour.' },
  standardHeaders: true,
  legacyHeaders: false
});

const otpRateLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 15,
  keyGenerator: _keyByIp,
  message: { error: 'Too many OTP attempts. Try again in 15 minutes.' },
  standardHeaders: true,
  legacyHeaders: false
});

module.exports = { globalRateLimiter, authRateLimiter, chatRateLimiter, registrationRateLimiter, otpRateLimiter };

const rateLimit = require('express-rate-limit');

const _parseInt = (envVal, defaultVal) => (v => Number.isFinite(v) ? v : defaultVal)(parseInt(envVal, 10));

const globalRateLimiter = rateLimit({
  windowMs: _parseInt(process.env.RATE_LIMIT_WINDOW_MS, 15 * 60 * 1000),
  max: _parseInt(process.env.RATE_LIMIT_MAX, 500),
  message: { error: 'Too many requests. Please try again later.' },
  standardHeaders: true,
  legacyHeaders: false
});

const authRateLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: _parseInt(process.env.RATE_LIMIT_AUTH_MAX, 50),
  message: { error: 'Too many login attempts. Try again in 15 minutes.' },
  standardHeaders: true,
  legacyHeaders: false
});

const chatRateLimiter = rateLimit({
  windowMs: 60 * 1000,
  max: _parseInt(process.env.RATE_LIMIT_CHAT_MAX, 60),
  message: { error: 'Chat rate limit reached. Please wait.' },
  standardHeaders: true,
  legacyHeaders: false
});

const registrationRateLimiter = rateLimit({
  windowMs: 60 * 60 * 1000,
  max: 10,
  message: { error: 'Too many registration attempts. Try again in an hour.' },
  standardHeaders: true,
  legacyHeaders: false
});

const otpRateLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 5,
  message: { error: 'Too many OTP attempts. Try again in 15 minutes.' },
  standardHeaders: true,
  legacyHeaders: false
});

module.exports = { globalRateLimiter, authRateLimiter, chatRateLimiter, registrationRateLimiter, otpRateLimiter };

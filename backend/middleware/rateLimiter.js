const rateLimit = require('express-rate-limit');

const _parseInt = (envVal, defaultVal) => (v => Number.isFinite(v) ? v : defaultVal)(parseInt(envVal, 10));

const globalRateLimiter = rateLimit({
  windowMs: _parseInt(process.env.RATE_LIMIT_WINDOW_MS, 15 * 60 * 1000),
  max: _parseInt(process.env.RATE_LIMIT_MAX, 200),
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

module.exports = { globalRateLimiter, authRateLimiter, chatRateLimiter };

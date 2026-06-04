const DEFAULT_ORIGINS = [
  'https://medime.dev',
  'https://www.medime.dev',
  'https://admin.medime.dev',
  'https://provider.medime.dev'
];

function validateOrigin(origin) {
  let url;
  try {
    url = new URL(origin);
  } catch {
    throw new Error(`Invalid CORS origin "${origin}": not a valid URL`);
  }
  if (!['http:', 'https:'].includes(url.protocol)) {
    throw new Error(`Invalid CORS origin "${origin}": protocol must be http or https`);
  }
  if (url.pathname && url.pathname !== '/') {
    throw new Error(`Invalid CORS origin "${origin}": must not include a path`);
  }
  if (url.search) {
    throw new Error(`Invalid CORS origin "${origin}": must not include a query string`);
  }
  if (url.hash) {
    throw new Error(`Invalid CORS origin "${origin}": must not include a fragment`);
  }
}

function buildAllowedOrigins(envValue = process.env.CORS_ORIGIN, nodeEnv = process.env.NODE_ENV) {
  if (envValue) {
    const origins = envValue.split(',').map(o => o.trim()).filter(Boolean);
    for (const origin of origins) {
      validateOrigin(origin);
    }
    return origins;
  }

  if (nodeEnv === 'production') {
    const logger = require('./logger');
    logger.warn('CORS_ORIGIN not set in production — falling back to hardcoded allowlist. Set CORS_ORIGIN to restrict access.');
  }

  return [...DEFAULT_ORIGINS];
}

module.exports = { buildAllowedOrigins, validateOrigin, DEFAULT_ORIGINS };

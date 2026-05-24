// CORS allowlist startup-validation tests.
// Exercises utils/cors.js directly — no HTTP server or database required.

const { buildAllowedOrigins, validateOrigin, DEFAULT_ORIGINS } = require('../../utils/cors');

describe('buildAllowedOrigins', () => {
  test('returns default origins when env var is not set', () => {
    const origins = buildAllowedOrigins(undefined, 'development');
    expect(origins).toEqual(DEFAULT_ORIGINS);
  });

  test('returned default list is a copy, not the constant itself', () => {
    const origins = buildAllowedOrigins(undefined, 'development');
    origins.push('https://injected.example.com');
    expect(buildAllowedOrigins(undefined, 'development')).toEqual(DEFAULT_ORIGINS);
  });

  test('parses single origin from env value', () => {
    const origins = buildAllowedOrigins('https://example.com', 'test');
    expect(origins).toEqual(['https://example.com']);
  });

  test('parses comma-separated origins', () => {
    const origins = buildAllowedOrigins('https://a.com,https://b.com', 'test');
    expect(origins).toEqual(['https://a.com', 'https://b.com']);
  });

  test('trims whitespace around each origin', () => {
    const origins = buildAllowedOrigins(' https://a.com , https://b.com ', 'test');
    expect(origins).toEqual(['https://a.com', 'https://b.com']);
  });

  test('filters empty tokens (leading/trailing commas)', () => {
    const origins = buildAllowedOrigins(',https://a.com,', 'test');
    expect(origins).toEqual(['https://a.com']);
  });

  test('throws on invalid URL in env value', () => {
    expect(() => buildAllowedOrigins('not-a-url', 'test')).toThrow('not a valid URL');
  });

  test('throws on origin that includes a path', () => {
    expect(() => buildAllowedOrigins('https://example.com/path', 'test')).toThrow('path');
  });

  test('throws on non-http/https protocol', () => {
    expect(() => buildAllowedOrigins('ftp://example.com', 'test')).toThrow('protocol');
  });

  test('throws on origin with query string', () => {
    expect(() => buildAllowedOrigins('https://example.com?foo=bar', 'test')).toThrow('query');
  });

  test('accepts env var in production without throwing', () => {
    expect(() => buildAllowedOrigins('https://medime.dev', 'production')).not.toThrow();
  });

  test('throws if any origin in a multi-value list is invalid', () => {
    expect(() => buildAllowedOrigins('https://valid.com,not-a-url', 'test')).toThrow();
  });

  test('reads process.env.CORS_ORIGIN when no argument passed', () => {
    const original = process.env.CORS_ORIGIN;
    process.env.CORS_ORIGIN = 'https://env-origin.com';
    try {
      expect(buildAllowedOrigins()).toEqual(['https://env-origin.com']);
    } finally {
      if (original === undefined) delete process.env.CORS_ORIGIN;
      else process.env.CORS_ORIGIN = original;
    }
  });
});

describe('validateOrigin', () => {
  test('accepts valid https origin', () => {
    expect(() => validateOrigin('https://medime.dev')).not.toThrow();
  });

  test('accepts valid http origin (for local dev)', () => {
    expect(() => validateOrigin('http://localhost:3001')).not.toThrow();
  });

  test('accepts origin with explicit port', () => {
    expect(() => validateOrigin('https://admin.medime.dev:8443')).not.toThrow();
  });

  test('throws when origin includes a path component', () => {
    expect(() => validateOrigin('https://example.com/api')).toThrow(/path/);
  });

  test('throws when protocol is ftp', () => {
    expect(() => validateOrigin('ftp://example.com')).toThrow(/protocol/);
  });

  test('throws on bare hostname with no protocol', () => {
    expect(() => validateOrigin('example.com')).toThrow();
  });

  test('throws on completely invalid string', () => {
    expect(() => validateOrigin('not a url at all')).toThrow();
  });

  test('throws when query string is present', () => {
    expect(() => validateOrigin('https://example.com?foo=bar')).toThrow(/query/);
  });
});

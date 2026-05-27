// mfa-redis-replay.spec.js
// Tests for the Redis-backed TOTP replay guard path in mfa.js.
// Runs in its own Jest worker — module registry is isolated from mfa-bypass.spec.js.

process.env.AES_ENCRYPTION_KEY = 'aa'.repeat(32);

const speakeasy = require('speakeasy');

jest.mock('../../config/redis', () => ({
  getRedisClient: jest.fn(),
}));

const { getRedisClient } = require('../../config/redis');
const { encryptSecret, verifyTotp } = require('../../utils/mfa');

describe('verifyTotp — Redis-backed replay guard', () => {
  let mockRedis;

  beforeEach(() => {
    mockRedis = {
      set: jest.fn().mockResolvedValue('OK'),
      del: jest.fn().mockResolvedValue(1),
    };
    getRedisClient.mockReturnValue(mockRedis);
  });

  afterEach(() => {
    jest.clearAllMocks();
  });

  test('valid code, first use: SET NX returns OK → true', async () => {
    const secret = speakeasy.generateSecret({ length: 20 });
    const enc = encryptSecret(secret.base32);
    const code = speakeasy.totp({ secret: secret.base32, encoding: 'base32' });

    const result = await verifyTotp(enc, code);

    expect(result).toBe(true);
    expect(mockRedis.set).toHaveBeenCalledWith(
      expect.stringMatching(/^mfa:replay:/),
      '1',
      'PX',
      90000,
      'NX',
    );
    expect(mockRedis.del).not.toHaveBeenCalled();
  });

  test('replay: SET NX returns null → false immediately (no TOTP verification)', async () => {
    const secret = speakeasy.generateSecret({ length: 20 });
    const enc = encryptSecret(secret.base32);
    const code = speakeasy.totp({ secret: secret.base32, encoding: 'base32' });

    mockRedis.set.mockResolvedValue(null); // key already exists → replay
    const result = await verifyTotp(enc, code);

    expect(result).toBe(false);
    expect(mockRedis.del).not.toHaveBeenCalled();
  });

  test('wrong code: SET NX succeeds but TOTP invalid → del cleanup called', async () => {
    const secret = speakeasy.generateSecret({ length: 20 });
    const enc = encryptSecret(secret.base32);

    const result = await verifyTotp(enc, '000000');

    expect(result).toBe(false);
    expect(mockRedis.del).toHaveBeenCalledTimes(1);
  });

  test('replay key format: mfa:replay:<16-hex-hash>:<code>', async () => {
    const secret = speakeasy.generateSecret({ length: 20 });
    const enc = encryptSecret(secret.base32);
    const code = speakeasy.totp({ secret: secret.base32, encoding: 'base32' });

    await verifyTotp(enc, code);

    const [key] = mockRedis.set.mock.calls[0];
    expect(key).toMatch(new RegExp(`^mfa:replay:[a-f0-9]{16}:${code}$`));
  });

  test('different secrets produce different replay keys', async () => {
    const s1 = speakeasy.generateSecret({ length: 20 });
    const s2 = speakeasy.generateSecret({ length: 20 });
    const enc1 = encryptSecret(s1.base32);
    const enc2 = encryptSecret(s2.base32);
    const code1 = speakeasy.totp({ secret: s1.base32, encoding: 'base32' });
    const code2 = speakeasy.totp({ secret: s2.base32, encoding: 'base32' });

    await verifyTotp(enc1, code1);
    await verifyTotp(enc2, code2);

    const key1 = mockRedis.set.mock.calls[0][0];
    const key2 = mockRedis.set.mock.calls[1][0];
    expect(key1).not.toBe(key2);
  });

  test('Redis throws: falls back to in-process Map, valid code → true', async () => {
    const secret = speakeasy.generateSecret({ length: 20 });
    const enc = encryptSecret(secret.base32);
    const code = speakeasy.totp({ secret: secret.base32, encoding: 'base32' });

    mockRedis.set.mockRejectedValue(new Error('ECONNREFUSED'));

    const result = await verifyTotp(enc, code);
    expect(result).toBe(true);
  });

  test('Redis throws: in-process Map fallback still blocks replay on second call', async () => {
    const secret = speakeasy.generateSecret({ length: 20 });
    const enc = encryptSecret(secret.base32);
    const code = speakeasy.totp({ secret: secret.base32, encoding: 'base32' });

    mockRedis.set.mockRejectedValue(new Error('ECONNREFUSED'));

    const r1 = await verifyTotp(enc, code);
    expect(r1).toBe(true);

    const r2 = await verifyTotp(enc, code);
    expect(r2).toBe(false); // in-process Map blocks replay
  });

  test('no Redis (getRedisClient returns null): in-process Map used, not mockRedis', async () => {
    getRedisClient.mockReturnValue(null);
    const secret = speakeasy.generateSecret({ length: 20 });
    const enc = encryptSecret(secret.base32);
    const code = speakeasy.totp({ secret: secret.base32, encoding: 'base32' });

    const result = await verifyTotp(enc, code);

    expect(result).toBe(true);
    expect(mockRedis.set).not.toHaveBeenCalled();
  });
});

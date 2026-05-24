'use strict';

let mockQuery, mockBcryptHash, mockUuidV4;
let initAdmin, SUPER_ADMIN_EMAIL;

beforeEach(() => {
  jest.resetModules();

  mockQuery = jest.fn();
  mockBcryptHash = jest.fn().mockResolvedValue('$2a$12$hashed-password');
  mockUuidV4 = jest.fn().mockReturnValue('test-uuid-1234');

  jest.doMock('../../config/database', () => ({ pool: { query: mockQuery } }));
  jest.doMock('bcryptjs', () => ({ hash: mockBcryptHash }));
  jest.doMock('uuid', () => ({ v4: mockUuidV4 }));

  ({ initAdmin, SUPER_ADMIN_EMAIL } = require('../../utils/initAdmin'));
});

afterEach(() => {
  delete process.env.ADMIN_EMAIL;
  delete process.env.ADMIN_PASSWORD;
  jest.restoreAllMocks();
});

// ── SUPER_ADMIN_EMAIL export ──────────────────────────────────────────────────

describe('SUPER_ADMIN_EMAIL', () => {
  it('exports a non-empty string', () => {
    expect(typeof SUPER_ADMIN_EMAIL).toBe('string');
    expect(SUPER_ADMIN_EMAIL.length).toBeGreaterThan(0);
  });
});

// ── first start: admin does not exist ────────────────────────────────────────

describe('initAdmin — first start (no existing admin)', () => {
  beforeEach(() => {
    process.env.ADMIN_EMAIL = 'admin@example.com';
    process.env.ADMIN_PASSWORD = 'SecurePass123!';
    // SELECT returns no rows, then two INSERTs succeed
    mockQuery
      .mockResolvedValueOnce({ rows: [] })   // SELECT
      .mockResolvedValueOnce({ rows: [] })   // INSERT users
      .mockResolvedValueOnce({ rows: [] });  // INSERT user_profiles
  });

  it('looks up ADMIN_EMAIL in the users table', async () => {
    await initAdmin();
    expect(mockQuery).toHaveBeenNthCalledWith(
      1,
      'SELECT id FROM users WHERE email = $1',
      ['admin@example.com']
    );
  });

  it('hashes the admin password with cost factor 12', async () => {
    await initAdmin();
    expect(mockBcryptHash).toHaveBeenCalledWith('SecurePass123!', 12);
  });

  it('inserts the new admin user with correct fields', async () => {
    await initAdmin();
    expect(mockQuery).toHaveBeenNthCalledWith(
      2,
      expect.stringContaining('INSERT INTO users'),
      ['test-uuid-1234', 'admin@example.com', '$2a$12$hashed-password', 'admin', 'en']
    );
  });

  it('inserts a user_profiles row linked to the new admin', async () => {
    await initAdmin();
    expect(mockQuery).toHaveBeenNthCalledWith(
      3,
      expect.stringContaining('INSERT INTO user_profiles'),
      ['test-uuid-1234', expect.any(String), expect.any(String)]
    );
  });

  it('logs creation message', async () => {
    const spy = jest.spyOn(console, 'log').mockImplementation(() => {});
    await initAdmin();
    expect(spy).toHaveBeenCalledWith(expect.stringContaining('admin@example.com'));
  });

  it('does not throw', async () => {
    await expect(initAdmin()).resolves.toBeUndefined();
  });
});

// ── second start: admin already exists ───────────────────────────────────────

describe('initAdmin — second start (admin already in DB)', () => {
  beforeEach(() => {
    process.env.ADMIN_EMAIL = 'admin@example.com';
    process.env.ADMIN_PASSWORD = 'SecurePass123!';
    mockQuery.mockResolvedValueOnce({ rows: [{ id: 'existing-uuid' }] });
  });

  it('runs only one SELECT query — no INSERT', async () => {
    await initAdmin();
    expect(mockQuery).toHaveBeenCalledTimes(1);
    expect(mockBcryptHash).not.toHaveBeenCalled();
  });

  it('logs "Admin exists" message', async () => {
    const spy = jest.spyOn(console, 'log').mockImplementation(() => {});
    await initAdmin();
    expect(spy).toHaveBeenCalledWith(expect.stringContaining('Admin exists'));
  });
});

// ── no password set ───────────────────────────────────────────────────────────

describe('initAdmin — no admin and no ADMIN_PASSWORD', () => {
  beforeEach(() => {
    process.env.ADMIN_EMAIL = 'admin@example.com';
    delete process.env.ADMIN_PASSWORD;
    mockQuery.mockResolvedValueOnce({ rows: [] });
  });

  it('does not INSERT when password is missing', async () => {
    await initAdmin();
    expect(mockQuery).toHaveBeenCalledTimes(1);
    expect(mockBcryptHash).not.toHaveBeenCalled();
  });

  it('logs migration seed message', async () => {
    const spy = jest.spyOn(console, 'log').mockImplementation(() => {});
    await initAdmin();
    expect(spy).toHaveBeenCalledWith(expect.stringContaining('migration'));
  });
});

// ── ADMIN_EMAIL changes between restarts ─────────────────────────────────────

describe('initAdmin — ADMIN_EMAIL changes between restarts', () => {
  it('creates a new admin account when ADMIN_EMAIL is changed to an unknown email', async () => {
    // Restart 1: admin@old.com boots fine — EXISTS
    process.env.ADMIN_EMAIL = 'admin@old.com';
    process.env.ADMIN_PASSWORD = 'Pass123!';
    mockQuery.mockResolvedValueOnce({ rows: [{ id: 'old-uuid' }] });
    await initAdmin();
    expect(mockQuery).toHaveBeenCalledTimes(1);

    // Restart 2: env changes to admin@new.com — NOT found → INSERT
    mockQuery.mockReset();
    mockQuery
      .mockResolvedValueOnce({ rows: [] })   // SELECT new email → not found
      .mockResolvedValueOnce({ rows: [] })   // INSERT users
      .mockResolvedValueOnce({ rows: [] });  // INSERT user_profiles

    process.env.ADMIN_EMAIL = 'admin@new.com';
    await initAdmin();

    expect(mockQuery).toHaveBeenCalledWith(
      'SELECT id FROM users WHERE email = $1',
      ['admin@new.com']
    );
    expect(mockQuery).toHaveBeenCalledTimes(3); // SELECT + 2 INSERTs
    expect(mockBcryptHash).toHaveBeenCalledTimes(1);
  });

  it('does NOT delete or update the old admin account — old account survives', async () => {
    // Restart with changed email just does a SELECT on the NEW email.
    // There is no DELETE or UPDATE in initAdmin, so the old account is untouched.
    process.env.ADMIN_EMAIL = 'admin@new.com';
    process.env.ADMIN_PASSWORD = 'Pass123!';
    mockQuery
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [] });

    await initAdmin();

    const allCalls = mockQuery.mock.calls.map(([sql]) => sql.toUpperCase());
    expect(allCalls.some(sql => sql.startsWith('DELETE'))).toBe(false);
    expect(allCalls.some(sql => sql.startsWith('UPDATE'))).toBe(false);
  });

  it('uses hardcoded SUPER_ADMIN_EMAIL as fallback when ADMIN_EMAIL env is unset', async () => {
    delete process.env.ADMIN_EMAIL;
    process.env.ADMIN_PASSWORD = 'Pass123!';
    mockQuery.mockResolvedValueOnce({ rows: [{ id: 'super-id' }] });

    await initAdmin();

    expect(mockQuery).toHaveBeenCalledWith(
      'SELECT id FROM users WHERE email = $1',
      [SUPER_ADMIN_EMAIL]
    );
  });

  it('treats old and new email as independent — no cross-email queries', async () => {
    // Only the current ADMIN_EMAIL is ever queried; old email is irrelevant.
    process.env.ADMIN_EMAIL = 'admin@switched.com';
    process.env.ADMIN_PASSWORD = 'Pass123!';
    mockQuery
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [] });

    await initAdmin();

    const selectCalls = mockQuery.mock.calls.filter(([sql]) =>
      sql.includes('SELECT id FROM users')
    );
    expect(selectCalls).toHaveLength(1);
    expect(selectCalls[0][1]).toEqual(['admin@switched.com']);
  });
});

// ── DB error handling ─────────────────────────────────────────────────────────

describe('initAdmin — database error', () => {
  beforeEach(() => {
    process.env.ADMIN_EMAIL = 'admin@example.com';
    process.env.ADMIN_PASSWORD = 'Pass123!';
    mockQuery.mockRejectedValueOnce(new Error('connection refused'));
  });

  it('does not throw when DB query fails', async () => {
    await expect(initAdmin()).resolves.toBeUndefined();
  });

  it('logs error message to console.error', async () => {
    const spy = jest.spyOn(console, 'error').mockImplementation(() => {});
    await initAdmin();
    expect(spy).toHaveBeenCalledWith(
      expect.stringContaining('initAdmin error'),
      expect.stringContaining('connection refused')
    );
  });
});

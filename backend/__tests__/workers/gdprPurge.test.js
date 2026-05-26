'use strict';

require('../setup');

jest.useFakeTimers();

let mockQuery, mockPoolConnect, mockClient;
let runPurgeCycle, purgeUser, getMetrics, startGdprPurgeWorker;

beforeEach(() => {
  jest.resetModules();
  jest.clearAllTimers();

  mockClient = {
    query: jest.fn().mockResolvedValue({ rows: [] }),
    release: jest.fn(),
  };
  mockPoolConnect = jest.fn().mockResolvedValue(mockClient);
  mockQuery = jest.fn().mockResolvedValue({ rows: [], rowCount: 0 });

  jest.doMock('../../config/database', () => ({
    query: mockQuery,
    pool: { connect: mockPoolConnect },
  }));

  ({ runPurgeCycle, purgeUser, getMetrics, startGdprPurgeWorker } =
    require('../../workers/gdprPurge'));
});

// ── RETENTION_DAYS constant ───────────────────────────────────────────────────

describe('RETENTION_DAYS constant', () => {
  it('exports RETENTION_DAYS = 30 matching documented 30-day window', () => {
    const mod = require('../../workers/gdprPurge');
    // The module uses RETENTION_DAYS = 30 internally; verify via startGdprPurgeWorker log
    const spy = jest.spyOn(process.stdout, 'write').mockImplementation(() => {});
    startGdprPurgeWorker();
    const logs = spy.mock.calls.map(c => JSON.parse(c[0]));
    const startLog = logs.find(l => l.msg === 'gdpr purge worker started');
    expect(startLog).toBeDefined();
    expect(startLog.retentionDays).toBe(30);
    spy.mockRestore();
  });
});

// ── runPurgeCycle ─────────────────────────────────────────────────────────────

describe('runPurgeCycle', () => {
  it('scans data_deletion_requests using scheduled_wipe_at <= NOW()', async () => {
    mockQuery.mockResolvedValueOnce({ rows: [] });

    await runPurgeCycle();

    const [sql] = mockQuery.mock.calls[0];
    expect(sql).toMatch(/data_deletion_requests/i);
    expect(sql).toMatch(/scheduled_wipe_at\s*<=\s*NOW\(\)/i);
    expect(sql).toMatch(/status\s*=\s*'pending'/i);
  });

  it('does not purge rows with NULL scheduled_wipe_at (they have no <= NOW() match)', async () => {
    // This test documents the invariant: the query must use scheduled_wipe_at <= NOW()
    // so rows with NULL scheduled_wipe_at (from incorrect INSERTs) are NOT silently purged.
    mockQuery.mockResolvedValueOnce({ rows: [] });

    await runPurgeCycle();

    const [sql] = mockQuery.mock.calls[0];
    // Confirm NULL-safe comparison is NOT used (no IS NOT NULL bypass)
    expect(sql).not.toMatch(/IS NOT NULL/i);
  });

  it('logs nothing-to-purge when scan returns empty', async () => {
    mockQuery.mockResolvedValueOnce({ rows: [] });
    const spy = jest.spyOn(process.stdout, 'write').mockImplementation(() => {});

    await runPurgeCycle();

    const logs = spy.mock.calls.map(c => JSON.parse(c[0]));
    expect(logs.some(l => l.msg === 'gdpr purge scan: nothing to purge')).toBe(true);
    spy.mockRestore();
  });

  it('calls purgeUser for each due row', async () => {
    const rows = [
      { id: 'req-1', user_id: 'user-1' },
      { id: 'req-2', user_id: 'user-2' },
    ];
    mockQuery.mockResolvedValueOnce({ rows });
    mockPoolConnect.mockClear(); // reset count before the cycle runs

    await runPurgeCycle();

    // Two purgeUser calls → two pool.connect() calls (one per user)
    expect(mockPoolConnect).toHaveBeenCalledTimes(2);
  });

  it('updates metrics after cycle', async () => {
    mockQuery.mockResolvedValueOnce({ rows: [] });

    await runPurgeCycle();

    const m = getMetrics();
    expect(m.lastRunAt).not.toBeNull();
  });

  it('handles scan DB error without throwing', async () => {
    mockQuery.mockRejectedValueOnce(new Error('DB down'));
    const spy = jest.spyOn(process.stderr, 'write').mockImplementation(() => {});

    await expect(runPurgeCycle()).resolves.toBeUndefined();

    const logs = spy.mock.calls.map(c => JSON.parse(c[0]));
    expect(logs.some(l => l.level === 'error' && l.msg === 'gdpr purge scan failed')).toBe(true);
    spy.mockRestore();
  });
});

// ── purgeUser ─────────────────────────────────────────────────────────────────

describe('purgeUser', () => {
  beforeEach(() => {
    mockClient.query.mockResolvedValue({ rows: [] });
  });

  it('runs BEGIN + COMMIT on success', async () => {
    await purgeUser('user-abc', 'req-abc');

    const calls = mockClient.query.mock.calls.map(c => c[0]);
    expect(calls[0]).toBe('BEGIN');
    expect(calls[calls.length - 1]).toBe('COMMIT');
  });

  it('anonymizes users row (not hard-delete)', async () => {
    await purgeUser('user-abc', 'req-abc');

    const calls = mockClient.query.mock.calls.map(c => c[0]);
    const updateUsers = calls.find(s => /UPDATE users/i.test(s));
    expect(updateUsers).toBeDefined();
    expect(updateUsers).toMatch(/deleted_.*@purged\.invalid/i);
  });

  it('marks deletion request completed', async () => {
    await purgeUser('user-abc', 'req-abc');

    const calls = mockClient.query.mock.calls.map(c => c[0]);
    const completedUpdate = calls.find(s =>
      /UPDATE data_deletion_requests/i.test(s) && /completed/i.test(s)
    );
    expect(completedUpdate).toBeDefined();
  });

  it('ROLLBACKs and returns false on DB error', async () => {
    mockClient.query
      .mockResolvedValueOnce({ rows: [] }) // BEGIN
      .mockRejectedValueOnce(new Error('constraint violation')); // UPDATE users

    const result = await purgeUser('user-bad', 'req-bad');

    expect(result).toBe(false);
    const calls = mockClient.query.mock.calls.map(c => c[0]);
    expect(calls).toContain('ROLLBACK');
  });

  it('releases the client even on failure', async () => {
    mockClient.query
      .mockResolvedValueOnce({ rows: [] })
      .mockRejectedValueOnce(new Error('fail'));

    await purgeUser('user-x', 'req-x');

    expect(mockClient.release).toHaveBeenCalledTimes(1);
  });
});

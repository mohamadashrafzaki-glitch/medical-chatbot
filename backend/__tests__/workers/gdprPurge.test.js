'use strict';

require('../setup');

jest.useFakeTimers();

let mockQuery, mockClient, mockConnect;
let runPurgeCycle, purgeUser, getMetrics, startGdprPurgeWorker;

beforeEach(() => {
  jest.resetModules();
  jest.clearAllTimers();

  mockQuery = jest.fn().mockResolvedValue({ rows: [], rowCount: 0 });

  mockClient = {
    query: jest.fn().mockResolvedValue({ rows: [], rowCount: 0 }),
    release: jest.fn(),
  };
  mockConnect = jest.fn().mockResolvedValue(mockClient);

  jest.doMock('../../config/database', () => ({
    query: mockQuery,
    pool: { connect: mockConnect },
  }));

  ({ runPurgeCycle, purgeUser, getMetrics, startGdprPurgeWorker } =
    require('../../workers/gdprPurge'));
});

afterEach(() => {
  jest.clearAllTimers();
});

// ── RETENTION_DAYS constant ───────────────────────────────────────────────────

describe('RETENTION_DAYS constant', () => {
  it('exports RETENTION_DAYS = 30 matching documented 30-day window', () => {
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
  it('queries data_deletion_requests for pending rows due for wipe', async () => {
    mockQuery.mockResolvedValueOnce({ rows: [] });

    await runPurgeCycle();

    expect(mockQuery).toHaveBeenCalledTimes(1);
    const [sql] = mockQuery.mock.calls[0];
    expect(sql).toMatch(/SELECT.*id.*user_id.*FROM data_deletion_requests/is);
    expect(sql).toMatch(/status\s*=\s*'pending'/i);
    expect(sql).toMatch(/scheduled_wipe_at\s*<=\s*NOW\(\)/i);
  });

  it('does not purge rows with NULL scheduled_wipe_at (no IS NOT NULL bypass)', async () => {
    mockQuery.mockResolvedValueOnce({ rows: [] });

    await runPurgeCycle();

    const [sql] = mockQuery.mock.calls[0];
    expect(sql).toMatch(/scheduled_wipe_at\s*<=\s*NOW\(\)/i);
    expect(sql).not.toMatch(/IS NOT NULL/i);
  });

  it('logs "nothing to purge" when no rows returned', async () => {
    mockQuery.mockResolvedValueOnce({ rows: [] });
    const spy = jest.spyOn(process.stdout, 'write').mockImplementation(() => {});

    await runPurgeCycle();

    const written = spy.mock.calls.map(c => JSON.parse(c[0]));
    const log = written.find(l => l.msg && l.msg.includes('nothing to purge'));
    expect(log).toBeDefined();
    spy.mockRestore();
  });

  it('calls purgeUser for each returned row', async () => {
    const rows = [
      { id: 'req-1', user_id: 'user-1' },
      { id: 'req-2', user_id: 'user-2' },
    ];
    mockQuery.mockResolvedValueOnce({ rows });
    // Each purgeUser transaction: BEGIN, 8 queries, COMMIT
    mockClient.query.mockResolvedValue({ rows: [], rowCount: 1 });

    await runPurgeCycle();

    expect(mockConnect).toHaveBeenCalledTimes(2);
  });

  it('increments metrics after successful purges', async () => {
    const rows = [{ id: 'req-3', user_id: 'user-3' }];
    mockQuery.mockResolvedValueOnce({ rows });
    mockClient.query.mockResolvedValue({ rows: [], rowCount: 1 });

    await runPurgeCycle();

    const m = getMetrics();
    expect(m.lastPurgedCount).toBe(1);
    expect(m.totalPurged).toBeGreaterThanOrEqual(1);
  });

  it('logs scan error and returns without crashing when DB query fails', async () => {
    mockQuery.mockRejectedValueOnce(new Error('connection refused'));
    const spy = jest.spyOn(process.stderr, 'write').mockImplementation(() => {});

    await expect(runPurgeCycle()).resolves.toBeUndefined();

    const written = spy.mock.calls.map(c => JSON.parse(c[0]));
    const errLog = written.find(l => l.level === 'error');
    expect(errLog).toBeDefined();
    expect(errLog.error).toBe('connection refused');
    spy.mockRestore();
  });

  it('updates lastRunAt on each cycle', async () => {
    mockQuery.mockResolvedValueOnce({ rows: [] });

    const before = new Date().toISOString();
    await runPurgeCycle();

    const m = getMetrics();
    expect(m.lastRunAt).toBeDefined();
    expect(m.lastRunAt >= before).toBe(true);
  });
});

// ── purgeUser ─────────────────────────────────────────────────────────────────

describe('purgeUser', () => {
  it('opens a transaction and anonymizes the users row', async () => {
    mockClient.query.mockResolvedValue({ rows: [], rowCount: 1 });

    await purgeUser('user-a', 'req-a');

    const calls = mockClient.query.mock.calls.map(c => c[0]);
    expect(calls[0]).toBe('BEGIN');
    const updateUsersCall = calls.find(
      sql => typeof sql === 'string' && /UPDATE users/i.test(sql)
    );
    expect(updateUsersCall).toBeDefined();
    expect(updateUsersCall).toMatch(/email\s*=/i);
    expect(updateUsersCall).toMatch(/password_hash\s*=/i);
  });

  it('marks data_deletion_requests completed (wiped_at equivalent)', async () => {
    mockClient.query.mockResolvedValue({ rows: [], rowCount: 1 });

    await purgeUser('user-b', 'req-b');

    const calls = mockClient.query.mock.calls.map(c => c[0]);
    const completionCall = calls.find(
      sql => typeof sql === 'string' && /UPDATE data_deletion_requests/i.test(sql)
    );
    expect(completionCall).toBeDefined();
    expect(completionCall).toMatch(/status\s*=\s*'completed'/i);
    expect(completionCall).toMatch(/completed_at\s*=\s*NOW\(\)/i);
  });

  it('issues COMMIT on success', async () => {
    mockClient.query.mockResolvedValue({ rows: [], rowCount: 1 });

    await purgeUser('user-c', 'req-c');

    const calls = mockClient.query.mock.calls.map(c => c[0]);
    expect(calls).toContain('COMMIT');
  });

  it('deletes personal health data (user_consents, medications, etc.)', async () => {
    mockClient.query.mockResolvedValue({ rows: [], rowCount: 1 });

    await purgeUser('user-d', 'req-d');

    const calls = mockClient.query.mock.calls.map(c => c[0]);
    const deleteTables = ['user_consents', 'insurance_info', 'medications', 'reports', 'notifications'];
    for (const table of deleteTables) {
      const found = calls.find(
        sql => typeof sql === 'string' && new RegExp(`DELETE FROM ${table}`, 'i').test(sql)
      );
      expect(found).toBeDefined();
    }
  });

  it('returns true on success', async () => {
    mockClient.query.mockResolvedValue({ rows: [], rowCount: 1 });

    const result = await purgeUser('user-e', 'req-e');

    expect(result).toBe(true);
  });

  it('rolls back and returns false on query error — does not throw', async () => {
    mockClient.query
      .mockResolvedValueOnce({ rows: [] }) // BEGIN
      .mockRejectedValueOnce(new Error('deadlock detected')); // UPDATE users fails

    const spy = jest.spyOn(process.stderr, 'write').mockImplementation(() => {});

    const result = await purgeUser('user-f', 'req-f');

    expect(result).toBe(false);

    const calls = mockClient.query.mock.calls.map(c => c[0]);
    expect(calls).toContain('ROLLBACK');
    spy.mockRestore();
  });

  it('logs error details without crashing on failure', async () => {
    mockClient.query
      .mockResolvedValueOnce({ rows: [] }) // BEGIN
      .mockRejectedValueOnce(new Error('FK violation'));

    const spy = jest.spyOn(process.stderr, 'write').mockImplementation(() => {});

    await purgeUser('user-g', 'req-g');

    const written = spy.mock.calls.map(c => JSON.parse(c[0]));
    const errLog = written.find(l => l.level === 'error' && l.msg === 'gdpr purge failed');
    expect(errLog).toBeDefined();
    expect(errLog.userId).toBe('user-g');
    expect(errLog.requestId).toBe('req-g');
    expect(errLog.error).toBe('FK violation');
    spy.mockRestore();
  });

  it('always releases the DB client even on error', async () => {
    mockClient.query
      .mockResolvedValueOnce({ rows: [] }) // BEGIN
      .mockRejectedValueOnce(new Error('timeout'));
    mockClient.query.mockResolvedValue({ rows: [] }); // ROLLBACK

    await purgeUser('user-h', 'req-h');

    expect(mockClient.release).toHaveBeenCalledTimes(1);
  });

  it('appends error to metrics ring-buffer on failure', async () => {
    mockClient.query
      .mockResolvedValueOnce({ rows: [] }) // BEGIN
      .mockRejectedValueOnce(new Error('ring-buffer-test'));
    mockClient.query.mockResolvedValue({ rows: [] }); // ROLLBACK

    jest.spyOn(process.stderr, 'write').mockImplementation(() => {});

    await purgeUser('user-i', 'req-i');

    const m = getMetrics();
    const entry = m.errors.find(e => e.error === 'ring-buffer-test');
    expect(entry).toBeDefined();
    expect(entry.userId).toBe('user-i');
  });
});

// ── startGdprPurgeWorker ──────────────────────────────────────────────────────

describe('startGdprPurgeWorker', () => {
  it('registers a repeating interval and runs an initial cycle', () => {
    mockQuery.mockResolvedValue({ rows: [] });
    const spy = jest.spyOn(process.stdout, 'write').mockImplementation(() => {});

    startGdprPurgeWorker();

    // setInterval should be registered
    expect(jest.getTimerCount()).toBeGreaterThanOrEqual(1);
    spy.mockRestore();
  });
});

// ── getMetrics ────────────────────────────────────────────────────────────────

describe('getMetrics', () => {
  it('returns a shallow copy so callers cannot mutate internal state', () => {
    const m1 = getMetrics();
    m1.totalPurged = 9999;
    const m2 = getMetrics();
    expect(m2.totalPurged).not.toBe(9999);
  });
});

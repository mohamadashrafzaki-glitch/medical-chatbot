'use strict';

require('../setup');

jest.useFakeTimers();

let mockQuery;
let purgeOldAuditLogs, startAuditRetentionWorker, getMetrics;

beforeEach(() => {
  jest.resetModules();
  jest.clearAllTimers();

  mockQuery = jest.fn().mockResolvedValue({ rows: [], rowCount: 0 });

  jest.doMock('../../config/database', () => ({ query: mockQuery }));

  ({ purgeOldAuditLogs, startAuditRetentionWorker, getMetrics } =
    require('../../workers/auditRetention'));
});

afterEach(() => {
  jest.clearAllTimers();
});

// ── purgeOldAuditLogs ─────────────────────────────────────────────────────────

describe('purgeOldAuditLogs', () => {
  it('calls query to delete audit logs older than 2 years', async () => {
    mockQuery.mockResolvedValueOnce({ rows: [], rowCount: 3 });

    await purgeOldAuditLogs();

    expect(mockQuery).toHaveBeenCalledTimes(1);
    const [sql] = mockQuery.mock.calls[0];
    expect(sql).toMatch(/DELETE FROM audit_logs/i);
    expect(sql).toMatch(/2 years/i);
  });

  it('accumulates deletedCount across calls', async () => {
    mockQuery.mockResolvedValueOnce({ rows: [], rowCount: 4 });
    mockQuery.mockResolvedValueOnce({ rows: [], rowCount: 6 });

    await purgeOldAuditLogs();
    await purgeOldAuditLogs();

    expect(getMetrics().deletedCount).toBe(10);
  });

  it('sets lastRunAt on success', async () => {
    mockQuery.mockResolvedValueOnce({ rows: [], rowCount: 0 });

    await purgeOldAuditLogs();

    expect(getMetrics().lastRunAt).not.toBeNull();
    expect(typeof getMetrics().lastRunAt).toBe('string');
  });

  it('clears lastError on success', async () => {
    mockQuery.mockRejectedValueOnce(new Error('first failure'));
    await purgeOldAuditLogs();

    mockQuery.mockResolvedValueOnce({ rows: [], rowCount: 1 });
    await purgeOldAuditLogs();

    expect(getMetrics().lastError).toBeNull();
  });

  it('handles rowCount null without throwing', async () => {
    mockQuery.mockResolvedValueOnce({ rows: [], rowCount: null });

    await expect(purgeOldAuditLogs()).resolves.toBeUndefined();

    expect(getMetrics().deletedCount).toBe(0);
  });

  it('logs info to stdout on success', async () => {
    mockQuery.mockResolvedValueOnce({ rows: [], rowCount: 2 });
    const spy = jest.spyOn(process.stdout, 'write').mockImplementation(() => {});

    await purgeOldAuditLogs();

    const logs = spy.mock.calls.map(c => JSON.parse(c[0]));
    const infoLog = logs.find(l => l.level === 'info');
    expect(infoLog).toBeDefined();
    expect(infoLog.msg).toMatch(/purge/i);
    spy.mockRestore();
  });

  // ── DB error handling ───────────────────────────────────────────────────────

  it('does not throw when query rejects', async () => {
    mockQuery.mockRejectedValueOnce(new Error('DB offline'));

    await expect(purgeOldAuditLogs()).resolves.toBeUndefined();
  });

  it('sets lastError when DB fails', async () => {
    mockQuery.mockRejectedValueOnce(new Error('connection timeout'));

    await purgeOldAuditLogs();

    expect(getMetrics().lastError).toBe('connection timeout');
  });

  it('sets lastRunAt even on DB failure', async () => {
    mockQuery.mockRejectedValueOnce(new Error('DB down'));

    await purgeOldAuditLogs();

    expect(getMetrics().lastRunAt).not.toBeNull();
  });

  it('logs error to stderr on DB failure', async () => {
    mockQuery.mockRejectedValueOnce(new Error('disk full'));
    const spy = jest.spyOn(process.stderr, 'write').mockImplementation(() => {});

    await purgeOldAuditLogs();

    const logs = spy.mock.calls.map(c => JSON.parse(c[0]));
    const errLog = logs.find(l => l.level === 'error');
    expect(errLog).toBeDefined();
    expect(errLog.error).toBe('disk full');
    spy.mockRestore();
  });

  it('does not increment deletedCount on DB failure', async () => {
    mockQuery.mockRejectedValueOnce(new Error('fail'));

    await purgeOldAuditLogs();

    expect(getMetrics().deletedCount).toBe(0);
  });
});

// ── getMetrics ────────────────────────────────────────────────────────────────

describe('getMetrics', () => {
  it('returns a copy of metrics (not the internal object)', async () => {
    const m1 = getMetrics();
    const m2 = getMetrics();
    expect(m1).not.toBe(m2);
  });

  it('initial state has deletedCount=0, lastRunAt=null, lastError=null', () => {
    const m = getMetrics();
    expect(m.deletedCount).toBe(0);
    expect(m.lastRunAt).toBeNull();
    expect(m.lastError).toBeNull();
  });
});

// ── startAuditRetentionWorker ─────────────────────────────────────────────────

describe('startAuditRetentionWorker', () => {
  it('calls purgeOldAuditLogs immediately on start', async () => {
    mockQuery.mockResolvedValue({ rows: [], rowCount: 0 });

    startAuditRetentionWorker();
    // flush the immediate async call (no timer advance needed)
    await Promise.resolve();

    expect(mockQuery).toHaveBeenCalled();
  });

  it('schedules an interval timer', () => {
    startAuditRetentionWorker();
    expect(jest.getTimerCount()).toBeGreaterThanOrEqual(1);
  });

  it('fires purgeOldAuditLogs again after one interval (24 h)', async () => {
    mockQuery.mockResolvedValue({ rows: [], rowCount: 0 });

    startAuditRetentionWorker();
    await Promise.resolve(); // flush immediate call

    const callsAfterStart = mockQuery.mock.calls.length;

    // advance exactly one 24-hour interval
    await jest.advanceTimersByTimeAsync(24 * 60 * 60 * 1000);

    expect(mockQuery.mock.calls.length).toBeGreaterThan(callsAfterStart);
  });
});

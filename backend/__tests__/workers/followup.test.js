'use strict';

require('../setup');

jest.useFakeTimers();

let mockQuery, mockSendPush;
let fireReminder, scheduleReminder, scanAndSchedule, purgeOldFiredReminders, logger, _scheduled;

beforeEach(() => {
  jest.resetModules();
  jest.clearAllTimers();

  mockQuery = jest.fn().mockResolvedValue({ rows: [], rowCount: 0 });
  mockSendPush = jest.fn().mockResolvedValue(true);

  jest.doMock('../../config/database', () => ({ query: mockQuery }));
  jest.doMock('../../utils/fcm', () => ({ sendPushToUser: mockSendPush }));

  ({ fireReminder, scheduleReminder, scanAndSchedule, purgeOldFiredReminders, logger, _scheduled } =
    require('../../workers/followup'));
});

afterEach(() => {
  jest.clearAllTimers();
});

// ── logger ────────────────────────────────────────────────────────────────────

describe('logger', () => {
  it('writes JSON with level and ts to stdout (info)', () => {
    const spy = jest.spyOn(process.stdout, 'write').mockImplementation(() => {});
    logger.info('test msg', { foo: 'bar' });
    expect(spy).toHaveBeenCalledTimes(1);
    const parsed = JSON.parse(spy.mock.calls[0][0]);
    expect(parsed.level).toBe('info');
    expect(parsed.msg).toBe('test msg');
    expect(parsed.foo).toBe('bar');
    expect(parsed.ts).toBeDefined();
    spy.mockRestore();
  });

  it('writes JSON with level error to stderr', () => {
    const spy = jest.spyOn(process.stderr, 'write').mockImplementation(() => {});
    logger.error('something broke', { reminderId: 'r1', error: 'oops' });
    expect(spy).toHaveBeenCalledTimes(1);
    const parsed = JSON.parse(spy.mock.calls[0][0]);
    expect(parsed.level).toBe('error');
    expect(parsed.msg).toBe('something broke');
    spy.mockRestore();
  });
});

// ── scheduleReminder ──────────────────────────────────────────────────────────

describe('scheduleReminder', () => {
  it('adds reminder to scheduled Set and queues a setTimeout', () => {
    const row = { id: 'r1', patient_id: 'p1', fire_at: new Date(Date.now() + 5000).toISOString() };
    expect(_scheduled.size).toBe(0);
    scheduleReminder(row);
    expect(_scheduled.has('r1')).toBe(true);
    expect(jest.getTimerCount()).toBe(1);
  });

  it('does not double-schedule the same reminder ID', () => {
    const row = { id: 'r2', patient_id: 'p2', fire_at: new Date(Date.now() + 5000).toISOString() };
    scheduleReminder(row);
    scheduleReminder(row);
    expect(_scheduled.size).toBe(1);
    expect(jest.getTimerCount()).toBe(1);
  });

  it('uses delay = 0 for past fire_at', () => {
    const row = { id: 'r3', patient_id: 'p3', fire_at: new Date(Date.now() - 10000).toISOString() };
    scheduleReminder(row);
    expect(_scheduled.has('r3')).toBe(true);
  });
});

// ── fireReminder ──────────────────────────────────────────────────────────────

describe('fireReminder', () => {
  it('sends push and updates DB on success', async () => {
    mockSendPush.mockResolvedValueOnce(true);
    mockQuery.mockResolvedValueOnce({ rows: [] });

    const row = { id: 'r4', patient_id: 'p4', fire_at: new Date().toISOString() };
    await fireReminder(row);

    expect(mockSendPush).toHaveBeenCalledWith(
      'p4',
      'Follow-up Reminder',
      expect.any(String)
    );
    expect(mockQuery).toHaveBeenCalledWith(
      'UPDATE followup_reminders SET fired = true WHERE id = $1',
      ['r4']
    );
  });

  it('removes reminder from scheduled Set after firing', async () => {
    const row = { id: 'r5', patient_id: 'p5', fire_at: new Date().toISOString() };
    _scheduled.add('r5');
    await fireReminder(row);
    expect(_scheduled.has('r5')).toBe(false);
  });

  it('logs error and cleans up scheduled Set when push fails', async () => {
    mockSendPush.mockRejectedValueOnce(new Error('FCM unreachable'));
    const spy = jest.spyOn(process.stderr, 'write').mockImplementation(() => {});
    const row = { id: 'r6', patient_id: 'p6', fire_at: new Date().toISOString() };
    _scheduled.add('r6');

    await fireReminder(row);

    expect(_scheduled.has('r6')).toBe(false);
    const written = spy.mock.calls.map(c => JSON.parse(c[0]));
    const errLog = written.find(l => l.level === 'error');
    expect(errLog).toBeDefined();
    expect(errLog.reminderId).toBe('r6');
    spy.mockRestore();
  });

  it('fires through setTimeout when scheduled via scheduleReminder', async () => {
    mockSendPush.mockResolvedValue(true);
    mockQuery.mockResolvedValue({ rows: [] });

    const row = { id: 'r7', patient_id: 'p7', fire_at: new Date(Date.now() + 3000).toISOString() };
    scheduleReminder(row);

    expect(mockSendPush).not.toHaveBeenCalled();

    await jest.runAllTimersAsync();

    expect(mockSendPush).toHaveBeenCalledTimes(1);
    expect(_scheduled.has('r7')).toBe(false);
  });
});

// ── scanAndSchedule ───────────────────────────────────────────────────────────

describe('scanAndSchedule', () => {
  it('queries with INTERVAL param and schedules each returned row', async () => {
    const rows = [
      { id: 's1', patient_id: 'p1', fire_at: new Date(Date.now() + 1000).toISOString() },
      { id: 's2', patient_id: 'p2', fire_at: new Date(Date.now() + 2000).toISOString() },
    ];
    mockQuery.mockResolvedValueOnce({ rows });

    await scanAndSchedule();

    expect(mockQuery).toHaveBeenCalledWith(
      expect.stringContaining('$1::INTERVAL'),
      ['1 hour']
    );
    expect(_scheduled.has('s1')).toBe(true);
    expect(_scheduled.has('s2')).toBe(true);
    expect(jest.getTimerCount()).toBe(2);
  });

  it('handles DB error without throwing', async () => {
    mockQuery.mockRejectedValueOnce(new Error('DB down'));
    const spy = jest.spyOn(process.stderr, 'write').mockImplementation(() => {});

    await expect(scanAndSchedule()).resolves.toBeUndefined();

    const written = spy.mock.calls.map(c => JSON.parse(c[0]));
    const errLog = written.find(l => l.level === 'error' && l.msg === 'followup scan error');
    expect(errLog).toBeDefined();
    spy.mockRestore();
  });

  it('does not re-schedule rows already in scheduled Set', async () => {
    const row = { id: 's3', patient_id: 'p3', fire_at: new Date(Date.now() + 500).toISOString() };
    mockQuery.mockResolvedValue({ rows: [row], rowCount: 0 });

    await scanAndSchedule();
    const timerCountAfterFirst = jest.getTimerCount();

    await scanAndSchedule();

    expect(jest.getTimerCount()).toBe(timerCountAfterFirst);
  });
});

// ── purgeOldFiredReminders ────────────────────────────────────────────────────

describe('purgeOldFiredReminders', () => {
  it('issues DELETE for fired=true rows older than 90 days', async () => {
    mockQuery.mockResolvedValueOnce({ rows: [], rowCount: 5 });

    await purgeOldFiredReminders();

    expect(mockQuery).toHaveBeenCalledTimes(1);
    const [sql, params] = mockQuery.mock.calls[0];
    expect(sql).toMatch(/DELETE FROM followup_reminders/i);
    expect(sql).toMatch(/fired\s*=\s*true/i);
    expect(sql).toMatch(/\$1::INTERVAL/i);
    expect(params[0]).toContain('90');
  });

  it('accumulates purgedCount across calls', async () => {
    mockQuery.mockResolvedValueOnce({ rows: [], rowCount: 3 });
    mockQuery.mockResolvedValueOnce({ rows: [], rowCount: 7 });

    await purgeOldFiredReminders();
    await purgeOldFiredReminders();

    const { getMetrics } = require('../../workers/followup');
    expect(getMetrics().purgedCount).toBe(10);
  });

  it('handles rowCount null/undefined without throwing', async () => {
    mockQuery.mockResolvedValueOnce({ rows: [], rowCount: null });

    await expect(purgeOldFiredReminders()).resolves.toBeUndefined();

    const { getMetrics } = require('../../workers/followup');
    expect(getMetrics().purgedCount).toBe(0);
  });

  it('logs error and sets lastPurgeError when DB fails', async () => {
    mockQuery.mockRejectedValueOnce(new Error('DB offline'));
    const spy = jest.spyOn(process.stderr, 'write').mockImplementation(() => {});

    await purgeOldFiredReminders();

    const written = spy.mock.calls.map(c => JSON.parse(c[0]));
    const errLog = written.find(l => l.level === 'error' && l.msg === 'followup reminders purge failed');
    expect(errLog).toBeDefined();
    expect(errLog.error).toBe('DB offline');

    const { getMetrics } = require('../../workers/followup');
    expect(getMetrics().lastPurgeError).toBe('DB offline');
    spy.mockRestore();
  });

  it('does not throw on DB error', async () => {
    mockQuery.mockRejectedValueOnce(new Error('timeout'));
    await expect(purgeOldFiredReminders()).resolves.toBeUndefined();
  });
});

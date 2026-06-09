'use strict';
const {
  computeNextDoseTime,
  computeReminder,
  _internal,
} = require('../../services/scheduling/computeNextDose');

const TZ = 'Africa/Cairo'; // UTC+3 in June (Egypt observes DST Apr–Oct)

// rhythm profile: wake 07:00, breakfast 08:00, lunch 13:00, dinner 19:00, bed 23:00 (local)
const profile = {
  timezone: TZ,
  wake: '07:00', breakfast: '08:00', lunch: '13:00', dinner: '19:00', bedtime: '23:00',
};

describe('Paradigm 1 — interval shifting (anchored to actual ingestion)', () => {
  const rule = {
    paradigm: 'interval', intervalMinutes: 360, // q6h
    driftCapMinutes: null, respectSleepWindow: false,
  };

  test('shifts next dose 6h from ACTUAL taken time, not the planned time', () => {
    // Arrange: dose planned 12:00 UTC, actually taken 13:00 UTC
    const takenAt = new Date('2026-06-10T13:00:00Z');

    // Act
    const next = computeNextDoseTime(rule, takenAt, profile, takenAt);

    // Assert: 13:00 + 6h = 19:00 UTC (the 7 PM in the spec example)
    expect(next.scheduledAt.toISOString()).toBe('2026-06-10T19:00:00.000Z');
    expect(next.anchor).toBeNull();
  });

  test('uses now as base when there is no prior ingestion', () => {
    const now = new Date('2026-06-10T08:00:00Z');
    const next = computeNextDoseTime(rule, null, profile, now);
    expect(next.scheduledAt.toISOString()).toBe('2026-06-10T14:00:00.000Z');
  });

  test('drift cap clamps a runaway late chain', () => {
    const capped = { ...rule, driftCapMinutes: 30 };
    const takenAt = new Date('2026-06-10T15:00:00Z'); // 3h late vs a 12:00 plan
    const prevExpected = new Date('2026-06-10T12:00:00Z');
    // planned next = 18:00, cap +30m => 18:30 max, raw would be 21:00
    const next = computeNextDoseTime(capped, takenAt, profile, takenAt, prevExpected);
    expect(next.scheduledAt.toISOString()).toBe('2026-06-10T18:30:00.000Z');
  });
});

describe('Paradigm 1 — sleep-window guard', () => {
  const rule = {
    paradigm: 'interval', intervalMinutes: 360,
    driftCapMinutes: null, respectSleepWindow: true,
  };

  test('defers a dose that lands inside sleep to wake time', () => {
    // taken 23:00 local = 20:00 UTC; +6h = 02:00 UTC = 05:00 local (inside 23-07 sleep)
    const takenAt = new Date('2026-06-10T20:00:00Z');
    const next = computeNextDoseTime(rule, takenAt, profile, takenAt);
    // deferred to wake 07:00 local on 2026-06-11 = 04:00 UTC
    expect(next.scheduledAt.toISOString()).toBe('2026-06-11T04:00:00.000Z');
  });
});

describe('Paradigm 2 — lifestyle-anchored (before meals)', () => {
  const rule = {
    paradigm: 'lifestyle_anchored',
    anchorPoints: ['breakfast', 'lunch', 'dinner'],
    anchorOffsetMinutes: -30, // 30 min before meal
  };

  test('picks the soonest upcoming anchor minus offset', () => {
    // now 07:00 local (04:00 UTC). Next = breakfast 08:00 local - 30m = 07:30 local = 04:30 UTC
    const now = new Date('2026-06-10T04:00:00Z');
    const next = computeNextDoseTime(rule, null, profile, now);
    expect(next.scheduledAt.toISOString()).toBe('2026-06-10T04:30:00.000Z');
    expect(next.anchor).toBe('breakfast');
  });

  test('rolls to tomorrow breakfast after the last anchor of today passes', () => {
    // now 21:00 local (18:00 UTC) — dinner 18:30 local already passed.
    const now = new Date('2026-06-10T18:00:00Z');
    const next = computeNextDoseTime(rule, null, profile, now);
    // next is breakfast tomorrow 07:30 local = 04:30 UTC on 06-11
    expect(next.scheduledAt.toISOString()).toBe('2026-06-11T04:30:00.000Z');
    expect(next.anchor).toBe('breakfast');
  });

  test('throws when profile missing', () => {
    expect(() => computeNextDoseTime(rule, null, null, new Date())).toThrow(/profile required/);
  });
});

describe('rule lifecycle', () => {
  test('returns null once the rule has ended', () => {
    const rule = { paradigm: 'interval', intervalMinutes: 360, endsOn: '2026-06-09' };
    const now = new Date('2026-06-10T08:00:00Z');
    expect(computeNextDoseTime(rule, null, profile, now)).toBeNull();
  });

  test('unknown paradigm throws', () => {
    expect(() => computeNextDoseTime({ paradigm: 'bogus' }, null, profile, new Date()))
      .toThrow(/unknown paradigm/);
  });
});

describe('persistent notification loop', () => {
  const rule = { reminderIntervalMinutes: 10, reminderMaxAttempts: 6 };

  test('schedules next ping 10 min out and increments count', () => {
    const now = new Date('2026-06-10T12:00:00Z');
    const r = computeReminder({ reminderCount: 0 }, rule, now);
    expect(r.action).toBe('ping');
    expect(r.reminderCount).toBe(1);
    expect(r.nextReminderAt.toISOString()).toBe('2026-06-10T12:10:00.000Z');
  });

  test('marks miss after max attempts, stops the loop', () => {
    const r = computeReminder({ reminderCount: 6 }, rule, new Date());
    expect(r.action).toBe('miss');
    expect(r.nextReminderAt).toBeNull();
  });
});

describe('tz helpers', () => {
  test('atLocalTime builds correct UTC instant across the offset', () => {
    const ref = new Date('2026-06-10T04:00:00Z'); // 07:00 Cairo
    const dt = _internal.atLocalTime(ref, 0, '08:00', TZ);
    expect(dt.toISOString()).toBe('2026-06-10T05:00:00.000Z'); // 08:00 Cairo
  });

  test('isInSleepWindow detects across-midnight window', () => {
    const inSleep = new Date('2026-06-10T01:00:00Z'); // 03:00 Cairo
    const awake = new Date('2026-06-10T10:00:00Z');    // 12:00 Cairo
    expect(_internal.isInSleepWindow(inSleep, TZ, '23:00', '07:00')).toBe(true);
    expect(_internal.isInSleepWindow(awake, TZ, '23:00', '07:00')).toBe(false);
  });
});

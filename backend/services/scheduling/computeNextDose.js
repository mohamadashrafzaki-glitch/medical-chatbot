'use strict';
/**
 * Core dose-shifting algorithm. Pure functions — no I/O, no DB, no clock reads
 * except the injectable `now`. Fully unit-testable (Jest).
 *
 * Two paradigms:
 *  - 'interval'           strict timer anchored to ACTUAL ingestion timestamp
 *  - 'lifestyle_anchored' mapped to the patient's daily rhythm profile
 */

const MIN_MS = 60 * 1000;
const DAY_MS = 24 * 60 * 60 * 1000;

// ── timezone helpers (built-in Intl, no external deps) ────────────────────

/** Wall-clock parts of `date` as seen in IANA `tz`. */
function zonedParts(date, tz) {
  const fmt = new Intl.DateTimeFormat('en-US', {
    timeZone: tz, hour12: false,
    year: 'numeric', month: '2-digit', day: '2-digit',
    hour: '2-digit', minute: '2-digit', second: '2-digit',
  });
  const p = {};
  for (const part of fmt.formatToParts(date)) {
    if (part.type !== 'literal') p[part.type] = Number(part.value);
  }
  // Intl can emit hour '24' at midnight in some engines — normalize.
  if (p.hour === 24) p.hour = 0;
  return p; // { year, month, day, hour, minute, second }
}

/** Offset (ms) between `tz` local time and UTC at the instant `date`. */
function tzOffsetMs(date, tz) {
  const p = zonedParts(date, tz);
  const asUTC = Date.UTC(p.year, p.month - 1, p.day, p.hour, p.minute, p.second);
  return asUTC - date.getTime();
}

/** Build the UTC instant for a wall-clock Y-M-D HH:MM in `tz`. */
function zonedWallToUtc(year, month, day, hh, mm, tz) {
  const guess = Date.UTC(year, month - 1, day, hh, mm, 0);
  const off = tzOffsetMs(new Date(guess), tz);
  return new Date(guess - off);
}

/** Minutes-since-midnight for "HH:MM". */
function wallToMinutes(wall) {
  const [h, m] = String(wall).split(':').map(Number);
  return h * 60 + m;
}

/**
 * UTC instant for `wall` ("HH:MM") on the local calendar day of `ref` in `tz`,
 * shifted by `dayOffset` calendar days.
 */
function atLocalTime(ref, dayOffset, wall, tz) {
  const p = zonedParts(ref, tz);
  // shift the calendar day safely through a UTC noon anchor
  const shifted = new Date(Date.UTC(p.year, p.month - 1, p.day + dayOffset, 12));
  const [hh, mm] = String(wall).split(':').map(Number);
  return zonedWallToUtc(
    shifted.getUTCFullYear(), shifted.getUTCMonth() + 1, shifted.getUTCDate(),
    hh, mm, tz,
  );
}

/** Is `date` inside the [bedtime → wake] sleep window (crosses midnight)? */
function isInSleepWindow(date, tz, bedtime, wake) {
  const p = zonedParts(date, tz);
  const t = p.hour * 60 + p.minute;
  const bed = wallToMinutes(bedtime);
  const w = wallToMinutes(wake);
  return bed < w ? (t >= bed && t < w) // same-day window (unusual)
                 : (t >= bed || t < w); // normal: crosses midnight
}

/** Push a dose out of the sleep window forward to wake time. */
function deferOutOfSleep(date, profile) {
  if (!isInSleepWindow(date, profile.timezone, profile.bedtime, profile.wake)) {
    return date;
  }
  const p = zonedParts(date, profile.timezone);
  const t = p.hour * 60 + p.minute;
  const bed = wallToMinutes(profile.bedtime);
  const dayOffset = t >= bed ? 1 : 0; // past bedtime → wake tomorrow; else today
  return atLocalTime(date, dayOffset, profile.wake, profile.timezone);
}

// ── Paradigm 1: interval, anchored to actual ingestion ────────────────────

/**
 * @param {object} rule  { intervalMinutes, driftCapMinutes, respectSleepWindow }
 * @param {Date|string|null} lastTakenTs  actual ingestion time of prior dose
 * @param {object|null} profile  rhythm profile (needed only if respectSleepWindow)
 * @param {Date} now
 * @param {Date|null} prevExpectedAt  the prior dose's planned time (drift clamp)
 */
function nextIntervalDose(rule, lastTakenTs, profile, now, prevExpectedAt) {
  const base = lastTakenTs ? new Date(lastTakenTs) : new Date(now); // ACTUAL, not planned
  let next = new Date(base.getTime() + rule.intervalMinutes * MIN_MS);

  // Optional drift clamp: if user is chronically late, cap how far the strict
  // chain runs away from the original cadence.
  if (rule.driftCapMinutes && prevExpectedAt) {
    const planned = new Date(new Date(prevExpectedAt).getTime() + rule.intervalMinutes * MIN_MS);
    const maxAhead = new Date(planned.getTime() + rule.driftCapMinutes * MIN_MS);
    if (next > maxAhead) next = maxAhead;
  }

  if (rule.respectSleepWindow && profile) {
    next = deferOutOfSleep(next, profile);
  }
  return { expectedAt: next, scheduledAt: next, anchor: null };
}

// ── Paradigm 2: lifestyle-anchored ────────────────────────────────────────

function nextAnchorDose(rule, profile, now) {
  if (!profile) throw new Error('lifestyle profile required for anchored dosing');
  const tz = profile.timezone;
  const candidates = [];
  for (const dayOffset of [0, 1]) {
    for (const anchor of rule.anchorPoints) {
      const wall = profile[anchor];
      if (!wall) continue;
      const dt = new Date(
        atLocalTime(now, dayOffset, wall, tz).getTime()
        + rule.anchorOffsetMinutes * MIN_MS, // negative = before the meal
      );
      candidates.push({ when: dt, anchor });
    }
  }
  const future = candidates.filter(c => c.when > now).sort((a, b) => a.when - b.when);
  if (future.length === 0) throw new Error('no resolvable anchor dose in next 24h');
  const pick = future[0];
  return { expectedAt: pick.when, scheduledAt: pick.when, anchor: pick.anchor };
}

// ── public entry ──────────────────────────────────────────────────────────

/**
 * Compute the dose AFTER the one just resolved.
 * @returns {{expectedAt:Date, scheduledAt:Date, anchor:?string}|null}
 *          null when the rule has ended.
 */
function computeNextDoseTime(rule, lastTakenTs, profile, now = new Date(), prevExpectedAt = null) {
  const ref = new Date(now);
  if (rule.endsOn) {
    const end = new Date(`${rule.endsOn}T23:59:59.999Z`);
    if (ref > end) return null;
  }
  if (rule.paradigm === 'interval') {
    return nextIntervalDose(rule, lastTakenTs, profile, ref, prevExpectedAt);
  }
  if (rule.paradigm === 'lifestyle_anchored') {
    return nextAnchorDose(rule, profile, ref);
  }
  throw new Error(`unknown paradigm: ${rule.paradigm}`);
}

/**
 * Compute the next reminder ping for the persistent notification loop.
 * @returns {{action:'ping'|'miss', nextReminderAt:?Date, reminderCount:number}}
 */
function computeReminder(dose, rule, now = new Date()) {
  if (dose.reminderCount >= rule.reminderMaxAttempts) {
    return { action: 'miss', nextReminderAt: null, reminderCount: dose.reminderCount };
  }
  return {
    action: 'ping',
    nextReminderAt: new Date(new Date(now).getTime() + rule.reminderIntervalMinutes * MIN_MS),
    reminderCount: dose.reminderCount + 1,
  };
}

module.exports = {
  computeNextDoseTime,
  computeReminder,
  // exported for unit tests
  _internal: {
    zonedParts, tzOffsetMs, zonedWallToUtc, atLocalTime,
    isInSleepWindow, deferOutOfSleep, nextIntervalDose, nextAnchorDose,
    MIN_MS, DAY_MS,
  },
};

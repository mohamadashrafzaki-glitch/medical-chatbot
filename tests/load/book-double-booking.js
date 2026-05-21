/**
 * k6 load test: double-booking prevention under concurrency
 *
 * Sends N concurrent POST /api/appointments/book requests for the SAME
 * doctor/date/time slot. The pessimistic DB lock (SELECT ... FOR UPDATE)
 * must ensure exactly one 201 and all others 409. Zero 5xx are allowed.
 *
 * Run:
 *   k6 run tests/load/book-double-booking.js
 *   k6 run tests/load/book-double-booking.js --env BASE_URL=https://api.medime.dev
 *
 * Required env vars:
 *   TEST_PATIENT_EMAIL    patient account email
 *   TEST_PATIENT_PASSWORD patient account password
 *   TEST_DOCTOR_ID        UUID of a verified doctor
 *
 * Optional env vars:
 *   BASE_URL              API base URL (default: https://api.medime.dev)
 *   TEST_LOCATION_ID      UUID of a location (nullable in schema)
 *   TEST_DATE             appointment date YYYY-MM-DD (default: 2030-06-15)
 *   TEST_TIME             appointment time HH:MM   (default: 10:00)
 *   VUS                   concurrent virtual users  (default: 20)
 */

import http from 'k6/http';
import { check } from 'k6';
import { Counter } from 'k6/metrics';

const booked201    = new Counter('appointments_booked_201');
const conflict409  = new Counter('appointments_conflict_409');
const serverErr5xx = new Counter('server_errors_5xx');
const unexpectedStatus = new Counter('unexpected_status_codes');

const VUS      = parseInt(__ENV.VUS  || '20', 10);
const BASE_URL = __ENV.BASE_URL || 'https://api.medime.dev';

export const options = {
  scenarios: {
    concurrent_booking_burst: {
      // shared-iterations distributes exactly VUS iterations across VUS VUs,
      // starting all VUs simultaneously — maximum concurrency for slot contention.
      executor: 'shared-iterations',
      vus: VUS,
      iterations: VUS,
      maxDuration: '60s',
    },
  },
  thresholds: {
    // CRITICAL: zero server errors ever
    server_errors_5xx: ['count==0'],
    // At most one booking can succeed (could be 0 if slot was pre-booked)
    appointments_booked_201: ['count<=1'],
    // All remaining must be 409 conflict responses
    appointments_conflict_409: [`count>=${VUS - 1}`],
    // Zero unexpected status codes (anything other than 201/409)
    unexpected_status_codes: ['count==0'],
    // 95th percentile response time under 3 s
    http_req_duration: ['p(95)<3000'],
  },
};

/**
 * Runs once before any VU starts.
 * Returns shared data passed to every VU as `data` argument.
 */
export function setup() {
  const email    = __ENV.TEST_PATIENT_EMAIL;
  const password = __ENV.TEST_PATIENT_PASSWORD;
  const doctorId = __ENV.TEST_DOCTOR_ID;

  if (!email || !password || !doctorId) {
    throw new Error(
      'Missing required env vars: TEST_PATIENT_EMAIL, TEST_PATIENT_PASSWORD, TEST_DOCTOR_ID'
    );
  }

  const loginRes = http.post(
    `${BASE_URL}/api/auth/login`,
    JSON.stringify({ email, password }),
    { headers: { 'Content-Type': 'application/json' } }
  );

  if (loginRes.status !== 200) {
    throw new Error(
      `Login failed (${loginRes.status}): ${loginRes.body}`
    );
  }

  const body = loginRes.json();
  const token = body.token || body.accessToken || (body.data && body.data.token);

  if (!token) {
    throw new Error(`No token in login response: ${JSON.stringify(body)}`);
  }

  return {
    token,
    doctorId,
    locationId:      __ENV.TEST_LOCATION_ID || null,
    appointmentDate: __ENV.TEST_DATE || '2030-06-15',
    startTime:       __ENV.TEST_TIME || '10:00',
  };
}

/**
 * Main VU function — executed concurrently by all VUs.
 * Every VU targets the EXACT same slot, triggering the double-booking lock.
 */
export default function (data) {
  const payload = {
    doctorId:        data.doctorId,
    appointmentDate: data.appointmentDate,
    startTime:       data.startTime,
    appointmentType: 'Consultation',
    notes:           'k6 double-booking load test',
  };

  if (data.locationId) {
    payload.locationId = data.locationId;
  }

  const res = http.post(
    `${BASE_URL}/api/appointments/book`,
    JSON.stringify(payload),
    {
      headers: {
        'Content-Type':  'application/json',
        'Authorization': `Bearer ${data.token}`,
      },
      timeout: '30s',
    }
  );

  // Core assertion: only 201 or 409 are valid under concurrent booking.
  check(res, {
    'status is 201 or 409 (never 5xx)': (r) =>
      r.status === 201 || r.status === 409,
    'no server error': (r) => r.status < 500,
  });

  // Increment per-status counters for threshold evaluation.
  if (res.status === 201) {
    booked201.add(1);
  } else if (res.status === 409) {
    conflict409.add(1);
  } else if (res.status >= 500) {
    serverErr5xx.add(1);
    console.error(`[5xx] vu=${__VU} iter=${__ITER} status=${res.status} body=${res.body}`);
  } else {
    unexpectedStatus.add(1);
    console.warn(`[unexpected] vu=${__VU} iter=${__ITER} status=${res.status} body=${res.body}`);
  }
}

/**
 * Runs once after all VUs finish. Prints a summary.
 */
export function teardown(data) {
  console.log('=== double-booking concurrency summary ===');
  console.log(`  slot : doctor=${data.doctorId} date=${data.appointmentDate} time=${data.startTime}`);
  console.log(`  vus  : ${VUS}`);
  console.log('  PASS : server_errors_5xx==0, appointments_booked_201<=1');
}

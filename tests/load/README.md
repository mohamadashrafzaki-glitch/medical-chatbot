# Load Test — Double-Booking Prevention

Verifies `POST /api/appointments/book` pessimistic lock holds under concurrency.
20 VUs fire simultaneously at the same doctor/date/time slot.
Exactly one 201 must win; all others must be 409. Zero 5xx tolerated.

## Install k6

```bash
# macOS
brew install k6

# Windows (winget)
winget install k6 --source winget

# Docker
docker pull grafana/k6
```

## Required env vars

| Variable              | Description                          |
|-----------------------|--------------------------------------|
| `TEST_PATIENT_EMAIL`  | Patient account email                |
| `TEST_PATIENT_PASSWORD` | Patient account password           |
| `TEST_DOCTOR_ID`      | UUID of a verified, active doctor    |

## Optional env vars

| Variable          | Default                  | Description              |
|-------------------|--------------------------|--------------------------|
| `BASE_URL`        | `https://api.medime.dev` | API base URL             |
| `TEST_LOCATION_ID`| _(none)_                 | Location UUID            |
| `TEST_DATE`       | `2030-06-15`             | Far-future slot date     |
| `TEST_TIME`       | `10:00`                  | Slot start time (HH:MM)  |
| `VUS`             | `20`                     | Concurrent virtual users |

## Run

```bash
# from repo root — uses npm script
npm run test:load

# or directly with env vars
k6 run tests/load/book-double-booking.js \
  --env TEST_PATIENT_EMAIL=patient@example.com \
  --env TEST_PATIENT_PASSWORD=secret \
  --env TEST_DOCTOR_ID=<uuid>
```

## Pass criteria (thresholds)

| Threshold                        | Meaning                                      |
|----------------------------------|----------------------------------------------|
| `server_errors_5xx == 0`         | No DB/app panics under lock contention       |
| `appointments_booked_201 <= 1`   | At most one request wins the slot            |
| `appointments_conflict_409 >= 19`| All losers get proper 409, not silent errors |
| `unexpected_status_codes == 0`   | No unexpected 4xx (401/403/422) slipping in  |
| `http_req_duration p(95) < 3000` | Lock acquisition stays within 3 s            |

k6 exits with code 99 if any threshold fails.

## How the lock works

The booking route uses a PostgreSQL pessimistic lock:

```sql
SELECT id FROM appointments
WHERE doctor_id = $1 AND appointment_date = $2 AND start_time = $3
AND status NOT IN ('cancelled','no_show')
FOR UPDATE
```

The first transaction to acquire the lock inserts and commits (201).
All concurrent transactions block, then find the row on retry and roll back (409).
A partial unique index (`idx_appointments_no_double_book`) provides a safety net
if the application lock is ever bypassed.

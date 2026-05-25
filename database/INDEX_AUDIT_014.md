# Migration 014 Performance Index Audit

Static analysis of migration 014 indexes against the 5 hottest query patterns
extracted from `backend/routes/`. EXPLAIN ANALYZE commands included for live
verification.

---

## Method

Since no live DB is available in this worktree, this audit:

1. Traces each hot query's WHERE / ORDER BY from source code.
2. Compares against indexes in `schema.sql`, `011_hot_path_indexes.sql`, and
   `014_backfill_performance_indexes.sql`.
3. Flags cases where a sort node would appear above the index scan.

Run the `EXPLAIN (ANALYZE, BUFFERS)` blocks below on the live DB to confirm.

---

## Hot Query 1 — Patient Appointment List

**Source**: `appointments.routes.js:103-122`

```sql
SELECT a.*, p.first_name, p.last_name, d.specialization
FROM appointments a
JOIN doctors d ON d.id = a.doctor_id
JOIN user_profiles p ON p.user_id = d.user_id
WHERE a.patient_id = $1
ORDER BY a.appointment_date DESC, a.start_time DESC
```

Frequency: every patient dashboard open.

**Relevant indexes**:
- `idx_appointments_patient (patient_id)` — schema.sql, single column
- `idx_appointments_patient_status (patient_id, status)` — mig 011 / 014

**Analysis**: Both indexes scan on `patient_id` but have no sort columns.
Postgres will use the index to locate rows then emit a Sort node
`(appointment_date DESC, start_time DESC)`. For patients with 20+ appointments
this sort is cheap, but the index does not eliminate it.

**Status**: ⚠️ SORT NODE — sort-covering index missing

**EXPLAIN to run**:
```sql
EXPLAIN (ANALYZE, BUFFERS)
SELECT a.id, a.appointment_date, a.start_time, a.status
FROM appointments a
WHERE a.patient_id = '<patient-uuid>'
ORDER BY a.appointment_date DESC, a.start_time DESC;
```
Expected plan without fix: `Index Scan → Sort`
Expected plan with fix: `Index Scan` (order already from index)

**Fix**: `idx_appointments_patient_date` in migration `018_sort_covering_indexes.sql`

---

## Hot Query 2 — Notifications List

**Source**: `notifications.routes.js:8-16`

```sql
SELECT * FROM notifications
WHERE user_id = $1
ORDER BY created_at DESC
LIMIT 50
```

Frequency: every page load across all roles.

**Relevant indexes**:
- `idx_notifications_user (user_id)` — schema.sql
- `idx_notifications_user_unread (user_id, is_read)` — mig 014

**Analysis**: `idx_notifications_user_unread` uses `(user_id, is_read)`. The list
query has no `is_read` filter, so Postgres uses the index on `user_id` alone, then
sorts on `created_at DESC`. With LIMIT 50 and a user with many notifications,
Postgres must load all rows for that user before it can emit the top 50.

**Status**: ⚠️ SORT NODE — `created_at` not in any composite index

**EXPLAIN to run**:
```sql
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, type, title, created_at, is_read
FROM notifications
WHERE user_id = '<user-uuid>'
ORDER BY created_at DESC
LIMIT 50;
```
Expected plan without fix: `Index Scan on idx_notifications_user → Sort → Limit`
Expected plan with fix: `Index Scan on idx_notifications_user_created (Limit applied inline)`

**Fix**: `idx_notifications_user_created` in migration `018_sort_covering_indexes.sql`

---

## Hot Query 3 — Notifications Unread Count

**Source**: `notifications.routes.js:19-27`

```sql
SELECT COUNT(*) FROM notifications
WHERE user_id = $1 AND is_read = false
```

Frequency: polled on every dashboard badge refresh.

**Relevant indexes**:
- `idx_notifications_user_unread (user_id, is_read)` — mig 014

**Analysis**: Index exactly matches `WHERE user_id = $1 AND is_read = false`.
Postgres can use an Index Only Scan with no sort overhead.

**Status**: ✅ INDEX MATCH — no action needed

**EXPLAIN to run**:
```sql
EXPLAIN (ANALYZE, BUFFERS)
SELECT COUNT(*) FROM notifications
WHERE user_id = '<user-uuid>' AND is_read = false;
```
Expected plan: `Aggregate → Index Only Scan on idx_notifications_user_unread`

---

## Hot Query 4 — Chat Sessions List

**Source**: `chat.routes.js:96-103`

```sql
SELECT * FROM chat_sessions
WHERE patient_id = $1
ORDER BY updated_at DESC
```

Frequency: every DoctorBot tab open.

**Relevant indexes**:
- `idx_chat_sessions_patient (patient_id)` — mig 014

**Analysis**: Index covers the WHERE predicate but `updated_at` is not in the
index. Postgres uses index scan on `patient_id`, loads all sessions, then sorts
on `updated_at DESC`. Patients accumulate sessions over time; sort cost grows.

**Status**: ⚠️ SORT NODE — `updated_at` not in index

**EXPLAIN to run**:
```sql
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, title, updated_at
FROM chat_sessions
WHERE patient_id = '<patient-uuid>'
ORDER BY updated_at DESC;
```
Expected plan without fix: `Index Scan on idx_chat_sessions_patient → Sort`
Expected plan with fix: `Index Scan on idx_chat_sessions_patient_updated`

**Fix**: `idx_chat_sessions_patient_updated` in migration `018_sort_covering_indexes.sql`

---

## Hot Query 5 — Medical History Timeline

**Source**: `medical-history.routes.js:11-31`

```sql
SELECT id, event_type, event_date, doctor_name, diagnosis, notes, document_url, created_at
FROM medical_histories
WHERE patient_id = $1
ORDER BY event_date DESC, created_at DESC
LIMIT 100
```

Frequency: every patient medical history page open.

**Relevant indexes**:
- `idx_medical_histories_patient (patient_id, event_date DESC)` — mig 011

**Analysis**: Index covers `patient_id` and primary sort `event_date DESC`.
Postgres can walk the index in reverse order. The secondary sort `created_at DESC`
is only needed to break ties when two events share the same `event_date` (rare;
most events are one-per-day per patient). Sort overhead is negligible in practice.

**Status**: ✅ EFFECTIVELY COVERED — secondary sort tiebreaker only; no action needed

**EXPLAIN to run**:
```sql
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, event_type, event_date, created_at
FROM medical_histories
WHERE patient_id = '<patient-uuid>'
ORDER BY event_date DESC, created_at DESC
LIMIT 100;
```
Expected plan: `Limit → Index Scan Backward on idx_medical_histories_patient`
(sort node may appear for created_at tiebreaker but actual sort rows ≈ 0)

---

## Bonus — Double-Booking Pessimistic Lock

**Source**: `appointments.routes.js:43-49`

```sql
SELECT id FROM appointments
WHERE doctor_id = $1
  AND appointment_date = $2
  AND start_time = $3
  AND status NOT IN ('cancelled', 'no_show')
FOR UPDATE
```

**Relevant indexes**:
- Partial unique index `idx_appointments_no_double_book`
  `ON appointments (doctor_id, appointment_date, start_time) WHERE status NOT IN ('cancelled','no_show')`

**Analysis**: Partial index exactly matches all WHERE predicates.
FOR UPDATE requires row-level lock; index enables point lookup before lock.

**Status**: ✅ INDEX MATCH — perfect

---

## Refill Orders — Pharmacy Dashboard

**Source**: `refills.routes.js:55-57`

```sql
SELECT ro.*, pp.first_name, pp.last_name
FROM refill_orders ro
JOIN user_profiles pp ON pp.user_id = ro.patient_id
WHERE ro.pharmacy_id = $1
ORDER BY ro.created_at DESC
```

**Relevant indexes**:
- `idx_refill_orders_pharmacy (pharmacy_id)` — mig 014

**Analysis**: Index covers `pharmacy_id` WHERE predicate. ORDER BY `created_at DESC`
is not in index. Pharmacies with many orders incur a sort.

**Status**: ⚠️ SORT NODE — `created_at` not in index

**EXPLAIN to run**:
```sql
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, order_number, status, created_at
FROM refill_orders
WHERE pharmacy_id = '<pharmacy-uuid>'
ORDER BY created_at DESC;
```
Expected plan without fix: `Index Scan on idx_refill_orders_pharmacy → Sort`
Expected plan with fix: `Index Scan on idx_refill_orders_pharmacy_created`

**Fix**: `idx_refill_orders_pharmacy_created` in migration `018_sort_covering_indexes.sql`

---

## Summary

| Query | Table | Index Status | Gap |
|---|---|---|---|
| Patient appointment list | appointments | ⚠️ Sort node | Add (patient_id, appointment_date DESC, start_time DESC) |
| Notifications list | notifications | ⚠️ Sort node | Add (user_id, created_at DESC) |
| Notifications unread count | notifications | ✅ Perfect match | None |
| Chat sessions list | chat_sessions | ⚠️ Sort node | Add (patient_id, updated_at DESC) |
| Medical history timeline | medical_histories | ✅ Covered (mig 011) | None |
| Refill orders pharmacy | refill_orders | ⚠️ Sort node | Add (pharmacy_id, created_at DESC) |
| Double-booking lock | appointments | ✅ Perfect match | None |

Migration `018_sort_covering_indexes.sql` addresses the 4 gaps above.

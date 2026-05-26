# MediMe Data Retention Policy

**Effective date:** 2026-05-26  
**Owner:** Legal / DPO  
**Authoritative source for end-users:** [`website/privacy.html §8 Data Retention`](../website/privacy.html)

---

## Summary table

| Data category | Retention period | Enforcement mechanism | Source of truth |
|---|---|---|---|
| Health records | 10 years from creation | Manual / legal obligation | `privacy.html §8` |
| Audit logs (live) | **730 days (2 years rolling)** | `auditRetention.js` worker + `purge_old_audit_logs()` | `privacy.html §8` |
| Audit logs (archive) | Additional 30-day grace window | `audit_logs_archive` table — truncated per legal review | `020_audit_logs_retention.sql` |
| GDPR erasure queue | 30 days from deletion request | `gdprPurge.js` worker (`RETENTION_DAYS = 30`) | `gdpr.routes.js` docs |
| Cookie consents | No explicit expiry set | `cookie_consents` table | `017_cookie_consents.sql` |

---

## Audit log retention — detailed

### Policy statement

`privacy.html §8` states:

> **Audit logs: 2 years rolling**

This corresponds to **730 days** from the `created_at` timestamp on each row.

### Enforcement — two complementary mechanisms

Both mechanisms enforce the same 730-day / 2-year threshold:

#### 1. Application-layer worker (`backend/workers/auditRetention.js`)

```js
// Line 25 — runs every 24 h via setInterval
DELETE FROM audit_logs WHERE created_at < NOW() - INTERVAL '2 years'
```

- **Runs:** every 24 hours at process startup (Node.js `setInterval`)
- **Action:** hard-deletes rows older than 2 years directly from `audit_logs`
- **Metrics:** exposed via `getMetrics()` — `deletedCount`, `lastRunAt`, `lastError`

#### 2. Database-layer function (`database/migrations/020_audit_logs_retention.sql`)

```sql
-- Function signature
CREATE OR REPLACE FUNCTION purge_old_audit_logs(
  retention_days INTEGER DEFAULT 730   -- ← matches "2 years" in privacy.html
) RETURNS INTEGER
```

- **Default:** `730` days (= 2 years) — exact match with policy
- **Action:** moves rows to `audit_logs_archive` (atomic `DELETE … RETURNING` + `INSERT`) before hard removal
- **Schedule:** intended for monthly pg_cron (`0 3 1 * *`); see migration comment

> **Important distinction:** The application worker (`auditRetention.js`) performs a **direct hard-delete** from `audit_logs`. The DB function (`purge_old_audit_logs()`) performs a **soft-move** to `audit_logs_archive` first, providing a 30-day grace window for legal review before the archive itself is truncated. If the DB function is the primary enforcement path, the worker should be updated to call `SELECT purge_old_audit_logs()` instead; if the worker is primary, the DB function is available as an on-demand/manual fallback. Both enforce the same 730-day retention cutoff.

### Consistency verification checklist

Before each release, confirm all three stay aligned:

- [ ] `privacy.html §8` — still reads "2 years rolling"
- [ ] `purge_old_audit_logs()` default — still `retention_days INTEGER DEFAULT 730`
- [ ] `auditRetention.js` interval — still `INTERVAL '2 years'`

---

## GDPR erasure retention window

`DELETE /api/gdpr/delete` schedules a wipe 30 days in the future (`scheduled_wipe_at = NOW() + INTERVAL '30 days'`). The `gdprPurge.js` worker (`RETENTION_DAYS = 30`) runs every 24 h and executes the erasure on or after that date.

The 30-day window satisfies GDPR Art. 17 ("right to erasure") while allowing time to:
- Reverse accidental deletion requests
- Complete any in-flight legal hold review

Audit log rows linked to a purged user are **not deleted** by the GDPR purge — they are anonymized in-place (FK preserved, PII fields overwritten with `[PURGED]`). This preserves the audit trail for HIPAA compliance while removing personal identifiers.

---

## References

| File | Role |
|---|---|
| `website/privacy.html §8` | End-user-facing policy statement |
| `backend/workers/auditRetention.js` | Application-layer enforcement (hard-delete every 24 h) |
| `backend/workers/gdprPurge.js` | GDPR erasure worker (30-day window) |
| `database/migrations/020_audit_logs_retention.sql` | DB-layer function + archive table |
| `backend/__tests__/migrations/020_audit_logs_retention.test.js` | Regression tests for migration (11 assertions) |

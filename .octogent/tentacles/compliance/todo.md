# Compliance — Open Items

## GDPR Pipeline Integrity
- [x] Verify `gdprPurge.js` 30-day wipe window matches `DELETE /api/gdpr/delete` route documentation — check `scheduled_wipe_at` calculation matches the documented window (also gates the backend-api atomic commit)
- [x] Confirm `024_gdpr_erasure_scheduled_wipe.sql` (renamed from 021) is deployed — add to `backend-deploy.yml` migration block

## Documentation Consistency
- [x] Audit log retention: `privacy.html` states "2-year retention" — verify `purge_old_audit_logs()` default (730 days) matches; document the exact policy in a `docs/data-retention-policy.md`
- [x] `subprocessors.html` table — verify all current sub-processors listed; Resend (email) is missing from the list

## Testing
- [x] Add Jest test for `gdprPurge.js` worker: mock `pool.query`, verify wipe query runs, `wiped_at` is set, error path does not crash worker
- [x] Add Jest test for `auditRetention.js` worker: verify it calls `purge_old_audit_logs()`, handles DB error gracefully

## Optional (legal decision required)
- [x] `cookie-banner.js` has no server-side endpoint — if per-user consent audit trail is required by legal, add `POST /api/gdpr/cookie-consent` storing `{ user_id, categories_accepted, timestamp, ip }` to `cookie_consents` table

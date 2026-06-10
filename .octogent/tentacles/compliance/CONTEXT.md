# Compliance

GDPR + HIPAA lifecycle: consent, erasure, retention, audit, and legal web pages.

## Scope

### Backend
- `backend/routes/gdpr.routes.js` â€” GDPR request/consent/erasure API (`POST /api/gdpr/request`, `POST /api/gdpr/consent`, `DELETE /api/gdpr/delete`)
- `backend/workers/gdprPurge.js` â€” scheduled worker: reads `gdpr_erasure_requests WHERE scheduled_wipe_at <= NOW() AND wiped_at IS NULL`, wipes user data, marks `wiped_at` (**authoritative owner** â€” backend-api tentacle cross-references but does not own)
- `backend/workers/auditRetention.js` â€” scheduled worker: calls `purge_old_audit_logs()` DB function; enforces 730-day (2-year) audit log retention floor (**authoritative owner** â€” backend-api tentacle cross-references but does not own)

### Database
- `database/migrations/017_cookie_consents.sql` â€” `cookie_consents` table: `user_id UUID FK NULLABLE`, `session_id TEXT`, `categories_accepted TEXT[]`, `consented_at TIMESTAMPTZ`, `ip_address TEXT`, `user_agent TEXT`, `policy_version TEXT`, `withdrawn_at TIMESTAMPTZ`
- `database/migrations/019_gdpr_erasure_requests.sql` â€” `gdpr_erasure_requests` table: `user_id`, `requested_at`, `scheduled_wipe_at`, `wiped_at`; partial index on `scheduled_wipe_at WHERE wiped_at IS NULL`
- `database/migrations/020_audit_logs_retention.sql` â€” archive table + `purge_old_audit_logs()` function + `idx_audit_logs_created_at`; 11 tests in `backend/__tests__/migrations/020_audit_logs_retention.test.js`
- `database/migrations/024_gdpr_erasure_scheduled_wipe.sql` â€” adds `scheduled_wipe_at` column + backfill + partial index on `data_deletion_requests`; auto-applied by `deploy.sh` glob (tracked in `schema_migrations`)

### Web (legal pages)
- `website/privacy.html` â€” privacy policy with `security@medime.dev` breach contact + explicit 72-hour GDPR notification window
- `website/terms.html` â€” terms of service
- `website/hipaa.html` â€” HIPAA BAA request page (`mailto:legal@medime.dev?subject=BAA+Request`)
- `website/dpa.html` â€” Data Processing Agreement (GDPR Art. 28); linked from privacy.html and footer
- `website/subprocessors.html` â€” sub-processor list: Cloudflare R2, Google FCM, MediMe Core AI, **Resend** (transactional email â€” added 2026-05-26)
- `website/js/cookie-banner.js` â€” IIFE; accept/reject consent; writes `localStorage['medime-cookie-consent']`; themed via CSS vars
- `docs/data-retention-policy.md` â€” authoritative data retention policy document (audit logs 730d, patient data, GDPR erasure window)
- `docs/column-decommission-policy.md` â€” policy for safely removing encrypted columns (additive-only schema rule exceptions, data migration steps)

## Key Decisions
- **30-day erasure window VERIFIED**: `DELETE /api/gdpr/delete` inserts `scheduled_wipe_at = NOW() + INTERVAL '30 days'`. `gdprPurge.js` worker scans `WHERE scheduled_wipe_at <= NOW()`. Both sides confirmed in sync. NULL `scheduled_wipe_at` rows are safely excluded (no `IS NOT NULL` bypass).
- **Audit retention = 730 days VERIFIED**: `purge_old_audit_logs()` DEFAULT 730, `auditRetention.js` INTERVAL '2 years', `privacy.html` "2 years rolling" â€” all three agree. Behavioral note: worker hard-deletes; DB function archives first with 30-day grace.
- **Cookie consent is anonymous-capable**: `user_id` is nullable so pre-auth consent can be recorded by `session_id` alone.
- **Cookie banner now has server endpoint**: `POST /api/gdpr/cookie-consent` stores `{ user_id, categories_accepted, ip_address, user_agent }` to `cookie_consents` table (migration 017). Replaces localStorage-only approach.
- **Legal pages are static HTML**: Owned by `website/`; deployed via rsync with the rest of `website/`.

## Conventions
- All GDPR routes go through `authenticate` + `authorize` â€” users can only act on their own data.
- Workers run on process startup timers (not cron); they share the same Node.js process as the backend.
- `gdpr_erasure_requests.wiped_at IS NULL` is the live queue; worker sets `wiped_at = NOW()` on success.

<!-- octogent:suggested-skills:start -->
## Suggested Skills

You can use these skills if you need to.

- `ecc:security-review`
- `ecc:hipaa-compliance`
- `ecc:healthcare-phi-compliance`
- `ecc:backend-patterns`
<!-- octogent:suggested-skills:end -->

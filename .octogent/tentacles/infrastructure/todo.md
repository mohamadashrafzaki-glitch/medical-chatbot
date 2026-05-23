# Infrastructure — Open Items

## Staging
- [x] `nginx-staging.conf` exists at repo root but is not wired into `docker-compose.yml` — create a `staging` compose profile that uses it; needed before any staging-vs-prod parity testing

## Nginx / CSP
- [x] CSP edits must be manually duplicated across `nginx-admin.conf` and `nginx-provider-dash.conf` — refactor to use nginx `include nginx-snippets/csp-admin.conf;` in-place; eliminates drift without restructuring
- [x] Tailwind CDN in `script-src` — document the accepted risk; add comment in both nginx configs; evaluate moving to a pinned Tailwind build to eliminate the CDN dependency

## CI/CD
- [x] GitHub Actions billing inactive — `.github/workflows/` files exist but do not run; either activate billing + GH secrets, or annotate each workflow with a `# INACTIVE — deploy via direct SSH` header to prevent confusion when engineers look at them
- [x] Each new migration must be manually added to `backend-deploy.yml:113-117` — this is error-prone; replace with a glob-based loop over `database/migrations/*.sql` in deploy order

## Observability
- [x] Uptime Kuma monitors (`monitoring/setup-monitors.sh`) — verify all 5 monitors are still active at `https://monitor.medime.dev`; add alert for db container health (currently only backend, file-service, and 3 domains are monitored)
- [x] Backup restore verification (`backup/test_backup.sh`) — document when this was last run; add monthly cron or note to ops runbook

## Resilience
- [x] Full-stack restart on every deploy causes ~30s downtime — evaluate `docker compose up -d --no-deps backend` (backend-only restart) for deploys that only change backend code, to reduce downtime window
- [x] Health gate loop (12 × 5s) — verify `curl` exit code propagates as deploy failure; a non-zero exit from the health loop should block the deploy script from reporting success

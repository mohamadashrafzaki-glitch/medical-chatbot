# Todo

- [x] Cut deploy downtime: switch from `docker compose down/up` to rolling `restart` of `backend` + targeted nginx reload; investigate why DNS broke originally
- [x] Add `pg_dump` cron + rotate backups to off-droplet R2 bucket — currently only `pgdata` named volume
- [x] Consolidate the 4 nginx configs: extract shared `add_header` + CSP into an include file so Tailwind CSP fix can't drift again
- [x] Move hardcoded server IP `167.99.247.130` in `backend-deploy.yml` to a GitHub Actions variable so droplet migration is one PR
- [x] Add staging environment (`staging.medime.dev`) — `Caddyfile` + compose profile + workflow branch
- [x] Wire monitoring: Loki + Grafana (or Uptime Kuma minimum) so 502/504 pages someone before users do
- [x] Replace `appleboy/ssh-action` SSH-script-in-yaml with versioned `scripts/deploy.sh` checked in, invoked via `ssh ... 'bash -s' < scripts/deploy.sh`
- [x] Document the absent `dangerously-skip-permissions` flag and `ECC_GATEGUARD` pre-edit gate in CONTRIBUTING — contributors hit them blind

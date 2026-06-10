# Infrastructure

Docker Compose stack on DigitalOcean droplet 167.99.247.130, fronted by Caddy â†’ nginx subdomains.

## Scope
- `docker-compose.yml` â€” 5+ services: `db` (postgres:16-alpine), `backend` (Node), `file-service` (Python), 3 nginx containers (`website-provider`, `website-admin`, `website-provider-dash`), `caddy` (production profile)
- `backup/` â€” `backup.sh` (pg_dump + R2 upload), `crontab` (schedule), `Dockerfile` (backup container), `test_backup.sh` (restore verification). Backup runs as a compose sidecar.
- `monitoring/setup-monitors.sh` â€” provisions Uptime Kuma monitors for backend, file-service, and all three public domains. Dashboard at `https://monitor.medime.dev`.
- `nginx-snippets/` â€” `csp-admin.conf`, `csp-common.conf`, `csp-portal.conf`, `security-headers.conf`. Reference snippets for nginx CSP and security header rules; applied in the main nginx configs.
- `nginx-staging.conf` â€” staging vhost config at repo root; wired into `website-staging` compose service (port 3005, staging profile).
- `Caddyfile` â€” three vhosts: `medime.dev`/`www` â†’ website-provider; `admin.medime.dev` â†’ website-admin; `provider.medime.dev` â†’ website-provider-dash
- `nginx.conf`, `nginx-admin.conf`, `nginx-provider.conf`, `nginx-provider-dash.conf` â€” internal port 80 servers (Caddy terminates TLS)
- `.github/workflows/` â€” `backend-deploy.yml` (main path), `staging-deploy.yml` (staging env), `android-build.yml`, `ios-build.yml`, `playwright.yml`
- `deploy_live.sh` â€” manual deploy helper (rsync + ssh)
- `scripts/deploy.sh` â€” SSH-side deploy entrypoint: migrations + `docker compose up`. Owned here, not by tooling tentacle.
- `MediMe ssh key` / `MediMe ssh key.pub` â€” local dev keys. Production deploy uses `SSH_PRIVATE_KEY` GitHub secret only

## Key Decisions
- **TLS only at Caddy edge**: Internal nginx servers listen on port 80. `server_name` must match the public domain Caddy proxies for. Changing one without the other breaks routing.
- **Dual-config nginx pattern**: admin and provider portals are separate nginx containers with separate configs. CSP edits, `add_header`s, security rules must be duplicated. KB refs: `csp-and-nginx-architecture`, `medime-nginx-dual-config`.
- **CSP allowlist for Tailwind CDN**: `script-src` must include `https://cdn.tailwindcss.com` or dashboard icons explode. Fix needed in both `nginx-admin.conf` and `nginx-provider-dash.conf`.
- **Deploy paths trigger** (`backend-deploy.yml:on.push.paths`): `backend/**`, `database/migrations/**`, `file-service/**`, `website/**`, `docker-compose.yml`, nginx configs, `Caddyfile`, `.github/workflows/**`.
- **Migration step runs inside SSH**: `docker cp` migration â†’ `psql -f /tmp/...` inside db container (not via volume mount). Each migration explicitly listed in `backend-deploy.yml:113-117`.
- **Full-stack restart on every deploy**: `docker compose down --timeout 30 --remove-orphans && docker compose up -d` â€” fixes broken inter-container DNS after backend rebuild. Tradeoff: ~30s downtime.
- **Health gate**: 12 Ã— 5s loop hitting `http://localhost:3000/api/health` post-deploy.
- **Per-target rsync excludes**: `backend-deploy.yml` rsyncs `website/` to three remote roots with mutually exclusive `--exclude` lists.
- **No CDN**: nginx serves static assets directly; no cache-bust by default.

## Conventions
- Server IP `167.99.247.130` hardcoded in `backend-deploy.yml`. Migration needs workflow + Caddy + nginx + DNS update.
- **GitHub Actions billing inactive**: `.github/workflows/` files exist but are not the active deploy path. All deployments go direct via SSH (`~/.ssh/medime_deploy`) using the sequence in CLAUDE.md. Do not assume GH Actions are running.
- Compose service names == DNS names inside the network: `db`, `backend`, `file-service`, `website-provider`, `website-admin`, `website-provider-dash`, `caddy`.
- Resend HTTP API used for email (DigitalOcean blocks outbound SMTP) â€” keep `RESEND_API_KEY` set; never re-enable nodemailer SMTP path.
- Caddy reads `Caddyfile` from `/opt/medime/Caddyfile`; auto-cert via Let's Encrypt on first start.
- Postgres data persists in `pgdata` named volume â€” never `docker volume rm pgdata` without explicit backup.
- All env vars injected via `${VAR}` in compose; required ones documented in `.env.example`.

<!-- octogent:suggested-skills:start -->
## Suggested Skills

You can use these skills if you need to.

- `ecc:docker-patterns`
- `ecc:deployment-patterns`
- `ecc:github-ops`
- `ecc:security-review`
- `ecc:terminal-ops`
- `deploying-over-ssh`
- `applying-sql-migrations`
<!-- octogent:suggested-skills:end -->

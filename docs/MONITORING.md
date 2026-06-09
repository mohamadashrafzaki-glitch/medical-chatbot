# MediMe Monitoring

Uptime Kuma monitors all public endpoints and internal health probes.
Email alerts fire within 2 minutes of a 502/504 or service outage.

## Dashboard

`https://monitor.medime.dev` — Uptime Kuma UI (requires admin password)

## What is monitored

| Monitor | URL | Interval |
|---|---|---|
| Backend API | `http://backend:3000/api/health` (internal) | 60 s |
| File Service | `http://file-service:8000/health` (internal) | 120 s |
| DoctorBot (AI) | `http://backend:3000/api/chat/ai-health` (internal) — LLM router buckets | 120 s |
| Triage Engine | `http://triage-engine:8000/health` (internal) — LangGraph DoctorBot brain | 120 s |
| medime.dev | `https://medime.dev` (via Caddy) | 60 s |
| admin.medime.dev | `https://admin.medime.dev` (via Caddy) | 60 s |
| provider.medime.dev | `https://provider.medime.dev` (via Caddy) | 60 s |
| monitor.medime.dev | `https://monitor.medime.dev` (via Caddy) | 120 s |
| DB Container | TCP `db:5432` (internal) | 60 s |

Internal + edge monitors together distinguish "Caddy 502" from "backend down".
**DoctorBot (AI)** probes the LLM router fallback; **Triage Engine** probes the
actual LangGraph triage brain DoctorBot routes to — watch both.

## First-time setup

1. Add to `.env` on the production server:
   ```
   UPTIME_KUMA_ADMIN_PASSWORD=<strong-password>
   ALERT_EMAIL=you@medime.dev          # where alerts go
   ```

2. Start the stack (includes Uptime Kuma):
   ```bash
   docker compose up -d
   ```

3. Seed monitors (runs automatically on every deploy; safe to run manually):
   ```bash
   source /opt/medime/.env
   UPTIME_KUMA_URL=http://localhost:3004 bash /opt/medime/monitoring/setup-monitors.sh
   ```

4. Open `https://monitor.medime.dev` and log in with your admin password.

## Alerting

Email alerts are sent via Resend SMTP (`smtp.resend.com:587`) using
`RESEND_API_KEY` from `.env`. The recipient is `ALERT_EMAIL` (falls back
to `ADMIN_EMAIL` if not set).

To add more notification channels (Slack, Telegram, etc.) use the
Uptime Kuma web UI — Settings → Notifications.

## Ports

| Service | Internal | Host |
|---|---|---|
| Uptime Kuma | `:3001` | `3004` |

Port 3004 is used by the seed script on the server. It is NOT exposed
publicly — Caddy proxies `monitor.medime.dev → uptime-kuma:3001`.

## Data persistence

Monitor history stored in Docker volume `uptime_kuma_data`.
Never run `docker volume rm uptime_kuma_data` without exporting data first.

## Validation test

```bash
bash tests/monitoring/validate-config.sh
```

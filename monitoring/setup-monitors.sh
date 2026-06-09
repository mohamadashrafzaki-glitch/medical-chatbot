#!/usr/bin/env bash
# Seeds Uptime Kuma with MediMe monitors and email alerting.
# Idempotent — safe to run on every deploy.
# 502/504 and other non-2xx responses trigger email to ALERT_EMAIL.
#
# Required env vars:
#   UPTIME_KUMA_ADMIN_PASSWORD
#   RESEND_API_KEY (or SMTP_PASS)
#
# Optional:
#   UPTIME_KUMA_URL          default: http://localhost:3004
#   UPTIME_KUMA_ADMIN_USER   default: admin
#   SMTP_HOST                default: smtp.resend.com
#   SMTP_PORT                default: 587
#   SMTP_USER                default: resend
#   SMTP_FROM                default: alerts@medime.dev
#   ALERT_EMAIL              default: value of ADMIN_EMAIL

set -euo pipefail

UK_BASE="${UPTIME_KUMA_URL:-http://localhost:3004}"
UK_USER="${UPTIME_KUMA_ADMIN_USER:-admin}"

# Skip gracefully when no password is configured — monitoring is optional and
# must not break the deploy. Set UPTIME_KUMA_ADMIN_PASSWORD to enable seeding.
if [ -z "${UPTIME_KUMA_ADMIN_PASSWORD:-}" ]; then
  echo "[monitor] SKIP: UPTIME_KUMA_ADMIN_PASSWORD not set — monitor seeding disabled."
  exit 0
fi
UK_PASS="$UPTIME_KUMA_ADMIN_PASSWORD"

ALERT_TO="${ALERT_EMAIL:-${ADMIN_EMAIL:-mohamed.ahmedmoussa@medime.dev}}"
SMTP_PASSWORD="${RESEND_API_KEY:-${SMTP_PASS:-}}"

# ── helpers ──────────────────────────────────────────────────────────────────

wait_ready() {
  echo "[monitor] Waiting for Uptime Kuma at $UK_BASE..."
  for i in $(seq 1 30); do
    if curl -sf --max-time 5 "$UK_BASE" >/dev/null 2>&1; then
      echo "[monitor] Uptime Kuma ready."
      return 0
    fi
    sleep 3
  done
  echo "[monitor] ERROR: Uptime Kuma not reachable after 90s" >&2
  exit 1
}

uk_post() {
  local path="$1"; shift
  curl -sf -X POST "$UK_BASE/api$path" \
    -H 'Content-Type: application/json' \
    "$@"
}

uk_auth_post() {
  local path="$1"; shift
  curl -sf -X POST "$UK_BASE/api$path" \
    -H 'Content-Type: application/json' \
    -H "Authorization: Bearer $TOKEN" \
    "$@"
}

# ── first-time setup ─────────────────────────────────────────────────────────

wait_ready

# Preflight: this seeder talks to a REST API. Stock Uptime Kuma is Socket.IO
# only and returns 404 for /api/login — in that case skip cleanly (exit 0) so
# the deploy is not flagged as failed. Configure monitors at the dashboard.
LOGIN_CODE=$(curl -s -o /dev/null -w '%{http_code}' --max-time 5 \
  -X POST "$UK_BASE/api/login" -H 'Content-Type: application/json' -d '{}' || echo 000)
if [ "$LOGIN_CODE" = "404" ]; then
  echo "[monitor] SKIP: Uptime Kuma REST API unavailable (Socket.IO build) — configure monitors at https://monitor.medime.dev"
  exit 0
fi

echo "[monitor] Creating admin user (no-op if already exists)..."
uk_post /setup \
  -d "{\"username\":\"$UK_USER\",\"password\":\"$UK_PASS\"}" \
  >/dev/null 2>&1 || true

echo "[monitor] Authenticating..."
LOGIN_RESP=$(uk_post /login \
  -d "{\"username\":\"$UK_USER\",\"password\":\"$UK_PASS\",\"token\":\"\"}")

TOKEN=$(printf '%s' "$LOGIN_RESP" \
  | python3 -c "import sys,json; print(json.load(sys.stdin).get('token',''))")

if [ -z "$TOKEN" ]; then
  echo "[monitor] ERROR: login failed — verify UPTIME_KUMA_ADMIN_PASSWORD" >&2
  exit 1
fi
echo "[monitor] Authenticated."

# ── notification ─────────────────────────────────────────────────────────────

echo "[monitor] Creating SMTP notification (Resend-compatible)..."
NOTIF_RESP=$(uk_auth_post /notification \
  -d "{
    \"name\": \"MediMe Email Alerts\",
    \"type\": \"smtp\",
    \"isDefault\": true,
    \"applyExisting\": true,
    \"smtpHost\": \"${SMTP_HOST:-smtp.resend.com}\",
    \"smtpPort\": ${SMTP_PORT:-587},
    \"smtpSecure\": false,
    \"smtpUsername\": \"${SMTP_USER:-resend}\",
    \"smtpPassword\": \"$SMTP_PASSWORD\",
    \"smtpFrom\": \"${SMTP_FROM:-alerts@medime.dev}\",
    \"smtpTo\": \"$ALERT_TO\"
  }" 2>/dev/null || echo '{}')

NOTIF_ID=$(printf '%s' "$NOTIF_RESP" \
  | python3 -c "import sys,json; print(json.load(sys.stdin).get('id',''))" 2>/dev/null || echo "")

if [ -n "$NOTIF_ID" ]; then
  echo "[monitor] Notification created (id=$NOTIF_ID, to=$ALERT_TO)."
else
  echo "[monitor] WARN: Could not create notification — email alerts may not work."
fi

# ── monitors ─────────────────────────────────────────────────────────────────

create_monitor() {
  local name="$1" url="$2" interval="${3:-60}"
  local notif_list="{}"
  [ -n "$NOTIF_ID" ] && notif_list="{\"$NOTIF_ID\":true}"

  uk_auth_post /monitor -d "{
    \"type\": \"http\",
    \"name\": \"$name\",
    \"url\": \"$url\",
    \"method\": \"GET\",
    \"interval\": $interval,
    \"retryInterval\": 30,
    \"maxretries\": 2,
    \"timeout\": 30,
    \"accepted_statecodes\": [\"200-299\"],
    \"notificationIDList\": $notif_list
  }" >/dev/null 2>&1 \
    && echo "[monitor] Created: $name" \
    || echo "[monitor] WARN: $name may already exist — skipping."
}

# Internal health probes — detect service failures before they reach Caddy
create_monitor "Backend API"     "http://backend:3000/api/health"   60
create_monitor "File Service"    "http://file-service:8000/health"  120

# Edge probes via public URLs — catches Caddy 502/504 and DNS issues
create_monitor "medime.dev"          "https://medime.dev"              60
create_monitor "admin.medime.dev"    "https://admin.medime.dev"        60
create_monitor "provider.medime.dev" "https://provider.medime.dev"     60
create_monitor "monitor.medime.dev"  "https://monitor.medime.dev"     120

echo "[monitor] Done. All monitors seeded."

# DB container health — TCP check on internal port 5432
# Requires Uptime Kuma to be on the same Docker network as the db container
uk_auth_post /monitor -d "{
  \"type\": \"port\",
  \"name\": \"DB Container (port 5432)\",
  \"hostname\": \"db\",
  \"port\": 5432,
  \"interval\": 60,
  \"retryInterval\": 30,
  \"maxretries\": 2,
  \"notificationIDList\": $([ -n \"$NOTIF_ID\" ] && echo \"{\\\"$NOTIF_ID\\\":true}\" || echo \"{}\")
}" >/dev/null 2>&1 \
  && echo "[monitor] Created: DB Container (port 5432)" \
  || echo "[monitor] WARN: DB monitor may already exist — skipping."

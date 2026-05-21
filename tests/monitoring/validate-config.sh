#!/usr/bin/env bash
# Validates monitoring configuration without requiring Docker or network access.
# Exit 0 = all checks pass. Exit 1 = one or more failures.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
PASS=0
FAIL=0

ok()   { echo "  PASS: $1"; PASS=$((PASS+1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL+1)); }

echo "=== MediMe monitoring config validation ==="

# ── docker-compose.yml ───────────────────────────────────────────────────────
echo ""
echo "docker-compose.yml:"

DC="$REPO_ROOT/docker-compose.yml"

grep -q 'uptime-kuma' "$DC" \
  && ok "uptime-kuma service present" \
  || fail "uptime-kuma service missing"

grep -q 'louislam/uptime-kuma:1' "$DC" \
  && ok "uptime-kuma image pinned to v1" \
  || fail "uptime-kuma image not found"

grep -q '3004:3001' "$DC" \
  && ok "uptime-kuma port 3004->3001 mapped" \
  || fail "uptime-kuma port mapping missing"

grep -q 'uptime_kuma_data' "$DC" \
  && ok "uptime_kuma_data volume declared" \
  || fail "uptime_kuma_data volume missing"

# ── Caddyfile ────────────────────────────────────────────────────────────────
echo ""
echo "Caddyfile:"

CF="$REPO_ROOT/Caddyfile"

grep -q 'monitor.medime.dev' "$CF" \
  && ok "monitor.medime.dev vhost present" \
  || fail "monitor.medime.dev vhost missing"

grep -q 'uptime-kuma:3001' "$CF" \
  && ok "Caddy proxies to uptime-kuma:3001" \
  || fail "Caddy proxy target missing"

# ── .env.example ─────────────────────────────────────────────────────────────
echo ""
echo ".env.example:"

ENV="$REPO_ROOT/.env.example"

grep -q 'UPTIME_KUMA_ADMIN_PASSWORD' "$ENV" \
  && ok "UPTIME_KUMA_ADMIN_PASSWORD documented" \
  || fail "UPTIME_KUMA_ADMIN_PASSWORD missing from .env.example"

grep -q 'ALERT_EMAIL' "$ENV" \
  && ok "ALERT_EMAIL documented" \
  || fail "ALERT_EMAIL missing from .env.example"

# ── setup-monitors.sh ────────────────────────────────────────────────────────
echo ""
echo "monitoring/setup-monitors.sh:"

SCRIPT="$REPO_ROOT/monitoring/setup-monitors.sh"

[ -f "$SCRIPT" ] \
  && ok "setup-monitors.sh exists" \
  || fail "setup-monitors.sh missing"

bash -n "$SCRIPT" 2>/dev/null \
  && ok "setup-monitors.sh passes bash syntax check" \
  || fail "setup-monitors.sh has syntax errors"

grep -q 'backend:3000/api/health' "$SCRIPT" \
  && ok "backend health probe present" \
  || fail "backend health probe missing"

grep -q 'file-service:8000/health' "$SCRIPT" \
  && ok "file-service health probe present" \
  || fail "file-service health probe missing"

grep -q 'https://medime.dev' "$SCRIPT" \
  && ok "medime.dev edge probe present" \
  || fail "medime.dev edge probe missing"

grep -q 'https://admin.medime.dev' "$SCRIPT" \
  && ok "admin.medime.dev edge probe present" \
  || fail "admin.medime.dev edge probe missing"

grep -q 'https://provider.medime.dev' "$SCRIPT" \
  && ok "provider.medime.dev edge probe present" \
  || fail "provider.medime.dev edge probe missing"

grep -q '200-299' "$SCRIPT" \
  && ok "accepted_statecodes set to 200-299 (5xx = down)" \
  || fail "accepted_statecodes missing -- 502/504 wont trigger alerts"

grep -q 'smtp' "$SCRIPT" \
  && ok "SMTP email notification wired" \
  || fail "SMTP notification missing -- no alerting"

# ── deploy workflow ──────────────────────────────────────────────────────────
echo ""
echo ".github/workflows/backend-deploy.yml:"

WF="$REPO_ROOT/.github/workflows/backend-deploy.yml"

grep -q 'monitoring/' "$WF" \
  && ok "monitoring/ path trigger or rsync present" \
  || fail "monitoring/ not referenced in deploy workflow"

grep -q 'setup-monitors.sh' "$WF" \
  && ok "setup-monitors.sh called in deploy step" \
  || fail "setup-monitors.sh not called in deploy step"

# ── summary ──────────────────────────────────────────────────────────────────
echo ""
echo "=== Results: $PASS passed, $FAIL failed ==="

[ $FAIL -eq 0 ] && exit 0 || exit 1

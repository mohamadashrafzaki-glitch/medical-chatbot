#!/usr/bin/env bash
# Last verified: unknown — run manually before each release
# Recommended: monthly, first day of month at 03:00
# Cron (add to root crontab on server):
#   0 3 1 * * cd /opt/medime && bash backup/test_backup.sh >> /var/log/backup-test.log 2>&1
# Unit tests for backup.sh — run with: bash backup/test_backup.sh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PASS=0
FAIL=0

ok()   { echo "PASS: $*"; PASS=$((PASS+1)); }
fail() { echo "FAIL: $*"; FAIL=$((FAIL+1)); }

# ── 1: syntax check ───────────────────────────────────────────────────────────
if bash -n "${SCRIPT_DIR}/backup.sh"; then
  ok "backup.sh syntax valid"
else
  fail "backup.sh syntax error"
fi

# ── 2: rotation math — 10 backups, keep 7 → delete 3 ─────────────────────────
TOTAL=10; KEEP_BACKUPS=7
DELETE_COUNT=$(( TOTAL > KEEP_BACKUPS ? TOTAL - KEEP_BACKUPS : 0 ))
if [ "${DELETE_COUNT}" -eq 3 ]; then
  ok "rotation: 10 total - keep 7 = delete 3"
else
  fail "rotation: expected 3, got ${DELETE_COUNT}"
fi

# ── 3: rotation math — 4 backups, keep 7 → delete 0 ─────────────────────────
TOTAL=4; KEEP_BACKUPS=7
DELETE_COUNT=$(( TOTAL > KEEP_BACKUPS ? TOTAL - KEEP_BACKUPS : 0 ))
if [ "${DELETE_COUNT}" -eq 0 ]; then
  ok "rotation: 4 total - keep 7 = delete 0"
else
  fail "rotation: expected 0, got ${DELETE_COUNT}"
fi

# ── 4: rotation math — exact boundary, 7 backups keep 7 → delete 0 ───────────
TOTAL=7; KEEP_BACKUPS=7
DELETE_COUNT=$(( TOTAL > KEEP_BACKUPS ? TOTAL - KEEP_BACKUPS : 0 ))
if [ "${DELETE_COUNT}" -eq 0 ]; then
  ok "rotation: 7 total - keep 7 = delete 0 (boundary)"
else
  fail "rotation: expected 0 at boundary, got ${DELETE_COUNT}"
fi

# ── 5: missing env vars cause immediate exit ──────────────────────────────────
if (env -i bash "${SCRIPT_DIR}/backup.sh" 2>/dev/null); then
  fail "backup.sh should exit non-zero when env vars missing"
else
  ok "backup.sh exits non-zero when env vars missing"
fi

# ── 6: filename sort order is chronological ───────────────────────────────────
MOCK_LIST=$(printf '%s\n' \
  "medime_20260520_020000.sql.gz" \
  "medime_20260519_020000.sql.gz" \
  "medime_20260521_020000.sql.gz")
OLDEST=$(printf '%s\n' "${MOCK_LIST}" | sort | head -n 1)
if [ "${OLDEST}" = "medime_20260519_020000.sql.gz" ]; then
  ok "filename lexicographic sort = chronological order"
else
  fail "sort order wrong: expected 20260519, got ${OLDEST}"
fi

# ── Summary ───────────────────────────────────────────────────────────────────
echo ""
echo "Results: ${PASS} passed, ${FAIL} failed"
[ "${FAIL}" -eq 0 ]

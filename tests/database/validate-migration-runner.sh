#!/usr/bin/env bash
# Validates deploy.sh migration runner idempotency logic without Docker/DB.
# Exit 0 = all checks pass. Exit 1 = one or more failures.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
DEPLOY="$REPO_ROOT/scripts/deploy.sh"
MIG_010="$REPO_ROOT/database/migrations/010_schema_migrations_table.sql"
PASS=0
FAIL=0

ok()   { echo "  PASS: $1"; PASS=$((PASS+1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL+1)); }

echo "=== Migration runner idempotency validation ==="

# ── deploy.sh exists and is valid bash ───────────────────────────────────────
echo ""
echo "scripts/deploy.sh:"

[ -f "$DEPLOY" ] \
  && ok "deploy.sh exists" \
  || { fail "deploy.sh missing"; exit 1; }

bash -n "$DEPLOY" 2>/dev/null \
  && ok "deploy.sh passes bash syntax check" \
  || fail "deploy.sh has syntax errors"

# ── schema_migrations bootstrap ───────────────────────────────────────────────
echo ""
echo "Bootstrap block:"

grep -q 'CREATE TABLE IF NOT EXISTS schema_migrations' "$DEPLOY" \
  && ok "schema_migrations bootstrap present in deploy.sh" \
  || fail "schema_migrations bootstrap missing — table may not exist when first migration runs"

grep -q 'Bootstrapping schema_migrations' "$DEPLOY" \
  && ok "bootstrap step has descriptive echo" \
  || fail "bootstrap echo message missing"

# ── run_migration function ────────────────────────────────────────────────────
echo ""
echo "run_migration() function:"

grep -q 'run_migration()' "$DEPLOY" \
  && ok "run_migration function defined" \
  || fail "run_migration function missing"

grep -q "FROM schema_migrations WHERE migration_name=" "$DEPLOY" \
  && ok "run_migration queries schema_migrations before executing SQL" \
  || fail "run_migration does not check schema_migrations — re-runs are not skipped"

grep -q "status='applied'" "$DEPLOY" \
  && ok "run_migration filters by status='applied'" \
  || fail "run_migration does not filter on applied status"

grep -q 'SKIP.*already applied' "$DEPLOY" \
  && ok "SKIP path emits 'already applied' message" \
  || fail "SKIP message missing — operator has no visibility into skipped migrations"

# ── post-run recording ────────────────────────────────────────────────────────
echo ""
echo "Post-run status recording:"

grep -q "INSERT INTO schema_migrations.*status.*applied" "$DEPLOY" \
  && ok "successful migration recorded as 'applied'" \
  || fail "applied migration not recorded in schema_migrations"

grep -q "INSERT INTO schema_migrations.*status.*failed" "$DEPLOY" \
  && ok "failed migration recorded as 'failed'" \
  || fail "failed migration not recorded in schema_migrations"

grep -q "ON CONFLICT.*DO UPDATE" "$DEPLOY" \
  && ok "upsert used — recording is idempotent even if row already exists" \
  || fail "ON CONFLICT missing — duplicate inserts will error on re-run"

# ── APPLIED / ERROR echoes ────────────────────────────────────────────────────
echo ""
echo "Operator visibility:"

grep -q 'APPLIED' "$DEPLOY" \
  && ok "APPLIED echo present for successful runs" \
  || fail "APPLIED echo missing"

grep -q 'ERROR.*psql failed' "$DEPLOY" \
  && ok "ERROR echo present for failed runs" \
  || fail "ERROR echo missing"

# ── glob-based auto-discovery ─────────────────────────────────────────────────
echo ""
echo "Auto-discovery:"

grep -q 'ls /opt/medime/database/migrations/\*.sql.*sort' "$DEPLOY" \
  && ok "migrations discovered via sorted glob — new files run automatically" \
  || fail "glob discovery missing — new migrations require manual wiring"

# ── migration 010 SQL file ────────────────────────────────────────────────────
echo ""
echo "010_schema_migrations_table.sql:"

[ -f "$MIG_010" ] \
  && ok "010_schema_migrations_table.sql exists" \
  || fail "010_schema_migrations_table.sql missing"

bash -c "grep -q 'CREATE TABLE IF NOT EXISTS schema_migrations' '$MIG_010'" \
  && ok "migration 010 uses IF NOT EXISTS guard" \
  || fail "migration 010 missing IF NOT EXISTS — not idempotent"

bash -c "grep -q 'UNIQUE' '$MIG_010'" \
  && ok "migration_name column has UNIQUE constraint" \
  || fail "UNIQUE constraint missing — duplicate rows possible"

bash -c "grep -q 'CHECK.*applied.*failed' '$MIG_010'" \
  && ok "status column has CHECK constraint limiting values" \
  || fail "status CHECK constraint missing"

# ── summary ───────────────────────────────────────────────────────────────────
echo ""
echo "=== Results: $PASS passed, $FAIL failed ==="

[ $FAIL -eq 0 ] && exit 0 || exit 1

#!/usr/bin/env bash
# Tests for scripts/hooks/pre-commit.
# Runs in an isolated temp git repo — no real staged changes required.
set -euo pipefail

PASS=0
FAIL=0
LOG=""

pass() { echo "  PASS: $1"; PASS=$((PASS+1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL+1)); LOG="$LOG\n  - $1"; }

HOOK="$(cd "$(dirname "${BASH_SOURCE[0]}")/../hooks" && pwd)/pre-commit"

# ── helpers ──────────────────────────────────────────────────────────────────

# Creates a temp git repo, stages a migration file with the given content,
# and runs the pre-commit hook. Returns exit code.
run_hook_with_content() {
  local content="$1"
  local tmpdir exit_code
  tmpdir="$(mktemp -d)"

  git -C "$tmpdir" init -q
  git -C "$tmpdir" config user.email "test@test.com"
  git -C "$tmpdir" config user.name "Test"

  mkdir -p "$tmpdir/database/migrations"
  echo "$content" > "$tmpdir/database/migrations/099_test.sql"
  git -C "$tmpdir" add "database/migrations/099_test.sql"

  # Run the hook from inside the temp repo.
  (cd "$tmpdir" && bash "$HOOK") 2>/dev/null
  exit_code=$?
  rm -rf "$tmpdir"
  return $exit_code
}

# ── tests ─────────────────────────────────────────────────────────────────────

test_allows_additive_migration() {
  local sql="ALTER TABLE users ADD COLUMN IF NOT EXISTS new_col TEXT;"
  if run_hook_with_content "$sql"; then
    pass "additive migration is allowed"
  else
    fail "additive migration should pass; exit was non-zero"
  fi
}

test_blocks_drop_column() {
  local sql="ALTER TABLE users DROP COLUMN old_col;"
  if ! run_hook_with_content "$sql"; then
    pass "DROP COLUMN is blocked"
  else
    fail "DROP COLUMN should be blocked"
  fi
}

test_blocks_drop_table() {
  local sql="DROP TABLE IF EXISTS legacy_table;"
  if ! run_hook_with_content "$sql"; then
    pass "DROP TABLE is blocked"
  else
    fail "DROP TABLE should be blocked"
  fi
}

test_blocks_drop_column_case_insensitive() {
  local sql="alter table users drop column old_col;"
  if ! run_hook_with_content "$sql"; then
    pass "drop column (lowercase) is blocked"
  else
    fail "lowercase drop column should be blocked"
  fi
}

test_blocks_drop_table_case_insensitive() {
  local sql="drop table legacy_table;"
  if ! run_hook_with_content "$sql"; then
    pass "drop table (lowercase) is blocked"
  else
    fail "lowercase drop table should be blocked"
  fi
}

test_allows_create_index_with_drop_word_in_comment() {
  # A comment containing "drop" should not trigger the hook.
  local sql="-- Safe to drop old index first
CREATE INDEX IF NOT EXISTS idx_users_email ON users(email);"
  # The comment says "drop" but the actual SQL doesn't have DROP COLUMN/TABLE.
  if run_hook_with_content "$sql"; then
    pass "comment containing 'drop' does not trigger hook"
  else
    fail "comment with 'drop' keyword should not block commit"
  fi
}

test_no_staged_migrations_passes() {
  local tmpdir
  tmpdir="$(mktemp -d)"

  git -C "$tmpdir" init -q
  git -C "$tmpdir" config user.email "test@test.com"
  git -C "$tmpdir" config user.name "Test"

  # Stage a non-migration file only.
  echo "some JS" > "$tmpdir/app.js"
  git -C "$tmpdir" add "app.js"

  if (cd "$tmpdir" && bash "$HOOK"); then
    pass "no staged migrations exits cleanly"
  else
    fail "no staged migrations should exit 0"
  fi
  rm -rf "$tmpdir"
}

test_error_output_mentions_policy_doc() {
  local tmpdir sql output
  tmpdir="$(mktemp -d)"
  sql="ALTER TABLE users DROP COLUMN old_col;"

  git -C "$tmpdir" init -q
  git -C "$tmpdir" config user.email "test@test.com"
  git -C "$tmpdir" config user.name "Test"
  mkdir -p "$tmpdir/database/migrations"
  echo "$sql" > "$tmpdir/database/migrations/099_test.sql"
  git -C "$tmpdir" add "database/migrations/099_test.sql"

  output=$( (cd "$tmpdir" && bash "$HOOK") 2>&1 || true )
  rm -rf "$tmpdir"
  if echo "$output" | grep -q "column-decommission-policy"; then
    pass "error message references column-decommission-policy.md"
  else
    fail "error should mention column-decommission-policy.md; got: $output"
  fi
}

# ── run ───────────────────────────────────────────────────────────────────────
echo ""
echo "pre-commit hook tests"
echo "─────────────────────"

test_allows_additive_migration
test_blocks_drop_column
test_blocks_drop_table
test_blocks_drop_column_case_insensitive
test_blocks_drop_table_case_insensitive
test_allows_create_index_with_drop_word_in_comment
test_no_staged_migrations_passes
test_error_output_mentions_policy_doc

echo ""
echo "Results: $PASS passed, $FAIL failed"

if [ "$FAIL" -gt 0 ]; then
  echo -e "Failed tests:$LOG"
  exit 1
fi

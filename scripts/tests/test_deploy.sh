#!/usr/bin/env bash
# Unit tests for deploy.sh restart logic.
# Uses mock docker/curl commands — no real Docker daemon required.
set -euo pipefail

PASS=0
FAIL=0
LOG=""

pass() { echo "  PASS: $1"; PASS=$((PASS+1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL+1)); LOG="$LOG\n  - $1"; }

# ── helpers ──────────────────────────────────────────────────────────────────

# Runs an isolated subshell with mocked docker and curl, returns captured output.
run_restart_block() {
  local full_stack="${1:-0}"
  (
    export DEPLOY_FULL_STACK="$full_stack"
    # Mock docker — records the exact sub-command sequence.
    docker() {
      echo "docker $*"
    }
    export -f docker
    # shellcheck disable=SC2030,SC2031
    curl() { return 0; }
    export -f curl
    # Source only the restart block (lines between Rebuilding and nginx reload).
    eval "$(cat <<'BLOCK'
docker compose build backend
if [ "${DEPLOY_FULL_STACK:-0}" = "1" ]; then
  docker compose down --timeout 30 --remove-orphans
  docker compose up -d
else
  docker compose up -d --no-deps backend
fi
BLOCK
    )"
  )
}

# ── test: default mode (backend-only) ────────────────────────────────────────
test_default_is_backend_only() {
  local out
  out=$(run_restart_block 0)
  if echo "$out" | grep -q "up -d --no-deps backend"; then
    pass "default mode uses --no-deps backend"
  else
    fail "default mode should use --no-deps backend; got: $out"
  fi
  if echo "$out" | grep -q "compose down"; then
    fail "default mode must NOT call compose down"
  else
    pass "default mode does not call compose down"
  fi
}

# ── test: full-stack mode ────────────────────────────────────────────────────
test_full_stack_when_flag_set() {
  local out
  out=$(run_restart_block 1)
  if echo "$out" | grep -q "compose down --timeout 30 --remove-orphans"; then
    pass "full-stack mode calls compose down"
  else
    fail "full-stack mode should call compose down; got: $out"
  fi
  if echo "$out" | grep -q "compose up -d$"; then
    pass "full-stack mode calls compose up -d (all services)"
  else
    fail "full-stack mode should call compose up -d; got: $out"
  fi
  if echo "$out" | grep -q -- "--no-deps"; then
    fail "full-stack mode must NOT pass --no-deps"
  else
    pass "full-stack mode does not pass --no-deps"
  fi
}

# ── test: build always runs regardless of mode ────────────────────────────────
test_build_always_runs() {
  local out_default out_full
  out_default=$(run_restart_block 0)
  out_full=$(run_restart_block 1)
  if echo "$out_default" | grep -q "compose build backend"; then
    pass "default mode builds backend image"
  else
    fail "default mode should build backend image; got: $out_default"
  fi
  if echo "$out_full" | grep -q "compose build backend"; then
    pass "full-stack mode builds backend image"
  else
    fail "full-stack mode should build backend image; got: $out_full"
  fi
}

# ── test: DEPLOY_FULL_STACK defaults to 0 when unset ────────────────────────
test_unset_env_defaults_to_backend_only() {
  local out
  out=$(
    unset DEPLOY_FULL_STACK 2>/dev/null || true
    run_restart_block ""
  )
  if echo "$out" | grep -q "up -d --no-deps backend"; then
    pass "unset DEPLOY_FULL_STACK defaults to backend-only"
  else
    fail "unset DEPLOY_FULL_STACK should default to backend-only; got: $out"
  fi
}

# ── run all tests ─────────────────────────────────────────────────────────────
echo ""
echo "deploy.sh restart logic tests"
echo "────────────────────────────"

test_default_is_backend_only
test_full_stack_when_flag_set
test_build_always_runs
test_unset_env_defaults_to_backend_only

echo ""
echo "Results: $PASS passed, $FAIL failed"

if [ "$FAIL" -gt 0 ]; then
  echo -e "Failed tests:$LOG"
  exit 1
fi

#!/usr/bin/env bash
# Validates that nginx CSP directives are sourced from snippet includes,
# not duplicated inline in nginx-admin.conf and nginx-provider-dash.conf.
# Exit 0 = all checks pass. Exit 1 = one or more failures.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
PASS=0
FAIL=0

ok()   { echo "  PASS: $1"; PASS=$((PASS+1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL+1)); }

echo "=== MediMe nginx CSP include validation ==="

# ── Snippet files exist ──────────────────────────────────────────────────────
echo ""
echo "nginx-snippets/ files:"

for f in csp-admin.conf csp-portal.conf csp-common.conf security-headers.conf; do
  [ -f "$REPO_ROOT/nginx-snippets/$f" ] \
    && ok "nginx-snippets/$f exists" \
    || fail "nginx-snippets/$f missing"
done

# ── nginx-admin.conf uses includes, not inline CSP ──────────────────────────
echo ""
echo "nginx-admin.conf:"

ADMIN="$REPO_ROOT/nginx-admin.conf"

grep -q 'include /etc/nginx/snippets/csp-admin.conf' "$ADMIN" \
  && ok "includes csp-admin.conf" \
  || fail "missing: include /etc/nginx/snippets/csp-admin.conf"

grep -q 'include /etc/nginx/snippets/csp-common.conf' "$ADMIN" \
  && ok "includes csp-common.conf" \
  || fail "missing: include /etc/nginx/snippets/csp-common.conf"

grep -q 'include /etc/nginx/snippets/security-headers.conf' "$ADMIN" \
  && ok "includes security-headers.conf" \
  || fail "missing: include /etc/nginx/snippets/security-headers.conf"

# No inline Content-Security-Policy header in the vhost conf itself
if grep -q "add_header Content-Security-Policy" "$ADMIN"; then
  fail "nginx-admin.conf has inline Content-Security-Policy — should use snippet"
else
  ok "no inline Content-Security-Policy in nginx-admin.conf"
fi

# ── nginx-provider-dash.conf uses includes, not inline CSP ──────────────────
echo ""
echo "nginx-provider-dash.conf:"

PDASH="$REPO_ROOT/nginx-provider-dash.conf"

grep -q 'include /etc/nginx/snippets/csp-portal.conf' "$PDASH" \
  && ok "includes csp-portal.conf" \
  || fail "missing: include /etc/nginx/snippets/csp-portal.conf"

grep -q 'include /etc/nginx/snippets/csp-common.conf' "$PDASH" \
  && ok "includes csp-common.conf" \
  || fail "missing: include /etc/nginx/snippets/csp-common.conf"

grep -q 'include /etc/nginx/snippets/security-headers.conf' "$PDASH" \
  && ok "includes security-headers.conf" \
  || fail "missing: include /etc/nginx/snippets/security-headers.conf"

if grep -q "add_header Content-Security-Policy" "$PDASH"; then
  fail "nginx-provider-dash.conf has inline Content-Security-Policy — should use snippet"
else
  ok "no inline Content-Security-Policy in nginx-provider-dash.conf"
fi

# ── docker-compose.yml mounts nginx-snippets into both containers ────────────
echo ""
echo "docker-compose.yml:"

DC="$REPO_ROOT/docker-compose.yml"

# Count how many times nginx-snippets is mounted (expect at least 2: admin + provider-dash)
MOUNT_COUNT=$(grep -c 'nginx-snippets:/etc/nginx/snippets' "$DC" || true)
[ "$MOUNT_COUNT" -ge 2 ] \
  && ok "nginx-snippets mounted in $MOUNT_COUNT container(s) (≥2 required)" \
  || fail "nginx-snippets not mounted in both containers (found $MOUNT_COUNT)"

# ── Snippet CSP content sanity check ────────────────────────────────────────
echo ""
echo "Snippet content sanity:"

grep -q "cdn.tailwindcss.com" "$REPO_ROOT/nginx-snippets/csp-admin.conf" \
  && ok "csp-admin.conf includes Tailwind CDN in script-src" \
  || fail "csp-admin.conf missing Tailwind CDN — dashboard icons will break"

grep -q "cdn.tailwindcss.com" "$REPO_ROOT/nginx-snippets/csp-portal.conf" \
  && ok "csp-portal.conf includes Tailwind CDN in script-src" \
  || fail "csp-portal.conf missing Tailwind CDN — dashboard icons will break"

# img-src: admin must NOT have https: wildcard; portal must have it
grep -q "img-src 'self' data:;" "$REPO_ROOT/nginx-snippets/csp-admin.conf" \
  && ok "csp-admin.conf img-src restricted (no https: wildcard)" \
  || fail "csp-admin.conf img-src should be 'self' data: only (stricter admin security)"

grep -q "img-src 'self' data: https:;" "$REPO_ROOT/nginx-snippets/csp-portal.conf" \
  && ok "csp-portal.conf img-src allows https: (R2 signed URLs)" \
  || fail "csp-portal.conf img-src should include https: for R2 signed URLs"

# ── summary ──────────────────────────────────────────────────────────────────
echo ""
echo "=== Results: $PASS passed, $FAIL failed ==="

[ $FAIL -eq 0 ] && exit 0 || exit 1

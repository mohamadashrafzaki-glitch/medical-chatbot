#!/usr/bin/env bash
# Master test runner. Mobile failure does NOT short-circuit the report generator,
# but DOES contribute to its overall fail verdict (per policy).
set -u

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO_ROOT"

echo "── 1/3  Web E2E (Playwright) ─────────────────────────────"
( cd tests/e2e && npm install --no-audit --no-fund && npx playwright install --with-deps && npm test ) || echo "playwright suite failed (continuing)"

echo "── 2/3  API security (Jest) ──────────────────────────────"
( cd backend && npm install --no-audit --no-fund && npm run test:security ) || echo "jest suite failed (continuing)"

echo "── 3/3  Mobile integration (Flutter) ─────────────────────"
( cd medime_app && flutter test integration_test/ \
    --reporter json --machine \
    > integration_test/reports/results.json 2>&1 ) || echo "flutter suite failed (continuing)"

echo "── Aggregating into MEDIME_MASTER_TEST_REPORT.md ─────────"
node tests/generate_test_report.js

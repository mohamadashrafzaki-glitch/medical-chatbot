# Todo

- [x] Merge `tests/e2e/` legacy suite into `tests/playwright/` — two configs are confusing; keep one canonical Playwright root
- [x] Add cross-platform parity spec: patient books via API → admin sees in `Appointments` → doctor sees in dashboard → patient sees in mobile timeline (currently traced manually in CLAUDE.md "Cross-Platform Verification Matrix")
- [x] Expand Flutter `integration_test/` beyond login+timeline: book appointment (201/409), upload referral result, complete-visit dispatcher coverage
- [x] Backfill backend Jest coverage to 80%+ across all routes (`backend/coverage/` shows gaps); enforce via `--coverageThreshold`
- [x] Add Playwright dark-mode pass over every dashboard spec (toggle `medime-theme=dark` in localStorage before nav)
- [x] Add a11y assertions via `@axe-core/playwright` — CLAUDE.md tracks contrast manually; automate it
- [x] Wire `.github/workflows/playwright.yml` to run on every PR; post failure screenshots/traces as PR comments
- [x] Add load test (k6 or Artillery) targeting `/api/appointments/book` to verify double-booking lock holds under concurrency

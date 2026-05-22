# Todo

- [x] Merge `tests/e2e/` legacy suite into `tests/playwright/` — two configs are confusing; keep one canonical Playwright root
- [x] Add cross-platform parity spec: patient books via API → admin sees in `Appointments` → doctor sees in dashboard → patient sees in mobile timeline (currently traced manually in CLAUDE.md "Cross-Platform Verification Matrix")
- [x] Expand Flutter `integration_test/` beyond login+timeline: book appointment (201/409), upload referral result, complete-visit dispatcher coverage
- [x] Backfill backend Jest coverage to 80%+ across all routes (`backend/coverage/` shows gaps); enforce via `--coverageThreshold`
- [x] Add Playwright dark-mode pass over every dashboard spec (toggle `medime-theme=dark` in localStorage before nav)
- [x] Add a11y assertions via `@axe-core/playwright` — CLAUDE.md tracks contrast manually; automate it
- [x] Wire `.github/workflows/playwright.yml` to run on every PR; post failure screenshots/traces as PR comments
- [x] Add load test (k6 or Artillery) targeting `/api/appointments/book` to verify double-booking lock holds under concurrency
- [x] Delete legacy `e2e/` directory and root `playwright.config.ts` — specs used form-fill login with hardcoded stale credentials; superseded entirely by `tests/playwright/` API-first suite
- [x] Add clinical-workflow spec (`tests/playwright/dashboards/clinical-workflow.spec.ts`) covering post-visit dispatcher modal (doctor) and referral result upload UI (lab)

## Remaining gaps

- [ ] Admin analytics tab — no spec covers the analytics tab (revenue chart, appointments donut, CSV export via `exportAnalyticsCSV()`); add to `admin-dashboard.spec.ts`
- [ ] Admin access-control matrix — super-admin-only tab with per-sub-admin checkbox grid is untested; needs dedicated spec with two admin accounts
- [ ] Admin settings panel — profile edit (name) and password change flows have no E2E coverage
- [ ] License management dual-view — Pending vs Verified pill tabs in admin portal not exercised by any current spec
- [ ] CRM dashboard (`crm.html`) — no spec exists; unknown if this page is live or gated; needs investigation
- [ ] Pharmacy refill flow — `refill_update` Socket.IO event path is not covered; only order status progression is tested
- [ ] Patient-blocked-from-web enforcement — backend returns 403 for patient role on web portal login; no Playwright spec verifies this (only manual testing documented in CLAUDE.md)
- [ ] Dark-mode toggle persistence across page reload — `dark-mode.spec.ts` exists but verify it checks `localStorage` survives a reload, not just initial render
- [ ] Staff dashboard functional tabs — current spec only checks the page loads; no tab navigation or data assertions
- [ ] Hospital dashboard bed/department views — loads check only; no tab content verified

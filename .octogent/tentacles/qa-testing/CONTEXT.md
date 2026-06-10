# QA & Testing

Playwright web E2E + Flutter `integration_test` mobile driver + backend Jest security suites.

## Scope
- `tests/playwright/` â€” Playwright suite. Subdirs: `a11y/`, `auth/`, `clickability/`, `dashboards/`, `rbac/`, `fixtures/`

### Fixtures
- `tests/playwright/fixtures/auth.ts` â€” `loginViaApi`, `seedSession`, `getCredentials` (per-role `TEST_X_PASSWORD` envs)
- `tests/playwright/fixtures/clickability.ts` â€” shared clickability test helpers
- `tests/playwright/fixtures/seed.ts` â€” test data seeding helpers

### Dashboard specs
- `tests/playwright/dashboards/admin-dashboard.spec.ts` â€” admin panel, analytics tab, exportAnalyticsCSV
- `tests/playwright/dashboards/admin-access-control.spec.ts` â€” ACM super-admin grid, toggle PUT, sub-admin perspective
- `tests/playwright/dashboards/admin-settings.spec.ts` â€” profile edit, password change
- `tests/playwright/dashboards/admin-license.spec.ts` â€” license dual-view (Pending/Verified pill tabs)
- `tests/playwright/dashboards/crm-dashboard.spec.ts` â€” CRM page load, subscription gate, nav, analytics
- `tests/playwright/dashboards/provider-dashboards.spec.ts` â€” Doctor, Lab, Pharmacy, Hospital, Staff (tab nav + data assertions)
- `tests/playwright/dashboards/clinical-workflow.spec.ts` â€” post-visit dispatcher, referral upload
- `tests/playwright/dashboards/cross-platform-parity.spec.ts`
- `tests/playwright/dashboards/dark-mode.spec.ts` â€” includes localStorage persistence across reload (4 tests)
- `tests/playwright/dashboards/provider-accessibility-audit.spec.ts`

### Auth specs
- `tests/playwright/auth/login.spec.ts`
- `tests/playwright/auth/admin-login.spec.ts`
- `tests/playwright/auth/provider-login.spec.ts`
- `tests/playwright/auth/lockout.spec.ts`
- `tests/playwright/auth/patient-web-block.spec.ts` â€” 403 enforcement for patient role on web portals

### Clickability specs (render + interaction smoke)
- `tests/playwright/clickability/admin.spec.ts`
- `tests/playwright/clickability/doctor.spec.ts`
- `tests/playwright/clickability/lab.spec.ts`
- `tests/playwright/clickability/pharmacy.spec.ts`
- `tests/playwright/clickability/hospital.spec.ts`

### RBAC specs
- `tests/playwright/rbac/role-matrix.spec.ts`
- `tests/playwright/rbac/patient-web-block.spec.ts` â€” removed (redundant with `auth/patient-web-block.spec.ts`; auth/ version is canonical)

### Accessibility specs
- `tests/playwright/a11y/accessibility.spec.ts`

### Full journey
- `tests/playwright/medime-full-journey.spec.ts` â€” end-to-end patientâ†’doctorâ†’lab cross-role flow

## Test Ownership Boundaries

This tentacle owns **web Playwright only** (`tests/playwright/`). Cross-tentacle tests live with their component:
- `backend/tests/security/` â€” owned by **backend-api** tentacle (`jwt-tampering.spec.js`, `path-traversal.spec.js`, `rbac.spec.js`, `upload-encryption.spec.js`, `column-encryption.spec.js`)
- `backend/tests/premium.spec.js` â€” owned by **backend-api** tentacle (CRM subscription gates)
- `medime_app/integration_test/` â€” owned by **mobile-app** tentacle (7 Flutter driver tests)
- `TEST_ACCOUNTS.md` â€” credential roster

## Key Decisions
- **Playwright over Cypress**: TS-native, multi-browser, parallel default. Configured in `tests/playwright/playwright.config.ts`.
- **API-first login** in `fixtures/auth.ts`: `loginViaApi(email, password)` hits `/api/auth/login`, then `seedSession(page, url, session)` injects tokens into `localStorage` before nav. Avoids flaky form-fill at every setup.
- **Per-role env passwords**: `TEST_DOCTOR_PASSWORD`, `TEST_LAB_PASSWORD`, etc. (with `TEST_PASSWORD` fallback). One password rotates without breaking the matrix.
- **Flutter `integration_test` over ADB**: ADB `input text` can't inject `@` into Flutter `TextFormField`. `IntegrationTestWidgetsFlutterBinding` + `tester.enterText` bypasses native IME and works.
- **`--dart-define=SKIP_FCM=true`** required â€” suppresses Android POST_NOTIFICATIONS dialog that otherwise blocks runner.
- **Manual pump loops**: `for (i = 0; i < 60; i++) { await tester.pump(500ms); ... }` â€” `pumpAndSettle(timeout)` fails on pages with periodic timers.
- **Skip when credentials missing**: every dashboard spec calls `test.skip(!process.env.ADMIN_EMAIL, ...)` so CI without secrets degrades gracefully.

## Conventions
- Test selectors: prefer role/label/text over CSS class â€” class names churn with Tailwind refactors.
- `refill_update` Socket.IO event: now emitted by `pharmacy.routes.js` (status + fulfill) and `refills.routes.js` (status); covered by 6 Jest tests.
- Last verified: mobile 1/1 PASS (login â†’ timeline, live data, no placeholder strings). Web suite 134 tests compile clean; rerun against live server to confirm pass count.
- Run web: `cd tests/playwright && npx playwright test --reporter=line`
- Run mobile: `cd medime_app && flutter test integration_test/login_timeline_test.dart -d emulator-5554 --dart-define=SKIP_FCM=true`
- Backend Jest: `cd backend && npm test` or `npm run test:security` (junit reporter).
- Patients can't book via web UI (backend Origin block + Flutter `TextFormField` ADB limit). Validate patient booking via direct API POST; mobile UI path needs Flutter driver.

<!-- octogent:suggested-skills:start -->
## Suggested Skills

You can use these skills if you need to.

- `ecc:e2e-testing`
- `ecc:flutter-test`
- `ecc:browser-qa`
- `ecc:tdd-workflow`
- `ecc:accessibility`
- `superpowers:verification-before-completion`
- `testing-flutter-on-emulator`
<!-- octogent:suggested-skills:end -->

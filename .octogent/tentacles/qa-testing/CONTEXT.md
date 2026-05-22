# QA & Testing

Playwright web E2E + Flutter `integration_test` mobile driver + backend Jest security suites.

## Scope
- `tests/playwright/` — Playwright suite. Subdirs: `a11y/`, `auth/`, `clickability/`, `dashboards/`, `rbac/`, `fixtures/`

### Fixtures
- `tests/playwright/fixtures/auth.ts` — `loginViaApi`, `seedSession`, `getCredentials` (per-role `TEST_X_PASSWORD` envs)
- `tests/playwright/fixtures/clickability.ts` — shared clickability test helpers
- `tests/playwright/fixtures/seed.ts` — test data seeding helpers

### Dashboard specs
- `tests/playwright/dashboards/admin-dashboard.spec.ts`
- `tests/playwright/dashboards/provider-dashboards.spec.ts`
- `tests/playwright/dashboards/cross-platform-parity.spec.ts`
- `tests/playwright/dashboards/dark-mode.spec.ts`
- `tests/playwright/dashboards/provider-accessibility-audit.spec.ts`

### Auth specs
- `tests/playwright/auth/login.spec.ts`
- `tests/playwright/auth/admin-login.spec.ts`
- `tests/playwright/auth/provider-login.spec.ts`
- `tests/playwright/auth/lockout.spec.ts`

### Clickability specs (render + interaction smoke)
- `tests/playwright/clickability/admin.spec.ts`
- `tests/playwright/clickability/doctor.spec.ts`
- `tests/playwright/clickability/lab.spec.ts`
- `tests/playwright/clickability/pharmacy.spec.ts`
- `tests/playwright/clickability/hospital.spec.ts`

### RBAC specs
- `tests/playwright/rbac/role-matrix.spec.ts`

### Accessibility specs
- `tests/playwright/a11y/accessibility.spec.ts`

### Full journey
- `tests/playwright/medime-full-journey.spec.ts` — end-to-end patient→doctor→lab cross-role flow

### Legacy root `e2e/` directory
- `e2e/admin_portal.spec.ts`, `e2e/provider_portal.spec.ts`, `e2e/flutter_app.spec.ts`, `e2e/example.spec.js`, `e2e/example.spec.ts` — earlier Playwright setup predating `tests/playwright/`. Root `playwright.config.ts` references this directory. **Treat as superseded.** The `tests/playwright/` suite is the active suite. These specs have not been verified recently and likely have drift vs the current auth fixtures. Investigate before running.

## Test Ownership Boundaries

This tentacle owns **web Playwright only** (`tests/playwright/`). Cross-tentacle tests live with their component:
- `backend/tests/security/` — owned by **backend-api** tentacle (`jwt-tampering.spec.js`, `path-traversal.spec.js`, `rbac.spec.js`, `upload-encryption.spec.js`, `column-encryption.spec.js`)
- `backend/tests/premium.spec.js` — owned by **backend-api** tentacle (CRM subscription gates)
- `medime_app/integration_test/` — owned by **mobile-app** tentacle (7 Flutter driver tests)
- `TEST_ACCOUNTS.md` — credential roster

## Key Decisions
- **Playwright over Cypress**: TS-native, multi-browser, parallel default. Configured in `tests/playwright/playwright.config.ts` and `tests/e2e/playwright.config.ts`.
- **API-first login** in `fixtures/auth.ts`: `loginViaApi(email, password)` hits `/api/auth/login`, then `seedSession(page, url, session)` injects tokens into `localStorage` before nav. Avoids flaky form-fill at every setup.
- **Per-role env passwords**: `TEST_DOCTOR_PASSWORD`, `TEST_LAB_PASSWORD`, etc. (with `TEST_PASSWORD` fallback). One password rotates without breaking the matrix.
- **Flutter `integration_test` over ADB**: ADB `input text` can't inject `@` into Flutter `TextFormField`. `IntegrationTestWidgetsFlutterBinding` + `tester.enterText` bypasses native IME and works.
- **`--dart-define=SKIP_FCM=true`** required — suppresses Android POST_NOTIFICATIONS dialog that otherwise blocks runner.
- **Manual pump loops**: `for (i = 0; i < 60; i++) { await tester.pump(500ms); ... }` — `pumpAndSettle(timeout)` fails on pages with periodic timers.
- **Skip when credentials missing**: every dashboard spec calls `test.skip(!process.env.ADMIN_EMAIL, ...)` so CI without secrets degrades gracefully.

## Conventions
- Test selectors: prefer role/label/text over CSS class — class names churn with Tailwind refactors.
- Last verified: mobile 1/1 PASS (login → timeline, live data, no placeholder strings). Web suite expanded — rerun to confirm current pass count.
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
<!-- octogent:suggested-skills:end -->

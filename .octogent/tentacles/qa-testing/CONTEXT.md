# QA & Testing

Playwright web E2E + Flutter `integration_test` mobile driver + backend Jest security suites.

## Scope
- `tests/playwright/` — Playwright suite. Subdirs: `a11y/`, `auth/`, `clickability/`, `dashboards/`, `rbac/`, `fixtures/`
- `tests/playwright/fixtures/auth.ts` — `loginViaApi`, `seedSession`, `getCredentials` (per-role `TEST_X_PASSWORD` envs)
- `tests/playwright/dashboards/` — `admin-dashboard.spec.ts`, `provider-dashboards.spec.ts`, `cross-platform-parity.spec.ts`, `dark-mode.spec.ts`, `provider-accessibility-audit.spec.ts`

## Test Ownership Boundaries

This tentacle owns **web Playwright only** (`tests/playwright/`). Cross-tentacle tests live with their component:
- `backend/tests/security/` — owned by **backend-api** tentacle (`jwt-tampering.spec.js`, `path-traversal.spec.js`, `rbac.spec.js`, `upload-encryption.spec.js`, `column-encryption.spec.js`)
- `medime_app/integration_test/` — owned by **mobile-app** tentacle (`login_timeline_test.dart`)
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

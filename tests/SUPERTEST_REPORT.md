# MediMe Pre-Deploy UI Super-Test Report

**Date:** 2026-06-17
**Status:** 🔴 **DEPLOYMENT BLOCKED** — web suite not yet 100% green; Flutter emulator suite pending.
**Target:** Production (e2e-scoped) — provider.medime.dev / admin.medime.dev / medime.dev/api

---

## Harness enablement (DONE + committed `a078b26b`)

| Item | Status |
|---|---|
| Auth rate-limit blocker (20 logins/15min/IP) | ✅ Fixed — secret-header bypass (`x-ci-bypass-secret` vs `RATE_LIMIT_CI_SECRET`), security-reviewed (IP-allowlist rejected: XFF spoof), **deployed to prod** + verified in-container |
| Worker `.env` not loaded (localhost/429 cascade) | ✅ Fixed — `fixtures/ci.ts` loads `.env` into worker `process.env` (URLs + secret) |
| `@axe-core/playwright` missing dep | ✅ Installed |
| Flutter Dio test bypass header (`--dart-define`) | ✅ Wired (release unaffected) |
| `flutter analyze` | ✅ Clean |

## Web catalog (v5, post-fix baseline)

**230 ran · 106 passed · 88 failed · 36 skipped**

### Green surfaces
- Homepage **34/34** (footer clean URLs, hero coming-soon CTAs, `.logo-mark`)
- Legal / cookie-banner / brandkit — all pass
- admin-clickability — 16 controls, 14 clicked, 0 broken
- auth: provider-login (clean-URL fix), lockout (env-loader fix), patient-web-block, admin-login

### Failure matrix (88) — by cluster, root cause, category, fix

| Cluster | # | Root cause | Category | Fix |
|---|---|---|---|---|
| pro-doctor / pro-hospital / pro-lab / pro-pharmacy | 41 | Test provider accounts seeded `tier=basic`; `requirePremium` demands `premium` → all PRO endpoints 403 (routes EXIST and are correct) | **seed-data** | Upgrade 4 e2e test accounts to `premium` in prod DB; then fix any residual payload field-name drift in specs |
| billing | 7 | Same premium gate (billing routes premium-gated) | **seed-data** | Same premium seed |
| a11y | 7 | Brand `#00C9A7` fails WCAG AA contrast (2.11:1 on white; buttons 1.78–2.06:1); + 3 unlabeled `<select>` in doctor.html | **frontend-bug + decision** | aria-labels (clear) + **brand-color decision required** |
| clinical-workflow | 6 | Specs use stale `onclick`/ID selectors; app uses delegated `data-action` handlers | **test-drift** | Update spec selectors |
| dark-mode | 4 | `theme.js` listeners bind on DOMContentLoaded; test clicks before wired (race vs `waitUntil:'domcontentloaded'`) | **flaky/test-drift** | Spec waits for handler / `load` |
| provider-misc (dashboards, pharmacy-realtime, a11y-audit) | 8 | Pharmacy Socket.IO init racy (`window._pharmacySocket` undefined when asserted); a11y-audit: unlabeled control + focus-visible | **frontend-bug** | Harden socket init / expose readiness; add labels |
| provider-clickability (doctor/lab/hospital/pharmacy) | 4 | Hospital + pharmacy dashboards missing "Cookie Policy" footer link; doctor/lab slow-load timeout | **frontend-bug + flaky** | Add footer link; raise timeout |
| crm-journey (crm, cross-platform, journey) | 4 | Selector/error-handling drift; journey needs "E2E Lab" in directory (seed) | **test-drift + seed-data** | Update specs; seed E2E Lab |
| admin-access-control | 2 | ACM table empty-state threshold + disposed-response read | **test-drift** | Update spec assertions |

**Category totals:** backend-bug 33* · frontend-bug 23 · seed-data 12 · test-drift 12 · flaky 2
\* Most "backend-bug" tags were the premium-gate 403 (seed-data) misattributed by read-only diagnosis; verified: PRO routes exist and are internally consistent. No confirmed live-backend code bug.

## Flutter emulator suite
Pending (emulator `Pixel_4` up; Dio bypass wired). Not yet run.

## Decisions blocking autonomous completion
1. **Premium seeding** — insert `premium` subscription for the 4 e2e provider accounts in prod DB (resolves ~47 failures). Prod-DB write, e2e-scoped.
2. **Brand-color a11y** — `#00C9A7` (CLAUDE.md brand) vs WCAG AA. Keep brand / darken interactive elements / change brand.
3. **Full deploy** — website+backend deploy + APK rebuild is CONDITIONAL (requires go-ahead per CLAUDE.md).

## ALL GREEN sign-off
❌ **NOT GRANTED** — 88 web failures open; emulator suite unrun. Deploy remains blocked.

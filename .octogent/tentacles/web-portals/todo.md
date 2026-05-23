# Web Portals — Open Items

## Untested Features (no E2E coverage)
- [x] Admin analytics tab — revenue bar chart, appointments donut bars, user breakdown table, `exportAnalyticsCSV()` — add spec to `admin-dashboard.spec.ts` (cross-ref qa-testing/COVERAGE.md)
- [x] Admin access-control matrix — super-admin-only tab, per-sub-admin checkbox grid — needs dedicated Playwright spec with two admin accounts
- [x] Admin settings panel — profile name edit and password change flows — add spec covering both success and validation error paths
- [x] License management dual-view — Pending vs Verified pill tabs — add assertions for both tab contents and state transition
- [x] CRM dashboard (`crm.html`) — no spec exists; verify page is live behind subscription gate, then add clickability spec

## Dashboard Gaps
- [x] Staff dashboard tab navigation — current spec only checks page loads; add tab click and data rendering assertions
- [x] Hospital dashboard bed/department views — loads check only; add functional tab content assertions
- [x] Pharmacy refill `refill_update` Socket.IO event — no UI test verifies the real-time update path (cross-ref notifications tentacle) — NOTE: event not implemented client-side; placeholder spec added with TODO

## Quality
- [x] Dark-mode toggle persistence — verify `localStorage` key `medime-theme=dark` survives a full page reload, not just initial render
- [x] `brandkit.html` — clarity kit already ships `#00C9A7`/`#1A7FFF`; legacy kits archived; no changes needed
- [x] Patient-blocked-from-web 403 — Playwright spec added: `tests/playwright/auth/patient-web-blocked.spec.ts` (3 tests: admin origin, provider origin, no-origin mobile path)

## Architecture
- [x] nginx CSP duplication — both `nginx-admin.conf` and `nginx-provider-dash.conf` already use `include /etc/nginx/snippets/csp-*.conf`; no drift possible
- [x] No cache-bust on static assets — `?v=8073df7` hash added to admin.html and crm.html CSS/JS references

## Legal & Compliance
- [x] **Cookie consent banner** — `website/js/cookie-banner.js` created; IIFE, accept/reject, `localStorage['medime-cookie-consent']`, themed via CSS vars
- [x] **`footer-landing.html` dead links** — patched: Privacy and Terms now link to `/privacy.html` and `/terms.html`
- [x] **`footer-index.html` incomplete** — `.footer-legal` div added with 8 links: Privacy, Terms, Cookies, Disclaimer, HIPAA, Refund Policy, DPA, Sub-processors
- [x] **No BAA request mechanism** — `website/hipaa.html` created with `mailto:legal@medime.dev?subject=BAA+Request` button
- [x] **DPA document missing** — `website/dpa.html` created (GDPR Art. 28); linked from privacy.html and footer
- [x] **Subprocessor list missing** — `website/subprocessors.html` created (Cloudflare R2, Google FCM, MediMe Core AI table)
- [x] **Breach notification contact absent** — `website/privacy.html` created with `security@medime.dev` and explicit 72-hour GDPR notification window

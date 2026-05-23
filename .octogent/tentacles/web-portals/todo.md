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
- [x] `brandkit.html` — canonical tokens `#00C9A7`/`#1A7FFF` confirmed in Clarity kit (default); legacy kits archived as non-default tabs
- [x] Patient-blocked-from-web 403 — `tests/playwright/auth/patient-web-blocked.spec.ts` added; tests both web portals with web Origin header, expects 403 + "mobile application" error message

## Architecture
- [ ] nginx CSP duplication — `csp-admin.conf` and `csp-portal.conf` are reference snippets but changes must be manually mirrored into `nginx-admin.conf` and `nginx-provider-dash.conf`; consider `include` directives to eliminate drift
- [x] No cache-bust on static assets — `?v=8073df7` hash added to admin.html and crm.html CSS/JS references

## Legal & Compliance
- [x] **Cookie consent banner** — `website/js/cookie-banner.js` created; accept/reject controls, localStorage gate on `medime-theme` (patches Storage.prototype.setItem on reject), injected into `index.html` and `landing.html`; `cookies.html` created with full storage table and in-page preference management
- [x] **`footer-landing.html` dead links** — patched: Privacy → `/privacy.html`, Terms → `/terms.html`, plus Cookies and Disclaimer links added
- [x] **`footer-index.html` incomplete** — patched: added Privacy, Terms, Cookies, Disclaimer, HIPAA, DPA links
- [x] **No BAA request mechanism** — `website/hipaa.html` created with BAA request `mailto:` button pre-filled with subject template and required fields
- [x] **DPA document missing** — `website/dpa.html` created; covers GDPR Article 28 obligations, sub-processors, SCCs, signed DPA request mechanism
- [x] **Subprocessor list missing** — `website/subprocessors.html` created; table with service, provider, purpose, data category, data location, DPA status columns
- [x] **Breach notification contact absent** — `website/privacy.html` created; Section 9 explicitly states 72-hour GDPR window and `security@medime.dev` contact; highlighted in callout box at top of page

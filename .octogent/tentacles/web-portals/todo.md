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
- [x] `brandkit.html` — Clarity 2026 kit already uses canonical tokens (`#00C9A7`, `#1A7FFF`); legacy kits archived under `.archived` CSS class — no changes needed
- [x] Patient-blocked-from-web 403 — Playwright spec added: `tests/playwright/auth/patient-web-block.spec.ts` (3 tests: admin Origin, provider Origin, no-Origin mobile path)

## Architecture
- [x] nginx CSP duplication — all four nginx vhost confs (`nginx-admin.conf`, `nginx-provider-dash.conf`, `nginx-provider.conf`, `nginx-staging.conf`) already use `include /etc/nginx/snippets/csp-*.conf`; no drift possible
- [x] No cache-bust on static assets — `?v=8073df7` hash added to admin.html and crm.html CSS/JS references

## Legal & Compliance
- [x] **Cookie consent banner** — `website/js/cookie-banner.js` created: accept-all / essential-only, localStorage gate before setting `medime-theme`, WCAG-AAA contrast (bg #111827 / text #f9fafb = 16.05:1)
- [x] **`footer-landing.html` dead links** — patched: Privacy → `/privacy.html`, Terms → `/terms.html`, Cookies → `/cookies.html`
- [x] **`footer-index.html` incomplete** — added links: Privacy, Terms, Cookies, Disclaimer, HIPAA, Refund
- [x] **No BAA request mechanism** — `website/hipaa.html` created with BAA request mailto button (subject template pre-filled); `legal@medime.dev` contact
- [x] **DPA document missing** — `website/dpa.html` created (GDPR Art 28, SCCs, sub-processor notice, 72h breach); linked from `privacy.html` and footer
- [x] **Subprocessor list missing** — `website/subprocessors.html` created: Cloudflare R2, Firebase FCM, MediMe Core Technologies, PostgreSQL; DPA/SCC status column
- [x] **Breach notification contact** — `website/privacy.html` §9 explicitly states `security@medime.dev`, 72-hour GDPR window, 60-day HIPAA window

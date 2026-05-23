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
- [x] `brandkit.html` — tokens already canonical (`#00C9A7`, `#1A7FFF`); active kit is now "Clarity 2026" (index 00); spec updated for 11 tabs
- [x] Patient-blocked-from-web 403 — `tests/playwright/rbac/patient-web-block.spec.ts` added; tests admin + provider origin + no-origin (mobile) paths

## Architecture
- [x] nginx CSP duplication — already resolved; all vhosts use `include /etc/nginx/snippets/csp-*.conf`; no inline duplication found
- [x] No cache-bust on static assets — `?v=8073df7` hash added to admin.html and crm.html CSS/JS references

## Legal & Compliance
- [x] **Cookie consent banner** — `website/js/cookie-banner.js` added; accept/reject, localStorage gate on `medime-theme`, wired into `index.html` and `landing.html`
- [ ] **`footer-landing.html` dead links** — "Privacy · Terms" rendered as plain text with no `href`; patch `website/partials/footer-landing.html:19` to link to `/privacy.html` and `/terms.html`
- [ ] **`footer-index.html` incomplete** — links only privacy/terms/cookies; missing `disclaimer.html`, `hipaa.html`, `refund.html` — add to footer partial and all pages that include it
- [ ] **No BAA request mechanism** — `hipaa.html` references Business Associate Agreements but provides no download link or contact form; add a BAA request form or link to `mailto:legal@medime.dev` with a subject template
- [ ] **DPA document missing** — no Data Processing Agreement page for EU GDPR Article 28 processor obligations; create `website/dpa.html` and link from `privacy.html` and footer
- [ ] **Subprocessor list missing** — `privacy.html` names Cloudflare R2, Firebase/Google FCM, MediMe Core AI as processors but no standalone subprocessor page exists; create `website/subprocessors.html` with service, purpose, data location, and DPA status columns
- [ ] **Breach notification contact absent** — `privacy.html` states breach notification will occur "as required by applicable law" but cites no dedicated contact email or timeline; add `security@medime.dev` and a 72-hour GDPR window explicitly

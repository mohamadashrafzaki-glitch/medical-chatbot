# Todo

- [x] Replace inline `<style>` blocks in dashboards with classes in `website/css/main.css` — reduces per-page CSS payload, keeps tokens consistent
- [x] Reconcile `website-admin/` and `website-provider/` drift: diff against `website/`, fold meaningful changes into `website/`, delete drifted forks
- [x] Add Playwright dark-mode coverage to `tests/playwright/dashboards/` — currently only light mode tested
- [x] Extract dashboard JS into per-domain ES modules (currently inline `<script>` blocks per HTML); load via `<script type="module">`
- [x] Accessibility audit: every interactive element has `aria-label` or visible text; tab order verified; focus rings visible in both themes
- [x] Convert `index.html` + `landing.html` to templated partials or small static-site generator to remove duplicated nav/footer markup
- [x] Cache-bust: append `?v=<hash>` to `main.css`/`api.js`/`theme.js` references so users get updates without hard-refresh
- [x] Add CSP report-only header (nginx) to catch inline-style violations before tightening policy in `nginx-admin.conf` / `nginx-provider*.conf`

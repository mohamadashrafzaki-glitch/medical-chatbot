# Web Portals

Three static HTML portals (public + admin + provider) served by nginx behind Caddy TLS.

## Scope
- `website/` — public marketing site (`index.html`, `landing.html`), shared dashboard source-of-truth
- `website/dashboard/` — 6 dashboards: `admin.html`, `doctor.html`, `hospital.html`, `lab.html`, `pharmacy.html`, `staff.html`
- `website/css/main.css` — single CSS file with `:root` light + `[data-theme="dark"]` token blocks
- `website/js/api.js` — `ApiClient` with 12s `AbortController` timeout, singleton `_refreshPromise`, 60s GET cache, `showNetworkErrorModal()`
- `website/js/theme.js` — localStorage `medime-theme` toggle injected into all dashboards
- `website-provider/` — provider portal mirror (`provider.medime.dev`); excludes admin.html
- `website-admin/` — admin-only mirror (`admin.medime.dev`); includes only admin.html
- Deploy `rsync`s `website/` to all three remote roots with per-target `--exclude` lists (`.github/workflows/backend-deploy.yml:38-75`)

## Key Decisions
- **Single source, three deploy targets**: One `website/` tree edited; `backend-deploy.yml` `rsync --exclude` carves out admin vs provider files. Never edit `website-admin/` or `website-provider/` directly — they're build artifacts (drift exists; see Conventions).
- **Patient block**: All patient-facing register/login pages meta-refresh + JS redirect to `https://medime.dev/#download`. Web auth allowed only for admin/doctor/hospital/pharmacy/lab/staff (enforced by backend Origin check too).
- **Provider onboarding invite-only**: Every "Register" link points to `mailto:sales@medime.dev`.
- **Auth loop guard** (`api.js`): `_refreshPromise` singleton prevents concurrent 401 → refresh races; failed refresh clears `localStorage` and redirects `/login`.
- **Network error modal**: 500/502 → `showNetworkErrorModal(msg, retry)` with dark background `#111827` + `#f9fafb` (16.05:1 WCAG AAA) — survives both theme modes.
- **Theme tokens via CSS vars**: `--bg`, `--surface`, `--text`, `--text-secondary`, `--border`, `--primary` declared in `:root` (light) and `[data-theme="dark"]`. Toggle flips `data-theme` attr; no JS recomputation.
- **Tabular nums** for numeric displays: `.stat-value`, `.value`, `.metric`, `.font-mono` use `font-variant-numeric: tabular-nums` (main.css lines 214, 369, 564).
- **Sub-admin ACL grid**: Admin dashboard reads from `users.admin_permissions` JSONB; super-admin-only Access Control tab toggles via `PUT /api/admin/users/:id/permissions`.
- **Zero external-AI mentions**: AI features framed as "MediMe Core Technologies" (Phase 3 audit — zero Gemini/OpenAI strings in HTML/JS).

## Conventions
- Inline SVGs wrapped in `.icon-box` / `.icon-sm|md|lg` with explicit `width`/`height` to prevent overflow.
- Theme toggle button `.theme-toggle` (36×36px) injected into every dashboard header; `theme.js` applies stored theme before first paint (FOUC prevention).
- Number rendering: always wrap arithmetic in `(parseFloat(x) || 0)` before `.toFixed()` — `pg` driver returns numeric strings (NaN bug source).
- Array unwrap: backend responses may be `{appointments: [...]}` or raw `[...]`; normalize via `const list = data.appointments || data || [];`.
- All `fetch` goes through `apiClient.request()`; never raw `fetch()` in dashboard JS.
- Contrast budget: every text token ≥7:1 AAA against surface; verified by `node` snippet in CLAUDE.md.
- Edit only `website/` and let rsync deploy; `website-admin/` and `website-provider/` are downstream artifacts.

<!-- octogent:suggested-skills:start -->
## Suggested Skills

You can use these skills if you need to.

- `ecc:accessibility`
- `frontend-design:frontend-design`
- `taste-skill:redesign-skill`
- `ecc:browser-qa`
<!-- octogent:suggested-skills:end -->

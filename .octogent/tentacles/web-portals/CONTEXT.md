# Web Portals

Three static HTML portals (public + admin + provider) served by nginx behind Caddy TLS.

## Scope
- `website/` â€” public marketing site (`index.html`, `landing.html`), shared dashboard source-of-truth
- `website/dashboard/` â€” 7 dashboards: `admin.html`, `doctor.html`, `hospital.html`, `lab.html`, `pharmacy.html`, `staff.html`, `crm.html`
- `website/css/main.css` â€” single CSS file with `:root` light + `[data-theme="dark"]` token blocks
- `website/js/api.js` â€” `ApiClient` with 12s `AbortController` timeout, singleton `_refreshPromise`, 60s GET cache, `showNetworkErrorModal()`
- `website/js/theme.js` â€” localStorage `medime-theme` toggle; live on all 7 dashboards, `index.html`, `landing.html`, and all auth pages (login, forgot-password, reset-password, verify-email)
- `website/js/crm.js` â€” CRM workspace logic (contacts, pipeline, interactions, tasks, analytics)
- `website/js/admin-dashboard.js` â€” admin dashboard page logic
- `website/js/doctor-dashboard.js` â€” doctor dashboard page logic
- `website/js/lab-dashboard.js` â€” lab dashboard page logic
- `website/js/pharmacy-dashboard.js` â€” pharmacy dashboard page logic
- `website/js/hospital-dashboard.js` â€” hospital dashboard page logic
- `website/js/staff-dashboard.js` â€” staff dashboard page logic
- `website/brandkit.html` â€” brand identity preview page; 4 selectable brand kits, each with full light/dark token sets
- `website-provider/` â€” provider portal mirror (`provider.medime.dev`); excludes admin.html
- `website-admin/` â€” admin-only mirror (`admin.medime.dev`); includes only admin.html
- Deploy `rsync`s `website/` to all three remote roots with per-target `--exclude` lists (`.github/workflows/backend-deploy.yml:38-75`)

## Key Decisions
- **Single source, three deploy targets**: One `website/` tree edited; `backend-deploy.yml` `rsync --exclude` carves out admin vs provider files. Never edit `website-admin/` or `website-provider/` directly â€” they're build artifacts (drift exists; see Conventions).
- **Patient block**: All patient-facing register/login pages meta-refresh + JS redirect to `https://medime.dev/#download`. Web auth allowed only for admin/doctor/hospital/pharmacy/lab/staff (enforced by backend Origin check too).
- **Provider onboarding invite-only**: Every "Register" link points to `mailto:sales@medime.dev`.
- **Auth loop guard** (`api.js`): `_refreshPromise` singleton prevents concurrent 401 â†’ refresh races; failed refresh clears `localStorage` and redirects `/login`.
- **Network error modal**: 500/502 â†’ `showNetworkErrorModal(msg, retry)` with dark background `#111827` + `#f9fafb` (16.05:1 WCAG AAA) â€” survives both theme modes.
- **Theme tokens via CSS vars**: `--bg`, `--surface`, `--text`, `--text-secondary`, `--border`, `--primary` declared in `:root` (light) and `[data-theme="dark"]`. Toggle flips `data-theme` attr; no JS recomputation.
- **Tabular nums** for numeric displays: `.stat-value`, `.value`, `.metric`, `.font-mono` use `font-variant-numeric: tabular-nums` (main.css lines 214, 369, 564).
- **Sub-admin ACL grid**: Admin dashboard reads from `users.admin_permissions` JSONB; super-admin-only Access Control tab toggles via `PUT /api/admin/users/:id/permissions`.
- **Zero external-AI mentions**: AI features framed as "MediMe Core Technologies" (Phase 3 audit â€” zero Gemini/OpenAI strings in HTML/JS).

## Conventions
- Inline SVGs wrapped in `.icon-box` / `.icon-sm|md|lg` with explicit `width`/`height` to prevent overflow.
- Theme toggle button `.theme-toggle` (36Ã—36px) injected into every dashboard header; `theme.js` applies stored theme before first paint (FOUC prevention).
- Number rendering: always wrap arithmetic in `(parseFloat(x) || 0)` before `.toFixed()` â€” `pg` driver returns numeric strings (NaN bug source).
- Array unwrap: backend responses may be `{appointments: [...]}` or raw `[...]`; normalize via `const list = data.appointments || data || [];`.
- All `fetch` goes through `apiClient.request()`; never raw `fetch()` in dashboard JS.
- Contrast budget: every text token â‰¥7:1 AAA against surface; verified by `node` snippet in CLAUDE.md.
- Edit only `website/` and let rsync deploy; `website-admin/` and `website-provider/` are downstream artifacts.

## Brand Tokens

*(Merged from retired `brand-ui` tentacle)*

### Canonical brand colors
- Primary teal: `#00C9A7`
- Secondary blue: `#1A7FFF`

### Web token surface (`website/css/main.css`)
| Token | Light | Dark |
|---|---|---|
| `--bg` | `#f0f4f8` | `#0d1117` |
| `--surface` | `#ffffff` | `#161b22` |
| `--surface-raised` | `#f8fafb` | `#1f2937` |
| `--text` | `#111827` | `#f1f5f9` |
| `--text-secondary` | `#374151` | `#94a3b8` |
| `--text-tertiary` | `#6b7280` | `#64748b` |
| `--border` | `#e2e8f0` | `#2d3748` |
| `--primary` | `#0d9488` | `#2dd4bf` |

### Flutter token parity
`medime_app/lib/core/theme/app_theme.dart` must stay in sync with the web tokens above. Light primary `#0D9488`, dark primary `#2DD4BF`. Any token rename updates both `main.css` and `app_theme.dart` in the same change. Cross-ref: **mobile-app** tentacle owns `app_theme.dart`.

### Launcher icon + splash
- Source logo: `medime_app/assets/images/app_logo.png` (generated by `gen_logo.py`)
- Regen: `dart run flutter_launcher_icons && dart run flutter_native_splash:create`
- Splash background: `#00C9A7`

### Contrast floor
AAA â‰¥7:1 on all text/surface pairs. Light body: 16.05:1. Dark body: 17.26:1. Never weaken.

### brandkit.html as living spec
`website/brandkit.html` is the visual contract â€” update it whenever tokens or logo change. New variants go in as additional selectable kit entries; archive rather than delete old kits.

<!-- octogent:suggested-skills:start -->
## Suggested Skills

You can use these skills if you need to.

- `ecc:accessibility`
- `frontend-design:frontend-design`
- `taste-skill:redesign-skill`
- `ecc:browser-qa`
- `ecc:security-review`
- `ecc:seo`
- `ecc:frontend-patterns`
- `deploying-over-ssh`
<!-- octogent:suggested-skills:end -->

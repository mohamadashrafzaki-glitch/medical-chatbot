# Todo

- [x] New logo redesign: create more creative logo mark to replace current teal-circle + white-cross. Update `gen_logo.py`, regenerate `app_logo.png`, rebuild launcher icons + splash (`dart run flutter_launcher_icons && dart run flutter_native_splash:create`).
- [x] Unified brand kit overhaul: update `website/brandkit.html` with new identity (logo, refreshed color tokens, typography). Archive old kit entries, add new creative kit as default.
- [x] Token sync: after new colors decided, update both `website/css/main.css` CSS vars AND `medime_app/lib/core/theme/app_theme.dart` in one change. Verify AAA contrast (≥7:1) on all text/surface pairs before committing.

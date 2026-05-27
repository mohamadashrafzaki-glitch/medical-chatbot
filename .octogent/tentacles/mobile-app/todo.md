# Mobile App — Open Items

- [x] Light theme remake — apply Option A (Clinical Light) concept: tonal card panels using `Color.lerp(#F0F4F8, accentColor, 0.10)` bg + 2px accent top-bar per card, per-card `accentColor`/`darkBgColor` pairs mirroring the dark theme accent palette. Update `AppTheme.lightTheme` colorScheme tokens to match (surface `#FFFFFF`, scaffold `#F0F4F8`, primary `#0D9488`). See dark theme implementation in `home_page.dart` `_ActionCard` for reference pattern.
- [x] Fix CONTEXT.md router path: listed as `core/routing/app_router.dart` but actual file lives at `core/router/app_router.dart`
- [x] Review and commit `medime_app/test/presentation/pages/home/action_card_light_theme_test.dart` — untracked file created alongside light theme work, needs coverage check before commit
- [x] Add per-weight typography overrides to `AppTheme.lightTheme` (`app_theme.dart:68`) to match `darkTheme`'s 12 explicit `TextStyle` entries (bodyLarge, bodyMedium, headlineMedium, titleLarge, etc.) — current light theme uses bare `GoogleFonts.outfitTextTheme()` with no weight/size overrides

## Senior-First UI Overhaul Swarm (merged 2026-05-27)

### Phase 1: Theme & Design System Setup
- [x] Parse `ui-proposal-4-screens.html` to extract all layout rules, spacing, typography (Inter), and CSS color variables. → `medime_app/DESIGN_TOKENS.md` created (31 screens, all tokens)
- [x] Update `medime_app/lib/core/theme/app_theme.dart` and `color_extensions.dart`. Implement `--grad` linear gradient, sync `--teal`, `--blue`, `--surface` tokens into both themes. → Font switched Outfit→Inter; full `AppColors` token set added
- [x] Create shared UI components in `lib/presentation/widgets/` — gradient buttons, warning cards, specialty chips, user avatar headers, timeline items, field boxes. → 8 new widget files + barrel updated

### Phase 2: Auth & Shell Navigation
- [x] Refactor `Splash` and `Login` pages to match Screens 01/02 from HTML spec. AuthBloc events intact. → gradient splash, two-section login (grad header + white card)
- [x] Overhaul GoRouter `ShellRoute` bottom nav → 80px height, 4-item nav (Home/Book/History/Profile), HTML-spec colors, custom SVG painters

### Phase 3: Core Dashboards
- [x] Refactor `home_page.dart` to match Screen 03 Dashboard — gradient header, 2×2 quick-access grid, urgent action cards, appointment cards, BLoC states preserved
- [x] Refactor `medical_history` timeline → `CustomScrollView`/`SliverList`, 12px dot, 2px border line, notes cards, event-type color mapping

### Phase 4: Booking & Workflows
- [x] Refactor booking pages (specialty chips, doctor cards, date strip, 3-col time-slot grid, gradient confirm button) — all BLoC calls preserved
- [x] Verify form `TextEditingController` state — fixed 3 undisposed controllers in `family_page.dart` and `medication_page.dart`; full audit in `FORM_AUDIT.md`

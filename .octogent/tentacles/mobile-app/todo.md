# Mobile App — Open Items

- [x] Light theme remake — apply Option A (Clinical Light) concept: tonal card panels using `Color.lerp(#F0F4F8, accentColor, 0.10)` bg + 2px accent top-bar per card, per-card `accentColor`/`darkBgColor` pairs mirroring the dark theme accent palette. Update `AppTheme.lightTheme` colorScheme tokens to match (surface `#FFFFFF`, scaffold `#F0F4F8`, primary `#0D9488`). See dark theme implementation in `home_page.dart` `_ActionCard` for reference pattern.
- [x] Fix CONTEXT.md router path: listed as `core/routing/app_router.dart` but actual file lives at `core/router/app_router.dart`
- [x] Review and commit `medime_app/test/presentation/pages/home/action_card_light_theme_test.dart` — untracked file created alongside light theme work, needs coverage check before commit
- [x] Add per-weight typography overrides to `AppTheme.lightTheme` (`app_theme.dart:68`) to match `darkTheme`'s 12 explicit `TextStyle` entries (bodyLarge, bodyMedium, headlineMedium, titleLarge, etc.) — current light theme uses bare `GoogleFonts.outfitTextTheme()` with no weight/size overrides

// Dark mode integration test — verifies ThemeMode.system follows OS preference.
//
// Run on Android emulator:
//   flutter test integration_test/dark_mode_test.dart \
//     -d emulator-5554 --dart-define=SKIP_FCM=true
//
// These tests pump a minimal MaterialApp (no Firebase / GetIt needed) so they
// focus purely on the theme-switching contract between Flutter's platform
// dispatcher and MaterialApp.themeMode.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:medime_app/core/theme/app_theme.dart';

// Scaffold background colours defined in AppTheme (single source of truth).
const _lightBg = AppColors.bgLight; // #F0F4F8
const _darkBg  = AppColors.bgDark;  // #0D1117 (AppTheme.darkTheme scaffoldBackgroundColor)

Widget _app({ThemeMode mode = ThemeMode.system}) => MaterialApp(
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: mode,
      home: const Scaffold(body: SizedBox.shrink()),
    );

/// Pump a few bounded settle cycles so a platformBrightness / themeMode change
/// fully propagates through the binding → MaterialApp rebuild before asserting.
/// Avoids pumpAndSettle (which can hang on font/async loads in integration mode)
/// while still giving the theme time to apply.
Future<void> _settleTheme(WidgetTester tester) async {
  for (int i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('ThemeMode.system — OS preference switching', () {
    testWidgets('light platform brightness → light theme applied', (tester) async {
      await tester.pumpWidget(_app());
      await _settleTheme(tester);

      tester.binding.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      await _settleTheme(tester);

      final brightness = Theme.of(tester.element(find.byType(Scaffold))).brightness;
      expect(brightness, Brightness.light,
          reason: 'platform light → MaterialApp must select lightTheme');

      final bg = Theme.of(tester.element(find.byType(Scaffold))).scaffoldBackgroundColor;
      expect(bg, _lightBg,
          reason: 'scaffoldBackgroundColor must match AppTheme.lightTheme (#F0F4F8)');
    });

    testWidgets('dark platform brightness → dark theme applied', (tester) async {
      await tester.pumpWidget(_app());
      await _settleTheme(tester);

      tester.binding.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await _settleTheme(tester);

      final brightness = Theme.of(tester.element(find.byType(Scaffold))).brightness;
      expect(brightness, Brightness.dark,
          reason: 'platform dark → MaterialApp must select darkTheme');

      final bg = Theme.of(tester.element(find.byType(Scaffold))).scaffoldBackgroundColor;
      expect(bg, _darkBg,
          reason: 'scaffoldBackgroundColor must match AppTheme.darkTheme (bgDark #0D1117)');
    });

    testWidgets('OS preference switches mid-session: light → dark → light', (tester) async {
      await tester.pumpWidget(_app());
      await _settleTheme(tester);

      // Start light
      tester.binding.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      await _settleTheme(tester);
      expect(Theme.of(tester.element(find.byType(Scaffold))).brightness, Brightness.light);

      // User toggles OS to dark
      tester.binding.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await _settleTheme(tester);
      expect(Theme.of(tester.element(find.byType(Scaffold))).brightness, Brightness.dark,
          reason: 'app must re-render with dark theme after OS switches to dark');

      // User toggles OS back to light
      tester.binding.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      await _settleTheme(tester);
      expect(Theme.of(tester.element(find.byType(Scaffold))).brightness, Brightness.light,
          reason: 'app must re-render with light theme after OS switches back to light');
    });

    testWidgets('ThemeMode.dark overrides platform light preference', (tester) async {
      await tester.pumpWidget(_app(mode: ThemeMode.dark));
      await _settleTheme(tester);

      tester.binding.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      await _settleTheme(tester);

      expect(
        Theme.of(tester.element(find.byType(Scaffold))).brightness,
        Brightness.dark,
        reason: 'explicit ThemeMode.dark must ignore platform light preference',
      );
    });

    testWidgets('ThemeMode.light overrides platform dark preference', (tester) async {
      await tester.pumpWidget(_app(mode: ThemeMode.light));
      await _settleTheme(tester);

      tester.binding.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await _settleTheme(tester);

      expect(
        Theme.of(tester.element(find.byType(Scaffold))).brightness,
        Brightness.light,
        reason: 'explicit ThemeMode.light must ignore platform dark preference',
      );
    });
  });

  group('AppTheme colour contract', () {
    testWidgets('darkTheme primary color matches brand teal', (tester) async {
      await tester.pumpWidget(_app(mode: ThemeMode.dark));
      await _settleTheme(tester);

      final primary = Theme.of(tester.element(find.byType(Scaffold))).colorScheme.primary;
      expect(primary, AppColors.primaryDarkMode,
          reason: 'dark primary must equal AppColors.primaryDarkMode (#2DD4BF)');
    });

    testWidgets('lightTheme primary color matches brand teal', (tester) async {
      await tester.pumpWidget(_app(mode: ThemeMode.light));
      await _settleTheme(tester);

      final primary = Theme.of(tester.element(find.byType(Scaffold))).colorScheme.primary;
      expect(primary, const Color(0xFF0D9488),
          reason: 'light primary must equal #0D9488');
    });
  });
}

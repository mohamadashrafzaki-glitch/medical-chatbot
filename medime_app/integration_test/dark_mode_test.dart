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

// Scaffold background colours defined in AppTheme.
const _lightBg = Color(0xFFF0F4F8);
const _darkBg  = Color(0xFF07090C); // AppColors.canvasBlack

Widget _app({ThemeMode mode = ThemeMode.system}) => MaterialApp(
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: mode,
      home: const Scaffold(body: SizedBox.shrink()),
    );

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('ThemeMode.system — OS preference switching', () {
    testWidgets('light platform brightness → light theme applied', (tester) async {
      await tester.pumpWidget(_app());

      tester.binding.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      await tester.pump();

      final brightness = Theme.of(tester.element(find.byType(Scaffold))).brightness;
      expect(brightness, Brightness.light,
          reason: 'platform light → MaterialApp must select lightTheme');

      final bg = Theme.of(tester.element(find.byType(Scaffold))).scaffoldBackgroundColor;
      expect(bg, _lightBg,
          reason: 'scaffoldBackgroundColor must match AppTheme.lightTheme (#F0F4F8)');
    });

    testWidgets('dark platform brightness → dark theme applied', (tester) async {
      await tester.pumpWidget(_app());

      tester.binding.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pump();

      final brightness = Theme.of(tester.element(find.byType(Scaffold))).brightness;
      expect(brightness, Brightness.dark,
          reason: 'platform dark → MaterialApp must select darkTheme');

      final bg = Theme.of(tester.element(find.byType(Scaffold))).scaffoldBackgroundColor;
      expect(bg, _darkBg,
          reason: 'scaffoldBackgroundColor must match AppTheme.darkTheme (canvasBlack #07090C)');
    });

    testWidgets('OS preference switches mid-session: light → dark → light', (tester) async {
      await tester.pumpWidget(_app());

      // Start light
      tester.binding.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      await tester.pump();
      expect(Theme.of(tester.element(find.byType(Scaffold))).brightness, Brightness.light);

      // User toggles OS to dark
      tester.binding.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pump();
      expect(Theme.of(tester.element(find.byType(Scaffold))).brightness, Brightness.dark,
          reason: 'app must re-render with dark theme after OS switches to dark');

      // User toggles OS back to light
      tester.binding.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      await tester.pump();
      expect(Theme.of(tester.element(find.byType(Scaffold))).brightness, Brightness.light,
          reason: 'app must re-render with light theme after OS switches back to light');
    });

    testWidgets('ThemeMode.dark overrides platform light preference', (tester) async {
      await tester.pumpWidget(_app(mode: ThemeMode.dark));

      tester.binding.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      await tester.pump();

      expect(
        Theme.of(tester.element(find.byType(Scaffold))).brightness,
        Brightness.dark,
        reason: 'explicit ThemeMode.dark must ignore platform light preference',
      );
    });

    testWidgets('ThemeMode.light overrides platform dark preference', (tester) async {
      await tester.pumpWidget(_app(mode: ThemeMode.light));

      tester.binding.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pump();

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
      await tester.pump();

      final primary = Theme.of(tester.element(find.byType(Scaffold))).colorScheme.primary;
      expect(primary, AppColors.primary,
          reason: 'dark primary must equal AppColors.primary (#0D9488)');
    });

    testWidgets('lightTheme primary color matches brand teal', (tester) async {
      await tester.pumpWidget(_app(mode: ThemeMode.light));
      await tester.pump();

      final primary = Theme.of(tester.element(find.byType(Scaffold))).colorScheme.primary;
      expect(primary, const Color(0xFF0D9488),
          reason: 'light primary must equal #0D9488');
    });
  });
}

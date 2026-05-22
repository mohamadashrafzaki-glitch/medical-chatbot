import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:medime_app/presentation/blocs/theme/theme_cubit.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('ThemeCubit', () {
    test('initial state defaults to ThemeMode.system', () {
      final cubit = ThemeCubit();
      expect(cubit.state.mode, ThemeMode.system);
      cubit.close();
    });

    test('initial state can be seeded via constructor', () {
      final cubit = ThemeCubit(initial: ThemeMode.dark);
      expect(cubit.state.mode, ThemeMode.dark);
      cubit.close();
    });

    test('setTheme(dark) emits ThemeMode.dark', () async {
      final cubit = ThemeCubit();
      await cubit.setTheme(ThemeMode.dark);
      expect(cubit.state.mode, ThemeMode.dark);
      cubit.close();
    });

    test('setTheme(light) emits ThemeMode.light', () async {
      final cubit = ThemeCubit();
      await cubit.setTheme(ThemeMode.light);
      expect(cubit.state.mode, ThemeMode.light);
      cubit.close();
    });

    test('setTheme(system) emits ThemeMode.system', () async {
      final cubit = ThemeCubit(initial: ThemeMode.dark);
      await cubit.setTheme(ThemeMode.system);
      expect(cubit.state.mode, ThemeMode.system);
      cubit.close();
    });

    test('setTheme persists "dark" to SharedPreferences', () async {
      final cubit = ThemeCubit();
      await cubit.setTheme(ThemeMode.dark);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('theme_mode'), 'dark');
      cubit.close();
    });

    test('setTheme persists "light" to SharedPreferences', () async {
      final cubit = ThemeCubit();
      await cubit.setTheme(ThemeMode.light);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('theme_mode'), 'light');
      cubit.close();
    });

    test('setTheme persists "system" to SharedPreferences', () async {
      final cubit = ThemeCubit();
      await cubit.setTheme(ThemeMode.system);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('theme_mode'), 'system');
      cubit.close();
    });

    group('modeFromString', () {
      test('parses "light"', () {
        expect(ThemeCubit.modeFromString('light'), ThemeMode.light);
      });

      test('parses "dark"', () {
        expect(ThemeCubit.modeFromString('dark'), ThemeMode.dark);
      });

      test('"system" maps to ThemeMode.system', () {
        expect(ThemeCubit.modeFromString('system'), ThemeMode.system);
      });

      test('null maps to ThemeMode.system', () {
        expect(ThemeCubit.modeFromString(null), ThemeMode.system);
      });

      test('unrecognised string maps to ThemeMode.system', () {
        expect(ThemeCubit.modeFromString('unknown'), ThemeMode.system);
      });
    });
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:medime_app/presentation/blocs/theme/theme_cubit.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('ThemeCubit — initial state', () {
    test('defaults to ThemeMode.light (locked, never follows OS)', () {
      final cubit = ThemeCubit();
      expect(cubit.state.mode, ThemeMode.light);
      cubit.close();
    });

    test('respects custom initial mode', () {
      final cubit = ThemeCubit(initial: ThemeMode.light);
      expect(cubit.state.mode, ThemeMode.light);
      cubit.close();
    });
  });

  group('ThemeCubit — setTheme state transitions', () {
    test('setTheme(light) → mode is light', () async {
      final cubit = ThemeCubit();
      final emitted = <ThemeState>[];
      final sub = cubit.stream.listen(emitted.add);

      await cubit.setTheme(ThemeMode.light);
      await Future<void>.delayed(Duration.zero); // flush stream microtasks

      expect(emitted.length, 1);
      expect(emitted.first.mode, ThemeMode.light);
      await sub.cancel();
      cubit.close();
    });

    test('setTheme(dark) → mode is dark', () async {
      final cubit = ThemeCubit();
      final emitted = <ThemeState>[];
      final sub = cubit.stream.listen(emitted.add);

      await cubit.setTheme(ThemeMode.dark);
      await Future<void>.delayed(Duration.zero);

      expect(emitted.length, 1);
      expect(emitted.first.mode, ThemeMode.dark);
      await sub.cancel();
      cubit.close();
    });

    test('setTheme(system) from light → mode is system', () async {
      final cubit = ThemeCubit(initial: ThemeMode.light);
      final emitted = <ThemeState>[];
      final sub = cubit.stream.listen(emitted.add);

      await cubit.setTheme(ThemeMode.system);
      await Future<void>.delayed(Duration.zero);

      expect(emitted.length, 1);
      expect(emitted.first.mode, ThemeMode.system);
      await sub.cancel();
      cubit.close();
    });

    test('setTheme persists selection to SharedPreferences', () async {
      final cubit = ThemeCubit();
      await cubit.setTheme(ThemeMode.dark);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('theme_mode'), 'dark');
      cubit.close();
    });

    test('setTheme(light) persists "light"', () async {
      final cubit = ThemeCubit();
      await cubit.setTheme(ThemeMode.light);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('theme_mode'), 'light');
      cubit.close();
    });

    test('setTheme(system) persists "system"', () async {
      final cubit = ThemeCubit(initial: ThemeMode.dark);
      await cubit.setTheme(ThemeMode.system);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('theme_mode'), 'system');
      cubit.close();
    });
  });

  group('ThemeCubit.modeFromString', () {
    test('"light" → ThemeMode.light', () =>
        expect(ThemeCubit.modeFromString('light'), ThemeMode.light));

    test('"dark" → ThemeMode.dark', () =>
        expect(ThemeCubit.modeFromString('dark'), ThemeMode.dark));

    test('"system" → ThemeMode.light (locked, never follows OS)', () =>
        expect(ThemeCubit.modeFromString('system'), ThemeMode.light));

    test('null → ThemeMode.light (locked)', () =>
        expect(ThemeCubit.modeFromString(null), ThemeMode.light));

    test('unknown string → ThemeMode.light (locked)', () =>
        expect(ThemeCubit.modeFromString('auto'), ThemeMode.light));
  });
}

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:medime_app/presentation/blocs/locale/locale_bloc.dart';
import 'package:medime_app/presentation/blocs/theme/theme_cubit.dart';
import 'package:medime_app/presentation/pages/settings/settings_page.dart';

Widget _wrap({String lang = 'en', ThemeMode theme = ThemeMode.system}) {
  return MultiBlocProvider(
    providers: [
      BlocProvider(create: (_) => LocaleBloc(initialLang: lang)),
      BlocProvider(create: (_) => ThemeCubit(initial: theme)),
    ],
    child: const MaterialApp(home: SettingsPage()),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('SettingsPage', () {
    testWidgets('renders Settings app bar', (tester) async {
      await tester.pumpWidget(_wrap());
      await tester.pump();
      expect(find.text('Settings'), findsWidgets);
    });

    testWidgets('shows Language section header', (tester) async {
      await tester.pumpWidget(_wrap());
      await tester.pump();
      expect(find.text('LANGUAGE'), findsOneWidget);
    });

    testWidgets('English option visible', (tester) async {
      await tester.pumpWidget(_wrap(lang: 'en'));
      await tester.pump();
      expect(find.text('English'), findsOneWidget);
    });

    testWidgets('Arabic option visible', (tester) async {
      await tester.pumpWidget(_wrap());
      await tester.pump();
      expect(find.text('عربي'), findsOneWidget);
    });

    testWidgets('shows Appearance section header', (tester) async {
      await tester.pumpWidget(_wrap());
      await tester.pump();
      expect(find.text('APPEARANCE'), findsOneWidget);
    });

    testWidgets('shows System, Light, Dark theme options', (tester) async {
      await tester.pumpWidget(_wrap());
      await tester.pump();
      expect(find.text('System'), findsOneWidget);
      expect(find.text('Light'), findsOneWidget);
      expect(find.text('Dark'), findsOneWidget);
    });

    testWidgets('shows Notifications section with switch', (tester) async {
      await tester.pumpWidget(_wrap());
      await tester.pump();
      expect(find.text('NOTIFICATIONS'), findsOneWidget);
      expect(find.text('Push Notifications'), findsOneWidget);
      expect(find.byType(Switch), findsOneWidget);
    });

    testWidgets('shows Account section with profile and security links',
        (tester) async {
      await tester.pumpWidget(_wrap());
      await tester.pump();
      expect(find.text('ACCOUNT'), findsOneWidget);
      expect(find.text('My Profile'), findsOneWidget);
      expect(find.text('Security Settings'), findsOneWidget);
    });

    testWidgets('tapping Arabic option calls setLocale ar', (tester) async {
      final localeBloc = LocaleBloc(initialLang: 'en');
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: localeBloc),
            BlocProvider(create: (_) => ThemeCubit()),
          ],
          child: const MaterialApp(home: SettingsPage()),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('عربي'));
      await tester.pump();
      expect(localeBloc.state.locale.languageCode, 'ar');
    });

    testWidgets('tapping English option calls setLocale en', (tester) async {
      final localeBloc = LocaleBloc(initialLang: 'ar');
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: localeBloc),
            BlocProvider(create: (_) => ThemeCubit()),
          ],
          child: const MaterialApp(home: SettingsPage()),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('English'));
      await tester.pump();
      expect(localeBloc.state.locale.languageCode, 'en');
    });

    testWidgets('tapping Light theme updates ThemeCubit', (tester) async {
      final themeCubit = ThemeCubit(initial: ThemeMode.system);
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider(create: (_) => LocaleBloc()),
            BlocProvider.value(value: themeCubit),
          ],
          child: const MaterialApp(home: SettingsPage()),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('Light'));
      await tester.pump();
      expect(themeCubit.state.mode, ThemeMode.light);
    });

    testWidgets('tapping Dark theme updates ThemeCubit', (tester) async {
      final themeCubit = ThemeCubit(initial: ThemeMode.system);
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider(create: (_) => LocaleBloc()),
            BlocProvider.value(value: themeCubit),
          ],
          child: const MaterialApp(home: SettingsPage()),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('Dark'));
      await tester.pump();
      expect(themeCubit.state.mode, ThemeMode.dark);
    });

    testWidgets('tapping System theme keeps ThemeMode.system', (tester) async {
      final themeCubit = ThemeCubit(initial: ThemeMode.light);
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider(create: (_) => LocaleBloc()),
            BlocProvider.value(value: themeCubit),
          ],
          child: const MaterialApp(home: SettingsPage()),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('System'));
      await tester.pump();
      expect(themeCubit.state.mode, ThemeMode.system);
    });

    testWidgets('notifications switch starts enabled', (tester) async {
      await tester.pumpWidget(_wrap());
      await tester.pumpAndSettle();
      final sw = tester.widget<Switch>(find.byType(Switch));
      expect(sw.value, isTrue);
    });

    testWidgets('toggling notifications switch disables it', (tester) async {
      await tester.pumpWidget(_wrap());
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      final sw = tester.widget<Switch>(find.byType(Switch));
      expect(sw.value, isFalse);
    });

    group('dev-only Clear Credentials', () {
      Future<void> _scrollToBottom(WidgetTester tester) async {
        await tester.drag(find.byType(ListView), const Offset(0, -800));
        await tester.pump();
      }

      testWidgets('DEVELOPER section visible in debug mode', (tester) async {
        await tester.pumpWidget(_wrap());
        await tester.pump();
        await _scrollToBottom(tester);

        if (kDebugMode) {
          expect(find.text('DEVELOPER'), findsOneWidget);
          expect(find.text('Clear Credentials'), findsOneWidget);
        } else {
          expect(find.text('DEVELOPER'), findsNothing);
          expect(find.text('Clear Credentials'), findsNothing);
        }
      });

      testWidgets('tapping Clear Credentials opens confirmation dialog',
          (tester) async {
        if (!kDebugMode) return;

        await tester.pumpWidget(_wrap());
        await tester.pump();
        await _scrollToBottom(tester);

        await tester.tap(find.text('Clear Credentials'));
        await tester.pumpAndSettle();

        expect(find.text('Clear Credentials'), findsWidgets);
        expect(find.textContaining('[DEV]'), findsOneWidget);
        expect(find.text('Cancel'), findsOneWidget);
        expect(find.text('Clear'), findsOneWidget);
      });

      testWidgets('Cancel in confirmation dialog dismisses without navigating',
          (tester) async {
        if (!kDebugMode) return;

        await tester.pumpWidget(_wrap());
        await tester.pump();
        await _scrollToBottom(tester);

        await tester.tap(find.text('Clear Credentials'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        // Dialog gone; still on settings (no navigation exception thrown).
        expect(find.text('Clear Credentials'), findsOneWidget);
        expect(find.byType(AlertDialog), findsNothing);
      });
    });
  });
}

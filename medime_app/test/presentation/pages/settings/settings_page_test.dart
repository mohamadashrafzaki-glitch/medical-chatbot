import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medime_app/core/l10n/app_localizations.dart';
import 'package:medime_app/presentation/blocs/locale/locale_bloc.dart';
import 'package:medime_app/presentation/pages/settings/settings_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _wrap(Widget child, {LocaleBloc? bloc}) {
  final localeBloc = bloc ?? LocaleBloc(initialLang: 'en');
  return BlocProvider<LocaleBloc>.value(
    value: localeBloc,
    child: BlocBuilder<LocaleBloc, LocaleState>(
      builder: (context, state) => MaterialApp(
        locale: state.locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: const [Locale('en'), Locale('ar')],
        home: child,
      ),
    ),
  );
}

void main() {
  group('SettingsPage', () {
    testWidgets('renders Settings app bar title', (tester) async {
      await tester.pumpWidget(_wrap(const SettingsPage()));
      await tester.pump();
      expect(find.text('Settings'), findsOneWidget);
    });

    testWidgets('shows EN and AR pills', (tester) async {
      await tester.pumpWidget(_wrap(const SettingsPage()));
      await tester.pump();
      expect(find.text('EN'), findsOneWidget);
      expect(find.text('AR'), findsOneWidget);
    });

    testWidgets('shows Arabic title when locale is Arabic', (tester) async {
      final bloc = LocaleBloc(initialLang: 'ar');
      await tester.pumpWidget(_wrap(const SettingsPage(), bloc: bloc));
      await tester.pump();
      expect(find.text('الإعدادات'), findsOneWidget);
    });

    testWidgets('tapping toggle switches locale from en to ar', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final bloc = LocaleBloc(initialLang: 'en');
      await tester.pumpWidget(_wrap(const SettingsPage(), bloc: bloc));
      await tester.pump();

      expect(bloc.state.locale.languageCode, 'en');

      await tester.tap(find.byType(GestureDetector).last);
      // Wait for the async toggleLocale (SharedPreferences) to complete
      await tester.pumpAndSettle();

      expect(bloc.state.locale.languageCode, 'ar');
    });

    testWidgets('language icon is displayed', (tester) async {
      await tester.pumpWidget(_wrap(const SettingsPage()));
      await tester.pump();
      expect(find.byIcon(Icons.language), findsOneWidget);
    });
  });
}

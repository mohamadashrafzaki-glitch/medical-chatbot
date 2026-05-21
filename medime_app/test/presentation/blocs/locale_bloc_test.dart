import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:medime_app/presentation/blocs/locale/locale_bloc.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('LocaleBloc', () {
    test('initializes with provided language', () {
      final bloc = LocaleBloc(initialLang: 'ar');
      expect(bloc.state.locale, const Locale('ar'));
      bloc.close();
    });

    test('toggleLocale switches en→ar', () async {
      final bloc = LocaleBloc(initialLang: 'en');
      await bloc.toggleLocale();
      expect(bloc.state.locale, const Locale('ar'));
      bloc.close();
    });

    test('toggleLocale switches ar→en', () async {
      final bloc = LocaleBloc(initialLang: 'ar');
      await bloc.toggleLocale();
      expect(bloc.state.locale, const Locale('en'));
      bloc.close();
    });

    test('setLocale persists to SharedPreferences', () async {
      final bloc = LocaleBloc(initialLang: 'en');
      await bloc.setLocale('ar');

      expect(bloc.state.locale, const Locale('ar'));

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('language'), 'ar');
      bloc.close();
    });

    test('setLocale no-ops when language unchanged', () async {
      final bloc = LocaleBloc(initialLang: 'en');
      final statesBefore = bloc.state;
      await bloc.setLocale('en');
      expect(bloc.state, statesBefore);
      bloc.close();
    });

    test('setLocale switches from en to ar', () async {
      final bloc = LocaleBloc(initialLang: 'en');
      await bloc.setLocale('ar');
      expect(bloc.state.locale.languageCode, 'ar');
      bloc.close();
    });

    test('setLocale switches from ar to en', () async {
      final bloc = LocaleBloc(initialLang: 'ar');
      await bloc.setLocale('en');
      expect(bloc.state.locale.languageCode, 'en');
      bloc.close();
    });
  });
}

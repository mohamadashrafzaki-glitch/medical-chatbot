import 'dart:ui';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ── State ─────────────────────────────────────────────────────────────────────
class LocaleState {
  final Locale locale;
  const LocaleState(this.locale);
}

// ── Cubit (named LocaleBloc for backward-compat with BlocProvider/BlocBuilder)
class LocaleBloc extends Cubit<LocaleState> {
  LocaleBloc({String initialLang = 'en'})
      : super(LocaleState(Locale(initialLang)));

  Future<void> setLocale(String langCode) async {
    if (state.locale.languageCode == langCode) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('language', langCode);
    emit(LocaleState(Locale(langCode)));
  }

  Future<void> toggleLocale() {
    final current = state.locale.languageCode;
    return setLocale(current == 'en' ? 'ar' : 'en');
  }
}

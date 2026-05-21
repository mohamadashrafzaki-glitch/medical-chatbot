import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LocaleState extends Equatable {
  final Locale locale;
  const LocaleState(this.locale);
  @override List<Object?> get props => [locale];
}

class LocaleBloc extends Cubit<LocaleState> {
  // initialLang is resolved before construction so the bloc never emits a
  // stale 'en' state that would trigger a BlocBuilder rebuild (and GoRouter
  // redirect re-evaluation) after the real saved locale loads.
  LocaleBloc({String initialLang = 'en'})
      : super(LocaleState(Locale(initialLang)));

  Future<void> toggleLocale() async {
    final next = state.locale.languageCode == 'en' ? 'ar' : 'en';
    await setLocale(next);
  }

  Future<void> setLocale(String languageCode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('language', languageCode);
    emit(LocaleState(Locale(languageCode)));
  }

  Future<void> setLocale(String languageCode) async {
    if (state.locale.languageCode == languageCode) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('language', languageCode);
    emit(LocaleState(Locale(languageCode)));
  }
}

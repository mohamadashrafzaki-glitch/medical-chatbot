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
  LocaleBloc() : super(const LocaleState(Locale('en'))) {
    _loadSavedLocale();
  }

  Future<void> _loadSavedLocale() async {
    final prefs = await SharedPreferences.getInstance();
    final lang = prefs.getString('language') ?? 'en';
    emit(LocaleState(Locale(lang)));
  }

  Future<void> toggleLocale() async {
    final next = state.locale.languageCode == 'en' ? 'ar' : 'en';
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('language', next);
    emit(LocaleState(Locale(next)));
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/utils/error_parser.dart';
import '../../../data/repositories/auth_repository.dart';

enum FormStatus { initial, valid, submitting, success, failure }

/// Immutable state for the Lifestyle Onboarding form.
class LifestyleOnboardingState {
  final TimeOfDay? wake;
  final TimeOfDay? breakfast;
  final TimeOfDay? lunch;
  final TimeOfDay? dinner;
  final TimeOfDay? bedtime;
  final int mealOffsetMinutes;
  final FormStatus status;
  final String? error;

  const LifestyleOnboardingState({
    this.wake,
    this.breakfast,
    this.lunch,
    this.dinner,
    this.bedtime,
    this.mealOffsetMinutes = 30,
    this.status = FormStatus.initial,
    this.error,
  });

  bool get allSet =>
      wake != null && breakfast != null && lunch != null && dinner != null && bedtime != null;

  /// True when every time is set AND chronologically ordered across the day.
  bool get isValid {
    if (!allSet) return false;
    final m = [wake, breakfast, lunch, dinner, bedtime].map(_min).toList();
    for (var i = 0; i < m.length - 1; i++) {
      if (m[i + 1] <= m[i]) return false;
    }
    return true;
  }

  static int _min(TimeOfDay? t) => t!.hour * 60 + t.minute;

  LifestyleOnboardingState copyWith({
    TimeOfDay? wake,
    TimeOfDay? breakfast,
    TimeOfDay? lunch,
    TimeOfDay? dinner,
    TimeOfDay? bedtime,
    int? mealOffsetMinutes,
    FormStatus? status,
    String? error,
  }) {
    return LifestyleOnboardingState(
      wake: wake ?? this.wake,
      breakfast: breakfast ?? this.breakfast,
      lunch: lunch ?? this.lunch,
      dinner: dinner ?? this.dinner,
      bedtime: bedtime ?? this.bedtime,
      mealOffsetMinutes: mealOffsetMinutes ?? this.mealOffsetMinutes,
      status: status ?? this.status,
      error: error,
    );
  }
}

class LifestyleOnboardingCubit extends Cubit<LifestyleOnboardingState> {
  final LifestyleRepository _repo;

  LifestyleOnboardingCubit(this._repo) : super(const LifestyleOnboardingState());

  void setWake(TimeOfDay t) => _update(state.copyWith(wake: t));
  void setBreakfast(TimeOfDay t) => _update(state.copyWith(breakfast: t));
  void setLunch(TimeOfDay t) => _update(state.copyWith(lunch: t));
  void setDinner(TimeOfDay t) => _update(state.copyWith(dinner: t));
  void setBedtime(TimeOfDay t) => _update(state.copyWith(bedtime: t));
  void setMealOffset(int minutes) => _update(state.copyWith(mealOffsetMinutes: minutes));

  void _update(LifestyleOnboardingState next) {
    emit(next.copyWith(
      status: next.isValid ? FormStatus.valid : FormStatus.initial,
    ));
  }

  static String _fmt(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  /// IANA-compatible zone for the backend's Intl-based scheduler.
  /// No tz plugin in deps → derive POSIX Etc/GMT from the device offset.
  /// Etc/GMT sign is inverted (Etc/GMT-3 == UTC+3). Whole-hour zones only;
  /// fractional offsets fall back to UTC (TODO: add flutter_timezone for IANA).
  static String _ianaTz() {
    final off = DateTime.now().timeZoneOffset;
    if (off.inMinutes % 60 != 0) return 'UTC';
    final h = off.inHours;
    if (h == 0) return 'UTC';
    return 'Etc/GMT${h > 0 ? '-' : '+'}${h.abs()}';
  }

  Future<void> submit() async {
    if (!state.isValid) {
      emit(state.copyWith(status: FormStatus.failure, error: 'Times must be set in daily order'));
      return;
    }
    emit(state.copyWith(status: FormStatus.submitting));
    try {
      await _repo.saveProfile(
        times: {
          'wake': _fmt(state.wake!),
          'breakfast': _fmt(state.breakfast!),
          'lunch': _fmt(state.lunch!),
          'dinner': _fmt(state.dinner!),
          'bedtime': _fmt(state.bedtime!),
        },
        timezone: _ianaTz(),
        mealOffsetMinutes: state.mealOffsetMinutes,
      );
      emit(state.copyWith(status: FormStatus.success));
    } catch (e) {
      emit(state.copyWith(status: FormStatus.failure, error: parseApiError(e)));
    }
  }
}

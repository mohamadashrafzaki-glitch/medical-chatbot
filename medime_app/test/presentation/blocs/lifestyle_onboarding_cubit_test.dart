import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medime_app/data/repositories/auth_repository.dart';
import 'package:medime_app/presentation/blocs/lifestyle/lifestyle_onboarding_cubit.dart';

class _FakeLifestyleRepository implements LifestyleRepository {
  bool didSave = false;
  bool throwOnSave = false;

  @override
  Future<Map<String, dynamic>?> getProfile() async => null;

  @override
  Future<void> saveProfile({
    required Map<String, String> times,
    required String timezone,
    required int mealOffsetMinutes,
  }) async {
    if (throwOnSave) throw Exception('network');
    didSave = true;
  }
}

const _wake = TimeOfDay(hour: 7, minute: 0);
const _breakfast = TimeOfDay(hour: 8, minute: 0);
const _lunch = TimeOfDay(hour: 13, minute: 0);
const _dinner = TimeOfDay(hour: 19, minute: 0);
const _bedtime = TimeOfDay(hour: 23, minute: 0);

void _setAllOrdered(LifestyleOnboardingCubit c) {
  c.setWake(_wake);
  c.setBreakfast(_breakfast);
  c.setLunch(_lunch);
  c.setDinner(_dinner);
  c.setBedtime(_bedtime);
}

void main() {
  group('LifestyleOnboardingState validation', () {
    test('isValid true when all five times set in daily order', () {
      const s = LifestyleOnboardingState(
        wake: _wake, breakfast: _breakfast, lunch: _lunch,
        dinner: _dinner, bedtime: _bedtime,
      );
      expect(s.isValid, isTrue);
    });

    test('isValid false when an out-of-order time is given', () {
      const s = LifestyleOnboardingState(
        wake: _wake, breakfast: _breakfast,
        lunch: TimeOfDay(hour: 7, minute: 30), // before breakfast
        dinner: _dinner, bedtime: _bedtime,
      );
      expect(s.isValid, isFalse);
    });

    test('isValid false when incomplete', () {
      const s = LifestyleOnboardingState(wake: _wake);
      expect(s.isValid, isFalse);
    });
  });

  group('LifestyleOnboardingCubit', () {
    test('emits valid status when all times set in order', () {
      final cubit = LifestyleOnboardingCubit(_FakeLifestyleRepository());
      _setAllOrdered(cubit);
      expect(cubit.state.status, FormStatus.valid);
    });

    test('submit saves profile and emits success', () async {
      final repo = _FakeLifestyleRepository();
      final cubit = LifestyleOnboardingCubit(repo);
      _setAllOrdered(cubit);
      await cubit.submit();
      expect(repo.didSave, isTrue);
      expect(cubit.state.status, FormStatus.success);
    });

    test('submit emits failure when ordering invalid', () async {
      final cubit = LifestyleOnboardingCubit(_FakeLifestyleRepository());
      cubit.setWake(_wake); // incomplete
      await cubit.submit();
      expect(cubit.state.status, FormStatus.failure);
    });

    test('submit emits failure on repository error', () async {
      final repo = _FakeLifestyleRepository()..throwOnSave = true;
      final cubit = LifestyleOnboardingCubit(repo);
      _setAllOrdered(cubit);
      await cubit.submit();
      expect(cubit.state.status, FormStatus.failure);
    });
  });
}

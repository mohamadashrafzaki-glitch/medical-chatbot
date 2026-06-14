import '../../../data/models/medication_form_models.dart';
import 'medication_form_state.dart';

// All methods return l10n keys (not English strings) so widgets translate them.
class MedicationFormValidator {

  static String? validateQuantity(double? val) {
    if (val == null || val <= 0) return 'errQuantityRequired';
    if (val > kMaxQuantityHard)  return 'errQuantityExceeds';
    return null;
  }

  static String? validateDosageAmount(double? val, DosageUnit? unit) {
    if (val == null || val <= 0) return 'errAmountRequired';
    if (unit == DosageUnit.mg   && val > kMaxDosageMg)  return 'errAmountMg';
    if (unit == DosageUnit.ml   && val > kMaxDosageMl)  return 'errAmountMl';
    if (unit == DosageUnit.mcg  && val > 1000)           return 'errAmountMcg';
    if (unit == DosageUnit.g    && val > 10)             return 'errAmountG';
    return null;
  }

  static String? validateIntervalHours(int? val) {
    if (val == null || val < 1)          return 'errMin1Hour';
    if (val > kMaxIntervalHours)         return 'errMax24Hours';
    return null;
  }

  static String? validateDailyTimes(int? val) {
    if (val == null || val < 1)          return 'errMin1Daily';
    if (val > kMaxDailyTimes)            return 'errMax12Daily';
    return null;
  }

  static String? validateDurationDays(int? val) {
    if (val == null || val < 1)          return 'errDaysRequired';
    if (val > kMaxDurationDays)          return 'errMaxDays';
    return null;
  }

  static String? validateDurationDate(DateTime? date) {
    if (date == null)                    return 'errDateRequired';
    if (date.isBefore(DateTime.now()))   return 'errDateFuture';
    return null;
  }

  static Map<String, String?> validateAll(MedicationFormState s) {
    final e = <String, String?>{};

    if (s.medicationName.trim().isEmpty) e['name'] = 'errNameRequired';
    if (s.route == null)                 e['route'] = 'errRouteRequired';

    if (s.dosageInputType == DosageInputType.quantity) {
      final err = validateQuantity(s.quantity);
      if (err != null) e['quantity'] = err;
    } else {
      final errAmt = validateDosageAmount(s.dosageAmount, s.dosageUnit);
      if (errAmt != null) e['dosageAmount'] = errAmt;
      if (s.dosageUnit == null) e['dosageUnit'] = 'errUnitRequired';
    }

    switch (s.frequencyType) {
      case FrequencyType.meals:
        if (s.selectedMeals.isEmpty) e['meals'] = 'selectOneMeal';
      case FrequencyType.interval:
        final err = validateIntervalHours(s.intervalHours);
        if (err != null) e['intervalHours'] = err;
      case FrequencyType.daily:
        final err = validateDailyTimes(s.dailyTimes);
        if (err != null) e['dailyTimes'] = err;
    }

    switch (s.durationType) {
      case DurationType.ongoing: break;
      case DurationType.days:
        final err = validateDurationDays(s.durationDays);
        if (err != null) e['durationDays'] = err;
      case DurationType.untilDate:
        final err = validateDurationDate(s.durationDate);
        if (err != null) e['durationDate'] = err;
    }

    return e;
  }
}

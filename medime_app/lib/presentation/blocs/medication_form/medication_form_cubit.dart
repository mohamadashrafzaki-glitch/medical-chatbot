import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../data/models/medication_form_models.dart';
import 'medication_form_state.dart';
import 'medication_form_validator.dart';

class MedicationFormCubit extends Cubit<MedicationFormState> {
  MedicationFormCubit() : super(const MedicationFormState());

  // ── Name ──────────────────────────────────────────────────────────────────

  void setMedicationName(String name) =>
      emit(state.copyWith(medicationName: name, submitError: null));

  // ── Route ─────────────────────────────────────────────────────────────────

  void setRoute(MedicationRoute route) {
    final validUnits = kRouteUnits[route]!;
    final unit = (state.dosageUnit != null && validUnits.contains(state.dosageUnit))
        ? state.dosageUnit
        : validUnits.first;
    emit(state.copyWith(route: route, dosageUnit: unit));
  }

  // ── Dosage input type ─────────────────────────────────────────────────────

  void setDosageInputType(DosageInputType type) {
    final cleared = Map<String, String?>.from(state.fieldErrors)
      ..removeWhere((k, _) => ['quantity', 'dosageAmount', 'dosageUnit'].contains(k));
    emit(state.copyWith(
      dosageInputType: type,
      quantity:     type == DosageInputType.dosage    ? null : state.quantity,
      dosageAmount: type == DosageInputType.quantity  ? null : state.dosageAmount,
      fieldErrors: cleared,
      showQuantityWarning: false,
    ));
  }

  void setQuantity(String raw) {
    final val = double.tryParse(raw);
    final warn = val != null && val > kMaxQuantityWarning && val <= kMaxQuantityHard;
    final err = MedicationFormValidator.validateQuantity(val);
    emit(state.copyWith(
      quantity: val,
      showQuantityWarning: warn,
      fieldErrors: _merge(state.fieldErrors, 'quantity', err),
    ));
  }

  void setDosageAmount(String raw) {
    final val = double.tryParse(raw);
    final err = MedicationFormValidator.validateDosageAmount(val, state.dosageUnit);
    emit(state.copyWith(
      dosageAmount: val,
      fieldErrors: _merge(state.fieldErrors, 'dosageAmount', err),
    ));
  }

  void setDosageUnit(DosageUnit unit) {
    final err = MedicationFormValidator.validateDosageAmount(state.dosageAmount, unit);
    emit(state.copyWith(
      dosageUnit: unit,
      fieldErrors: _merge(state.fieldErrors, 'dosageAmount', err),
    ));
  }

  // ── Frequency ─────────────────────────────────────────────────────────────

  void setFrequencyType(FrequencyType type) {
    final cleared = Map<String, String?>.from(state.fieldErrors)
      ..removeWhere((k, _) => ['intervalHours', 'dailyTimes', 'meals'].contains(k));
    emit(state.copyWith(frequencyType: type, fieldErrors: cleared));
  }

  void toggleMeal(Meal meal) {
    final updated = Set<Meal>.from(state.selectedMeals);
    updated.contains(meal) ? updated.remove(meal) : updated.add(meal);
    final err = updated.isEmpty ? 'selectOneMeal' : null;
    emit(state.copyWith(
      selectedMeals: updated,
      fieldErrors: _merge(state.fieldErrors, 'meals', err),
    ));
  }

  void setIntervalHours(String raw) {
    final val = int.tryParse(raw);
    emit(state.copyWith(
      intervalHours: val ?? state.intervalHours,
      fieldErrors: _merge(
        state.fieldErrors, 'intervalHours',
        MedicationFormValidator.validateIntervalHours(val),
      ),
    ));
  }

  void setDailyTimes(String raw) {
    final val = int.tryParse(raw);
    emit(state.copyWith(
      dailyTimes: val ?? state.dailyTimes,
      fieldErrors: _merge(
        state.fieldErrors, 'dailyTimes',
        MedicationFormValidator.validateDailyTimes(val),
      ),
    ));
  }

  // ── Duration ──────────────────────────────────────────────────────────────

  void setDurationType(DurationType type) {
    final cleared = Map<String, String?>.from(state.fieldErrors)
      ..removeWhere((k, _) => ['durationDays', 'durationDate'].contains(k));
    emit(state.copyWith(
      durationType: type,
      durationDays: type != DurationType.days     ? null : state.durationDays,
      durationDate: type != DurationType.untilDate ? null : state.durationDate,
      fieldErrors: cleared,
    ));
  }

  void setDurationDays(String raw) {
    final val = int.tryParse(raw);
    emit(state.copyWith(
      durationDays: val,
      fieldErrors: _merge(
        state.fieldErrors, 'durationDays',
        MedicationFormValidator.validateDurationDays(val),
      ),
    ));
  }

  void setDurationDate(DateTime date) {
    emit(state.copyWith(
      durationDate: date,
      fieldErrors: _merge(
        state.fieldErrors, 'durationDate',
        MedicationFormValidator.validateDurationDate(date),
      ),
    ));
  }

  // ── Price ─────────────────────────────────────────────────────────────────

  void setPrice(String raw) {
    final trimmed = raw.trim();
    emit(state.copyWith(price: trimmed.isEmpty ? null : double.tryParse(trimmed)));
  }

  // ── Validate + build payload ───────────────────────────────────────────────

  Map<String, dynamic>? validateAndBuild() {
    final errors = MedicationFormValidator.validateAll(state);
    if (errors.isNotEmpty) {
      emit(state.copyWith(fieldErrors: errors));
      return null;
    }
    return _buildPayload();
  }

  Map<String, dynamic> _buildPayload() {
    return {
      'name':      state.medicationName.trim(),
      'dosage':    _dosageString(),
      'frequency': _frequencyString(),
      // Structured fields for backend / notification scheduler
      'route':          state.route?.name,
      'dosage_type':    state.dosageInputType.name,
      'quantity':       state.dosageInputType == DosageInputType.quantity ? state.quantity : null,
      'dosage_amount':  state.dosageInputType == DosageInputType.dosage   ? state.dosageAmount : null,
      'dosage_unit':    state.dosageInputType == DosageInputType.dosage   ? state.dosageUnit?.name : null,
      'frequency_type': state.frequencyType.name,
      'meals':          state.frequencyType == FrequencyType.meals    ? state.selectedMeals.map((m) => m.name).toList() : null,
      'interval_hours': state.frequencyType == FrequencyType.interval ? state.intervalHours : null,
      'daily_times':    state.frequencyType == FrequencyType.daily    ? state.dailyTimes : null,
      'duration_type':  state.durationType.name,
      'duration_days':  state.durationType == DurationType.days       ? state.durationDays : null,
      'duration_date':  state.durationType == DurationType.untilDate  ? state.durationDate?.toIso8601String() : null,
      // Unit price (optional). Backend column medications.price; used for orders.
      // Omit when null — the addMedication Joi schema is `Joi.number().min(0)`
      // with no .allow(null), so sending price:null would 400 the request.
      if (state.price != null) 'price': state.price,
    };
  }

  // Human-readable strings stored in DB (locale-neutral, medical context)
  String _dosageString() {
    if (state.dosageInputType == DosageInputType.quantity) {
      final qty = state.quantity ?? 0;
      final qtyStr = qty == qty.truncateToDouble() ? qty.toInt().toString() : qty.toString();
      return '$qtyStr ${state.route?.name ?? ''}';
    }
    return '${state.dosageAmount ?? ''} ${state.dosageUnit?.name ?? ''}';
  }

  String _frequencyString() {
    switch (state.frequencyType) {
      case FrequencyType.meals:
        return state.selectedMeals.map(_mealLabel).join(', ');
      case FrequencyType.interval:
        return 'Every ${state.intervalHours}h';
      case FrequencyType.daily:
        return '${state.dailyTimes}x daily';
    }
  }

  String _mealLabel(Meal m) => switch (m) {
    Meal.beforeBreakfast => 'Before Breakfast',
    Meal.afterBreakfast  => 'After Breakfast',
    Meal.beforeLunch     => 'Before Lunch',
    Meal.afterLunch      => 'After Lunch',
    Meal.beforeDinner    => 'Before Dinner',
    Meal.afterDinner     => 'After Dinner',
  };

  // ── Helpers ───────────────────────────────────────────────────────────────

  Map<String, String?> _merge(Map<String, String?> current, String key, String? err) =>
      {...current, key: err};
}

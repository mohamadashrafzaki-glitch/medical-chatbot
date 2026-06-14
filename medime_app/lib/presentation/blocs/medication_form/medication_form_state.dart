import '../../../data/models/medication_form_models.dart';

// Sentinel for copyWith — allows explicit null on nullable fields
const _unset = Object();

class MedicationFormState {
  final String medicationName;
  final MedicationRoute? route;
  final DosageInputType dosageInputType;
  final double? quantity;
  final double? dosageAmount;
  final DosageUnit? dosageUnit;
  final FrequencyType frequencyType;
  final Set<Meal> selectedMeals;
  final int intervalHours;
  final int dailyTimes;
  final DurationType durationType;
  final int? durationDays;
  final DateTime? durationDate;
  final double? price;
  final Map<String, String?> fieldErrors;
  final bool showQuantityWarning;
  final bool isSubmitting;
  final bool isSuccess;
  final String? submitError;

  const MedicationFormState({
    this.medicationName = '',
    this.route,
    this.dosageInputType = DosageInputType.quantity,
    this.quantity,
    this.dosageAmount,
    this.dosageUnit,
    this.frequencyType = FrequencyType.meals,
    this.selectedMeals = const {},
    this.intervalHours = 8,
    this.dailyTimes = 1,
    this.durationType = DurationType.ongoing,
    this.durationDays,
    this.durationDate,
    this.price,
    this.fieldErrors = const {},
    this.showQuantityWarning = false,
    this.isSubmitting = false,
    this.isSuccess = false,
    this.submitError,
  });

  List<DosageUnit> get availableUnits =>
      route != null ? kRouteUnits[route]! : DosageUnit.values;

  MedicationFormState copyWith({
    String? medicationName,
    Object? route = _unset,
    DosageInputType? dosageInputType,
    Object? quantity = _unset,
    Object? dosageAmount = _unset,
    Object? dosageUnit = _unset,
    FrequencyType? frequencyType,
    Set<Meal>? selectedMeals,
    int? intervalHours,
    int? dailyTimes,
    DurationType? durationType,
    Object? durationDays = _unset,
    Object? durationDate = _unset,
    Object? price = _unset,
    Map<String, String?>? fieldErrors,
    bool? showQuantityWarning,
    bool? isSubmitting,
    bool? isSuccess,
    Object? submitError = _unset,
  }) {
    return MedicationFormState(
      medicationName:      medicationName      ?? this.medicationName,
      route:               identical(route,        _unset) ? this.route        : route        as MedicationRoute?,
      dosageInputType:     dosageInputType     ?? this.dosageInputType,
      quantity:            identical(quantity,     _unset) ? this.quantity     : quantity     as double?,
      dosageAmount:        identical(dosageAmount, _unset) ? this.dosageAmount : dosageAmount as double?,
      dosageUnit:          identical(dosageUnit,   _unset) ? this.dosageUnit   : dosageUnit   as DosageUnit?,
      frequencyType:       frequencyType       ?? this.frequencyType,
      selectedMeals:       selectedMeals       ?? this.selectedMeals,
      intervalHours:       intervalHours       ?? this.intervalHours,
      dailyTimes:          dailyTimes          ?? this.dailyTimes,
      durationType:        durationType        ?? this.durationType,
      durationDays:        identical(durationDays, _unset) ? this.durationDays : durationDays as int?,
      durationDate:        identical(durationDate, _unset) ? this.durationDate : durationDate as DateTime?,
      price:               identical(price,        _unset) ? this.price        : price        as double?,
      fieldErrors:         fieldErrors         ?? this.fieldErrors,
      showQuantityWarning: showQuantityWarning ?? this.showQuantityWarning,
      isSubmitting:        isSubmitting        ?? this.isSubmitting,
      isSuccess:           isSuccess           ?? this.isSuccess,
      submitError:         identical(submitError,  _unset) ? this.submitError  : submitError  as String?,
    );
  }
}

enum MedicationRoute { tablet, capsule, liquid, injection, patch, drops }
enum DosageInputType { quantity, dosage }
enum DosageUnit { mg, mcg, g, ml, tsp, units, drops }
enum FrequencyType { meals, interval, daily }
enum Meal { beforeBreakfast, afterBreakfast, beforeLunch, afterLunch, beforeDinner, afterDinner }
enum DurationType { ongoing, days, untilDate }

const Map<MedicationRoute, List<DosageUnit>> kRouteUnits = {
  MedicationRoute.tablet:    [DosageUnit.mg, DosageUnit.mcg, DosageUnit.g],
  MedicationRoute.capsule:   [DosageUnit.mg, DosageUnit.mcg, DosageUnit.g],
  MedicationRoute.liquid:    [DosageUnit.ml, DosageUnit.mg, DosageUnit.tsp],
  MedicationRoute.injection: [DosageUnit.ml, DosageUnit.mg, DosageUnit.units],
  MedicationRoute.patch:     [DosageUnit.mcg, DosageUnit.mg],
  MedicationRoute.drops:     [DosageUnit.drops, DosageUnit.ml],
};

const double kMaxQuantityWarning = 20.0;
const double kMaxQuantityHard    = 50.0;
const double kMaxDosageMg        = 2000.0;
const double kMaxDosageMl        = 500.0;
const int    kMaxIntervalHours   = 24;
const int    kMaxDailyTimes      = 12;
const int    kMaxDurationDays    = 730;

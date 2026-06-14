import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../data/models/medication_form_models.dart';
import '../../../blocs/medication_form/medication_form_cubit.dart';
import '../../../blocs/medication_form/medication_form_state.dart';
import 'med_form_shared.dart';

class FrequencyBuilder extends StatelessWidget {
  const FrequencyBuilder({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BlocSelector<MedicationFormCubit, MedicationFormState,
        ({FrequencyType type, Set<Meal> meals, int hours, int times, Map<String, String?> errors})>(
      selector: (s) => (
        type:   s.frequencyType,
        meals:  s.selectedMeals,
        hours:  s.intervalHours,
        times:  s.dailyTimes,
        errors: s.fieldErrors,
      ),
      builder: (context, slice) {
        final cubit = context.read<MedicationFormCubit>();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SegmentedButton<FrequencyType>(
              segments: [
                ButtonSegment(
                  value: FrequencyType.meals,
                  label: Text(l10n.t('freqMeals')),
                  icon: const Icon(Icons.restaurant, size: 16),
                ),
                ButtonSegment(
                  value: FrequencyType.interval,
                  label: Text(l10n.t('freqInterval')),
                  icon: const Icon(Icons.timer_outlined, size: 16),
                ),
                ButtonSegment(
                  value: FrequencyType.daily,
                  label: Text(l10n.t('freqDaily')),
                  icon: const Icon(Icons.today_outlined, size: 16),
                ),
              ],
              selected: {slice.type},
              onSelectionChanged: (set) => cubit.setFrequencyType(set.first),
            ),
            const SizedBox(height: 16),

            // ── Meals ──────────────────────────────────────────────────────
            FadingSection(
              visible: slice.type == FrequencyType.meals,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (slice.errors['meals'] != null)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(bottom: 8),
                      child: Text(
                        l10n.t(slice.errors['meals']!),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ...Meal.values.map((meal) => CheckboxListTile.adaptive(
                    title: Text(_mealLabel(meal, l10n), style: const TextStyle(fontSize: 14)),
                    value: slice.meals.contains(meal),
                    onChanged: (_) => cubit.toggleMeal(meal),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    activeColor: const Color(0xFF00C9A7),
                  )),
                ],
              ),
            ),

            // ── Interval ───────────────────────────────────────────────────
            FadingSection(
              visible: slice.type == FrequencyType.interval,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.only(top: 16, end: 12),
                    child: Text(l10n.t('freqEvery'), style: const TextStyle(fontSize: 15)),
                  ),
                  SizedBox(
                    width: 80,
                    child: MedNumericField(
                      label: '',
                      hint: '8',
                      errorKey: slice.errors['intervalHours'],
                      onChanged: cubit.setIntervalHours,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsetsDirectional.only(top: 16, start: 12),
                    child: Text(l10n.t('freqHours'), style: const TextStyle(fontSize: 15)),
                  ),
                ],
              ),
            ),

            // ── Daily ──────────────────────────────────────────────────────
            FadingSection(
              visible: slice.type == FrequencyType.daily,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.only(top: 16, end: 12),
                    child: Text(l10n.t('freqTake'), style: const TextStyle(fontSize: 15)),
                  ),
                  SizedBox(
                    width: 80,
                    child: MedNumericField(
                      label: '',
                      hint: '3',
                      errorKey: slice.errors['dailyTimes'],
                      onChanged: cubit.setDailyTimes,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsetsDirectional.only(top: 16, start: 12),
                    child: Text(l10n.t('freqTimesADay'), style: const TextStyle(fontSize: 15)),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  String _mealLabel(Meal meal, AppLocalizations l10n) => switch (meal) {
    Meal.beforeBreakfast => l10n.t('mealBeforeBreakfast'),
    Meal.afterBreakfast  => l10n.t('mealAfterBreakfast'),
    Meal.beforeLunch     => l10n.t('mealBeforeLunch'),
    Meal.afterLunch      => l10n.t('mealAfterLunch'),
    Meal.beforeDinner    => l10n.t('mealBeforeDinner'),
    Meal.afterDinner     => l10n.t('mealAfterDinner'),
  };
}

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../data/models/medication_form_models.dart';
import '../../../blocs/medication_form/medication_form_cubit.dart';
import '../../../blocs/medication_form/medication_form_state.dart';
import 'med_form_shared.dart';

class DurationSection extends StatelessWidget {
  const DurationSection({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BlocSelector<MedicationFormCubit, MedicationFormState,
        ({DurationType type, int? days, DateTime? date, Map<String, String?> errors})>(
      selector: (s) => (
        type:   s.durationType,
        days:   s.durationDays,
        date:   s.durationDate,
        errors: s.fieldErrors,
      ),
      builder: (context, slice) {
        final cubit = context.read<MedicationFormCubit>();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DropdownButtonFormField<DurationType>(
              value: slice.type,
              decoration: InputDecoration(labelText: l10n.t('durationSection')),
              items: [
                DropdownMenuItem(
                  value: DurationType.ongoing,
                  child: Text(l10n.t('durationOngoing')),
                ),
                DropdownMenuItem(
                  value: DurationType.days,
                  child: Text(l10n.t('durationDays')),
                ),
                DropdownMenuItem(
                  value: DurationType.untilDate,
                  child: Text(l10n.t('durationUntilDate')),
                ),
              ],
              onChanged: (t) { if (t != null) cubit.setDurationType(t); },
            ),
            const SizedBox(height: 16),

            // For X days
            FadingSection(
              visible: slice.type == DurationType.days,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.only(top: 16, end: 12),
                    child: Text(l10n.t('durationForLabel'), style: const TextStyle(fontSize: 15)),
                  ),
                  SizedBox(
                    width: 100,
                    child: MedNumericField(
                      label: '',
                      hint: '7',
                      errorKey: slice.errors['durationDays'],
                      onChanged: cubit.setDurationDays,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsetsDirectional.only(top: 16, start: 12),
                    child: Text(l10n.t('durationDaysLabel'), style: const TextStyle(fontSize: 15)),
                  ),
                ],
              ),
            ),

            // Until date
            FadingSection(
              visible: slice.type == DurationType.untilDate,
              child: GestureDetector(
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: DateTime.now().add(const Duration(days: 1)),
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 730)),
                  );
                  if (picked != null) cubit.setDurationDate(picked);
                },
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: l10n.t('durationEndDate'),
                    errorText: slice.errors['durationDate'] != null
                        ? l10n.t(slice.errors['durationDate']!)
                        : null,
                    suffixIcon: const Icon(Icons.calendar_today_outlined),
                  ),
                  child: Text(
                    slice.date != null
                        ? DateFormat('MMM d, y').format(slice.date!)
                        : l10n.t('tapToSelectDate'),
                    style: TextStyle(
                      fontSize: 15,
                      color: slice.date != null ? null : Colors.grey,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

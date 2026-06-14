import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../data/models/medication_form_models.dart';
import '../../../blocs/medication_form/medication_form_cubit.dart';
import '../../../blocs/medication_form/medication_form_state.dart';
import 'med_form_shared.dart';

class DosageSection extends StatelessWidget {
  const DosageSection({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BlocSelector<MedicationFormCubit, MedicationFormState,
        ({DosageInputType type, Map<String, String?> errors, bool warning, List<DosageUnit> units, DosageUnit? selectedUnit})>(
      selector: (s) => (
        type:         s.dosageInputType,
        errors:       s.fieldErrors,
        warning:      s.showQuantityWarning,
        units:        s.availableUnits,
        selectedUnit: s.dosageUnit,
      ),
      builder: (context, slice) {
        final cubit = context.read<MedicationFormCubit>();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SegmentedButton<DosageInputType>(
              segments: [
                ButtonSegment(value: DosageInputType.quantity, label: Text(l10n.t('dosageByQuantity'))),
                ButtonSegment(value: DosageInputType.dosage,   label: Text(l10n.t('dosageByDosage'))),
              ],
              selected: {slice.type},
              onSelectionChanged: (set) => cubit.setDosageInputType(set.first),
            ),
            const SizedBox(height: 16),

            // Quantity branch
            FadingSection(
              visible: slice.type == DosageInputType.quantity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MedNumericField(
                    label: l10n.t('quantityLabel'),
                    hint: l10n.t('quantityHint'),
                    errorKey: slice.errors['quantity'],
                    onChanged: cubit.setQuantity,
                    allowDecimal: true,
                  ),
                  if (slice.warning) ...[
                    const SizedBox(height: 8),
                    _WarningBanner(l10n.t('highQtyWarning')),
                  ],
                ],
              ),
            ),

            // Dosage branch
            FadingSection(
              visible: slice.type == DosageInputType.dosage,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 2,
                    child: MedNumericField(
                      label: l10n.t('dosageAmountLabel'),
                      hint: l10n.t('dosageAmountHint'),
                      errorKey: slice.errors['dosageAmount'],
                      onChanged: cubit.setDosageAmount,
                      allowDecimal: true,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<DosageUnit>(
                      value: slice.selectedUnit,
                      decoration: InputDecoration(
                        labelText: l10n.t('dosageUnitLabel'),
                        errorText: slice.errors['dosageUnit'] != null
                            ? l10n.t(slice.errors['dosageUnit']!)
                            : null,
                      ),
                      items: slice.units
                          .map((u) => DropdownMenuItem(value: u, child: Text(u.name)))
                          .toList(),
                      onChanged: (u) { if (u != null) cubit.setDosageUnit(u); },
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _WarningBanner extends StatelessWidget {
  final String message;
  const _WarningBanner(this.message);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        border: Border.all(color: Colors.orange.shade300),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: Colors.orange.shade700, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: Colors.orange.shade800, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}
